"""
Props beside the mountain road for the Godot 2.0 drive (docs/WORLD_DESIGN.md, "The road"). build_road.py places them with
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
  Road_cabinE/F  two more: E painted falu red with white trim, F dark-stained; both with shutters and yard extras
                 (`cabin(wood=, shutter=, trimm=, extras=, pipe=)`: firewood, skis, snowshoes, a shovel, a wreath, a bench)
  Road_sauna     a little lakeside sauna with a porch, a stovepipe ("Smoke") and firewood
  Road_dock, Road_rowboat, Road_firepit, Road_lantern, Road_fence, Road_barrels, Road_signpost, Road_driftlog,
  Road_shed, Road_outhouse   the far village's yards and shore (build_road.py lays them out): a fishing dock with a lantern
                 and a ladder down to the open water, an upturned rowboat, a fire ring
                 with log benches and a pot on a tripod, lantern posts, split-rail fence sections, barrels and crates, a fingerpost,
                 a fallen trunk, an open woodshed with a chopping block, an outhouse
  Road_cache, Road_smokehouse, Road_fishrack, Road_well, Road_clothesline, Road_sawhorse   the village's shared places: a
                 food cache on stilts, a smokehouse ("Smoke"), a fish-drying rack, the well, a frozen washing line, a sawhorse
  Road_tower     the lookout's timber fire-lookout tower: a square stair inside, a deck at 14.4 m with a roof, a lantern
                 ("LampTower": mountain_road.gd hangs a light on every Lamp* empty) and coin binoculars ("BinoAt", on the town side, -X). Two meshes: NoColTower (looks) and
                 TowerCol (the walkable collider, hidden in the game)
  Road_outcropA/B/C  granite outcrops for the hillsides: A a broad stepped shelf, B a tall crag, C a low scatter for banks
                 and shores. Faceted slabs (convex hulls) tilted like bedding planes, sunk 0.5 m so they rise out of any
                 slope; the faces that look up carry the snow, so it never floats
  Road_passhut, Road_summitcross   the high pass's saddle (build_road.py PLACES 'pass'): a rubble-stone mountain hut with a
                 smoking chimney ("Smoke"), a door lantern ("Lamp"), lit windows, firewood and skis; a summit cross on a cairn
  Road_icefish, Road_rink, Road_mailboxes, Road_cocoa, Road_chop, Road_round, Road_feeder, Road_bird, Road_bunting, Road_triangle,
  Road_plowblade, Road_beacon, Road_axe, Road_rod, Road_letters, Road_mug, Road_mailbag   life along the drive (road_life.gd puts people
                 at the empties: SeatFish, RinkMid, Box0..3 and MailAt, VendorAt and SteamPot, ChopAt and ChopRound, Perch0..2;
                 road_traffic.gd fits the plow's blade and beacon to an oncoming wagon)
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
def cabin(name, x, W, D, WH, pitch, door_side=False, shed=False, seed=1, porch=False, roofm=None, chs=1, wood=None, shutter=None,
          trimm=None, extras=(), pipe=False):
    # wood: the two log colours (natural by default; stained or Falu-red paint for the village's variants); shutter: painted
    # shutters and window boxes; trimm: the barge boards; extras: firewood, skis, snowshoes, shovel, wreath, bench, vent
    roofm = roofm or ROOF
    LA, LB = wood or (LOG, LOGD)
    trimm = trimm or LB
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
            logs.append(turned('Log', (x - W / 2 - o, sy * D / 2, z), (x + W / 2 + o, sy * D / 2, z), [(0, R_), (1, R_)], LA if (row + (sy > 0)) % 3 else LB, seg=6, smooth=False))
        for sx in (-1, 1):
            o = .1 if long_ else .28
            logs.append(turned('Log', (x + sx * W / 2, -D / 2 - o, z + R_ * .9), (x + sx * W / 2, D / 2 + o, z + R_ * .9), [(0, R_), (1, R_)], LB if (row + (sx > 0)) % 3 else LA, seg=6, smooth=False))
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
        roof.append(tri_mesh('Gable', pts if sy > 0 else pts[::-1], LB))
        for k in range(1, 4):   # board seams on the gable
            hz = top + k * (W / 2) * math.tan(pitch) / 4.2; hw = (W / 2) * (1 - k / 4.2)
            trim.append(box('GableBoard', (hw * 2, .03, .03), (x, y + sy * .01, hz), LA))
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
        for k in range(int((D + .6) / .35)):   # icicles under the eave: mostly short, now and then a long one with a little one beside it
            iy = -D / 2 - .25 + k * .35 + rnd.uniform(-.05, .05); ln = rnd.uniform(.1, .26) if rnd.random() < .75 else rnd.uniform(.35, .55)
            snow.append(cone('Icicle', .025 if ln < .3 else .035, .002, ln, (ex - sx * .02, iy, ez - .1 - ln / 2), mat('Ice', 0xCFE3F0, .2), verts=4, rot=(math.pi, 0, 0)))
            if ln > .3: snow.append(cone('Icicle', .018, .002, ln * .4, (ex - sx * .02, iy + .07, ez - .1 - ln * .2), mat('Ice', 0xCFE3F0, .2), verts=4, rot=(math.pi, 0, 0)))
        k = -D / 2 - .4
        while k < D / 2 + .4:   # the snow's lip curls over the eave in lumps, not one tube
            r_ = rnd.uniform(.1, .17); snow.append(ico('Cornice', r_, (ex + sx * rnd.uniform(0, .05), k, ez + rnd.uniform(-.02, .03)), SNOW, scale=(1.0, 1.9, .75), sub=1))
            k += r_ * 2.6
        for sy in (-1, 1):   # barge boards up the gable edges, under the roof's edge
            trim.append(box('Barge', (L, .05, .17), (cx, sy * (D / 2 + .42), cz - .06), trimm, rot=(0, ang, 0)))
            trim.append(box('BargeTail', (.06, .06, .3), (ex - sx * .02, sy * (D / 2 + .42), ez - .2), trimm))
    ridge_z = top + (W / 2) * math.tan(pitch) + .17
    roof.append(turned('Ridge', (x, -D / 2 - .42, ridge_z), (x, D / 2 + .42, ridge_z), [(0, .08), (1, .08)], LOGD, seg=6, smooth=False))
    snow.append(turned('RidgeSnow', (x, -D / 2 - .4, ridge_z + .08), (x, D / 2 + .4, ridge_z + .08), [(0, .09), (.5, .12), (1, .09)], SNOW, seg=6, smooth=False))
    # stone chimney on the right gable wall, above the ridge, snow on its cap
    chx = x + chs * (W / 2 + .2); ch_top = ridge_z + .55
    zz = 0 if not pipe else 1e9
    if pipe:   # a sauna's black stovepipe through the roof, a rain cap, a spark screen
        px_ = x + chs * W / 4; pz0 = top + (W / 4) * math.tan(pitch)
        trim.append(turned('Stovepipe', (px_, .3, pz0 - .2), (px_, .3, ridge_z + .7), [(0, .085), (1, .085)], IRON, seg=8, smooth=False))
        trim.append(cone('PipeCap', .2, .03, .12, (px_, .3, ridge_z + .84), IRON, verts=8))
        snow.append(ico('PipeSnow', .14, (px_, .3, ridge_z + .9), SNOW, scale=(1, 1, .4), sub=1))
        chx, ch_top = px_, ridge_z + .6
        empty('Smoke', (px_, .3, ridge_z + 1.0), cb)
    while zz < ch_top:
        for k in range(2):
            stone.append(box('ChimStone', (.36 + rnd.uniform(0, .06), .28, .24), (chx + rnd.uniform(-.02, .02), (k - .5) * .3, zz + .12), STONE if (k + int(zz * 4)) % 2 else STONED, bevel=.03))
        zz += .25
    if not pipe:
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
            if shutter:   # painted shutters with a Z brace, a window box of spruce sprigs under snow
                for dx in (-1, 1):
                    sc_ = c + Vector((dx * (wx / 2 + wx * .24 + .03), face * .03, 0))
                    trim.append(box('Shutter', (wx * .46, .04, .64), sc_, shutter, bevel=.01))
                    for dz in (-.2, .2): trim.append(box('ShutterRail', (wx * .44, .05, .05), sc_ + Vector((0, face * .015, dz)), shutter))
                    trim.append(box('ShutterBrace', (.04, .05, .45), sc_ + Vector((0, face * .02, 0)), shutter, rot=(0, math.radians(32 * dx), 0)))
                    trim.append(box('Hinge', (.08, .055, .025), sc_ + Vector((-dx * wx * .2, face * .025, .2)), IRON))
                trim.append(box('WinBox', (wx + .1, .18, .15), c + Vector((0, face * .13, -.46)), shutter, bevel=.01))
                for k in range(4): trim.append(cone('Sprig', .05, .0, .16, c + Vector(((k - 1.5) * wx / 4.5, face * .13, -.33)), PINE, verts=4))
                snow.append(plump('WinBoxSnow', (wx + .06, .16, .05), c + Vector((0, face * .13, -.36)), SNOW, crown=.02, bevel=.02))
        else:
            for dz in (-1, 1): trim.append(box('Frame', (.08, wx, fr), c + Vector((face * .01, 0, dz * .31)), TRIM))
            for dy in (-1, 1): trim.append(box('Frame', (.08, fr, .62), c + Vector((face * .01, dy * wx / 2, 0)), TRIM))
            trim.append(box('Mullion', (.08, .03, .55), c + Vector((face * .015, 0, 0)), TRIM)); trim.append(box('Mullion', (.08, wx - .05, .03), c + Vector((face * .015, 0, 0)), TRIM))
            snow.append(box('Sill', (.14, wx + .12, .05), c + Vector((face * .06, 0, -.35)), SNOW, bevel=.02))
            if shutter:
                for dy in (-1, 1):
                    sc_ = c + Vector((face * .03, dy * (wx / 2 + wx * .24 + .03), 0))
                    trim.append(box('Shutter', (.04, wx * .46, .64), sc_, shutter, bevel=.01))
                    for dz in (-.2, .2): trim.append(box('ShutterRail', (.05, wx * .44, .05), sc_ + Vector((face * .015, 0, dz)), shutter))
                    trim.append(box('ShutterBrace', (.05, .04, .45), sc_ + Vector((face * .02, 0, 0)), shutter, rot=(math.radians(32 * dy), 0, 0)))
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
        ph = min(2.0, top - .35)   # the porch roof's low edge, always under the eave
        for k in range(int((W + .2) / .26)):
            logs.append(box('PorchBoard', (.24, 1.45, .06), (x - W / 2 - .1 + .13 + k * .26, (py0 + py1) / 2, pz), LOG if k % 3 else LOGD))
        logs.append(box('PorchBeam', (W + .3, .14, .2), (x, py1 + .07, pz - .14), LOGD))
        for sx in (-1, 1):
            px = x + sx * (W / 2 - .05)
            logs.append(turned('PorchPost', (px, py1 + .1, -.2), (px, py1 + .1, ph), [(0, .08), (1, .07)], LOGD, seg=6, smooth=False))
            snow.append(ico('PorchDrift', .5, (px - sx * .35, py1 + .45, pz + .02), SNOWS, scale=(1.3, 1.0, .3), sub=1))
            logs.append(turned('Rail', (px, py1 + .1, .85), (px - sx * (W / 2 - .65), py1 + .1, .85), [(0, .045), (1, .045)], LOG, seg=5, smooth=False))
            snow.append(turned('RailSnow', (px, py1 + .1, .9), (px - sx * (W / 2 - .65), py1 + .1, .9), [(0, .03), (.5, .04), (1, .03)], SNOW, seg=5, smooth=False))
        roof.append(turned('PorchHeader', (x - W / 2 - .15, py1 + .1, ph + .02), (x + W / 2 + .15, py1 + .1, ph + .02), [(0, .08), (1, .08)], LOGD, seg=6, smooth=False))
        tilt = math.atan2(top - .05 - ph - .08, -(py1 - .25 - py0))
        cy, cz2 = (py0 + py1 - .25) / 2, (top - .05 + ph + .08) / 2
        roof.append(box('PorchRoof', (W + .5, abs(py1 - .25 - py0) / math.cos(tilt), .08), (x, cy, cz2), roofm, rot=(tilt, 0, 0), bevel=.01))
        snow.append(box('PorchRoofSnow', (W + .4, abs(py1 - .25 - py0) / math.cos(tilt) - .05, .12), (x, cy - .03, cz2 + .1), SNOW, rot=(tilt, 0, 0), bevel=.05))
        stone.append(box('PorchStep', (1.0, .45, .18), (x - W / 4 + .05, py1 - .3, .08), STONE, bevel=.03))
        snow.append(box('PorchStepSnow', (.9, .38, .05), (x - W / 4 + .05, py1 - .3, .19), SNOW, bevel=.02))
    # the life round the door: what a household leaves out in winter
    wn = Vector((0, -1, 0)) if along else Vector((-1, 0, 0)); wt = Vector((1, 0, 0)) if along else Vector((0, 1, 0))
    def at_wall(off, z=0.0, out=.2): return dpos + wt * off + wn * (out - .16) + Vector((0, 0, z - dpos.z))
    def lean(o, a=.2):
        o.rotation_euler = (-a, 0, 0) if along else (0, a, 0); return o
    if 'wreath' in extras:
        trim.append(torus('Wreath', .17, .05, dpos + wn * .07 + Vector((0, 0, .5)), PINE, rot=(math.pi / 2, 0, 0) if along else (0, math.pi / 2, 0), seg=12, ring=5))
        for k in (-1, 1): trim.append(ico('Bow', .04, dpos + wn * .1 + wt * k * .05 + Vector((0, 0, .33)), WOOL1, scale=(1.4, 1, .8), sub=1))
        trim.append(box('BowTail', (.03, .02, .14), dpos + wn * .1 + Vector((0, 0, .25)), WOOL1))
    if 'skis' in extras:
        for k, col in ((0, WOOL1), (1, WOOL1)):
            sk = at_wall(-.75 - k * .16, .85, .3)
            logs.append(lean(box('Ski', (.07, .025, 1.7) if along else (.025, .07, 1.7), sk, LA, bevel=.008)))
            trim.append(lean(box('Binding', (.08, .05, .08) if along else (.05, .08, .08), sk + Vector((0, 0, -.1)), col)))
            pl = at_wall(-1.18 - k * .09, .7, .25)
            trim.append(lean(turned('Pole', pl + Vector((0, 0, -.7)), pl + Vector((0, 0, .7)), [(0, .012), (1, .014)], IRON, seg=4, smooth=False), .14))
            trim.append(torus('Basket', .06, .01, pl + Vector((0, 0, -.55)), TWIG, seg=8, ring=3))
    if 'snowshoes' in extras:
        for k in range(2):
            ss = at_wall(.62 + k * .26, .45, .22)
            o = torus('Snowshoe', .14, .018, ss, LA, rot=(math.pi / 2 - .25, 0, 0) if along else (0, .25 - math.pi / 2, 0), seg=10, ring=3)
            o.scale = (1, 2.3, 1) if along else (2.3, 1, 1)
            trim.append(o); trim.append(lean(box('Webbing', (.22, .01, .55) if along else (.01, .22, .55), ss + wn * .005, WOOL2), .25))
    if 'shovel' in extras:
        sh_ = at_wall(.95, 0, .75)
        trim.append(turned('ShovelShaft', sh_ + Vector((0, 0, .1)), sh_ + Vector((.08, -.05, 1.05)), [(0, .02), (1, .02)], LA, seg=5, smooth=False))
        trim.append(box('ShovelGrip', (.14, .03, .03), sh_ + Vector((.08, -.05, 1.07)), IRON))
        trim.append(box('ShovelBlade', (.34, .04, .38), sh_ + Vector((0, 0, -.05)), mat('ShovelRed', 0xA8443A, .6), rot=(.15, 0, 0)))
        snow.append(ico('ShovelHeap', .32, sh_ + Vector((0, .05, -.08)), SNOW, scale=(1.3, 1.1, .55), sub=1))
    if 'bench' in extras:
        bp = Vector((x + W / 4 + .1, -D / 2 - .45, 0)) if along else Vector((x, -D / 2 - .45, 0))
        for k in (-1, 1): logs.append(box('BenchLeg', (.08, .3, .4), bp + Vector((k * .5, 0, .2)), LB))
        logs.append(box('BenchSeat', (1.3, .34, .06), bp + Vector((0, 0, .43)), LA, bevel=.01))
        snow.append(plump('BenchSnow', (1.2, .3, .06), bp + Vector((0, 0, .48)), SNOW, crown=.02, bevel=.02))
    if 'vent' in extras:   # a little louvred vent high in the front gable
        vz = top + (W / 2) * math.tan(pitch) * .42
        trim.append(box('VentFrame', (.42, .05, .34), (x, -D / 2 - .05, vz), trimm, bevel=.01))
        for k in range(3): trim.append(box('Louvre', (.34, .06, .04), (x, -D / 2 - .07, vz - .09 + k * .09), LB, rot=(.5, 0, 0)))
    if 'firewood' in extras:   # stacked under the side eave, out of the snow, on the side away from the chimney
        fs_ = -chs; y0, y1 = -D / 2 + .25, D / 2 - .25
        if door_side and fs_ < 0: fs_, y0 = chs, .5
        for row in range(6):
            yy = y0 + (row % 2) * .1
            while yy < y1:
                p0 = Vector((x + fs_ * (W / 2 + .22), yy, .08 + row * .16)); p1 = p0 + Vector((fs_ * .5, 0, 0))
                logs.append(turned('Split', p0, p1, [(0, .075), (1, .075)], LA if int(yy * 7 + row) % 3 else LB, seg=5, smooth=False))
                logs.append(turned('SplitEnd', p1, p1 + Vector((fs_ * .01, 0, 0)), [(0, .067), (1, .067)], LOGE, seg=5, smooth=False))
                yy += .17
        snow.append(plump('StackSnow', (.5, y1 - y0, .06), (x + fs_ * (W / 2 + .47), (y0 + y1) / 2, 1.05), SNOW, crown=.03, bevel=.02))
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

cabin('Road_cabinA', 12, 4.4, 3.6, 2.2, math.radians(32), seed=1, extras=('firewood', 'shovel'))
cabin('Road_cabinB', 20, 3.8, 4.4, 2.0, math.radians(42), door_side=True, shed=True, seed=2, extras=('snowshoes', 'vent'))
# the far village's own paint and trim (build_road.py mixes them so no two neighbours match)
HONEY = (mat('LogHoney', 0x9A7448, .85), mat('LogHoneyDark', 0x7E5C38, .87))
STAIN = (mat('LogStain', 0x5E4433, .88), mat('LogStainDark', 0x4B3528, .9))
FALU = (mat('FaluRed', 0x8E3026, .85), mat('FaluRedDark', 0x76281F, .88))
SH_GREEN, SH_BLUE, SH_MUSTARD, SH_RED = mat('ShutterGreen', 0x3E6B4F, .7), mat('ShutterBlue', 0x3D5A7A, .7), mat('ShutterMustard', 0xC4973A, .7), mat('ShutterRed', 0xA03A2E, .7)
cabin('Road_cabinC', 50, 5.2, 4.0, 2.4, math.radians(30), seed=3, porch=True, wood=HONEY, shutter=SH_GREEN, extras=('wreath', 'snowshoes', 'firewood', 'vent'))
cabin('Road_cabinD', 58, 3.2, 3.0, 1.9, math.radians(46), seed=4, roofm=mat('RoofTin', 0x7C3D33, .7), chs=-1, shutter=SH_MUSTARD, extras=('shovel', 'firewood'))
cabin('Road_cabinE', 164, 4.4, 3.6, 2.2, math.radians(32), seed=5, wood=FALU, shutter=SH_GREEN, trimm=TRIM, extras=('skis', 'wreath', 'bench', 'firewood', 'vent'))
cabin('Road_cabinF', 172, 3.8, 4.4, 2.0, math.radians(42), door_side=True, shed=True, seed=6, wood=STAIN, shutter=SH_BLUE, trimm=TRIM, extras=('snowshoes', 'shovel', 'vent'))
cabin('Road_sauna', 182, 2.6, 2.4, 1.8, math.radians(24), seed=7, porch=True, wood=STAIN, pipe=True, extras=('firewood',))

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

# fishing dock: runs out from the shore (y 0) over open water (to y -7, the lake sits about .35 under the deck); snow swept off a path down the middle
x = 66
dk = item('Road_dock', x); drng = random.Random(5)
for y in (-.3, -2.6, -4.9, -7.0):
    for sx in (-1, 1):
        tall = y == -7.0 or (y == -.3 and sx > 0)
        put(turned('Post', (x + sx * .78, y, -.9), (x + sx * .78, y, 1.05 if tall else .58), [(0, .1), (1, .09)], LOGD, seg=7, smooth=False), dk)
        put(capsnow(.13, (x + sx * .78, y, 1.1 if tall else .63)), dk)
        if y > -2: put(ico('PostDrift', .32, (x + sx * .78, y, .0), SNOWS, scale=(1.3, 1.3, .35), sub=1), dk)   # only on the bank; the rest stand in water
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
for k in (-1, 1): put(turned('DockLadder', (x - .45 + k * .2, -7.22, .5), (x - .45 + k * .2, -7.3, -.25), [(0, .025), (1, .025)], LOGD, seg=4, smooth=False), dk)
for k in range(3): put(turned('DockRung', (x - .65, -7.25 - k * .02, .3 - k * .22), (x - .25, -7.25 - k * .02, .3 - k * .22), [(0, .02), (1, .02)], LOGD, seg=4, smooth=False), dk)
for k in range(3): put(torus('RopeCoil', .14 - k * .015, .025, (x + .4, -1.3, .59 + k * .045), mat('Rope', 0xB49A6A, .9), seg=10, ring=4), dk)
for y_ in (-2.6, -6.6):
    put(box('Cleat', (.06, .26, .04), (x + .72, y_, .6), IRON), dk); put(box('CleatFoot', (.05, .05, .05), (x + .72, y_, .57), IRON), dk)
for k in range(2):   # the morning's catch on the boards by the bucket
    put(ico('Catch', 1.0, (x - .1 + k * .14, -6.55 - k * .1, .6), mat('Perch', 0x7E8A5A, .5), scale=(.04, .15, .025), sub=1, rot=(0, 0, .3 + k * .5)), dk)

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

# ---- shared bits for the village's small buildings
def logbox(parts, x, cy, z0, W, D, H, R, la, lb):   # notched log walls, rows alternating, ends poking past the corners
    n = int(H / (R * 1.85))
    for row in range(n):
        z = z0 + R + row * R * 1.85; o = .2 if row % 2 == 0 else .08
        for sy in (-1, 1): parts.append(turned('Log', (x - W / 2 - o, cy + sy * D / 2, z), (x + W / 2 + o, cy + sy * D / 2, z), [(0, R), (1, R)], la if (row + (sy > 0)) % 3 else lb, seg=6, smooth=False))
        o = .08 if row % 2 == 0 else .2
        for sx in (-1, 1): parts.append(turned('Log', (x + sx * W / 2, cy - D / 2 - o, z + R * .9), (x + sx * W / 2, cy + D / 2 + o, z + R * .9), [(0, R), (1, R)], lb if (row + (sx > 0)) % 3 else la, seg=6, smooth=False))
    return z0 + R + n * R * 1.85
def gable_roof(roof, snow, x, cy, ztop, W, D, pitch, over, roofm, gm, rnd):   # two slabs and their snow, gables, a ridge cap, cornice lumps
    rise = (W / 2) * math.tan(pitch); L = (W / 2 + over) / math.cos(pitch)
    for sy in (-1, 1):
        pts = [(x - W / 2, cy + sy * (D / 2 + .01), ztop), (x + W / 2, cy + sy * (D / 2 + .01), ztop), (x, cy + sy * (D / 2 + .01), ztop + rise)]
        roof.append(tri_mesh('Gable', pts if sy > 0 else pts[::-1], gm))
    for sx in (-1, 1):
        ang = sx * pitch; run = W / 2 + over
        cx = x + sx * run / 2; cz = ztop + rise - run / 2 * math.tan(pitch) + .05
        roof.append(box('Roof', (L, D + .5, .07), (cx, cy, cz), roofm, rot=(0, ang, 0), bevel=.01))
        nrm = Vector((sx * math.sin(pitch), 0, math.cos(pitch)))
        snow.append(box('RoofSnow', (L - .04, D + .44, .12), Vector((cx, cy, cz)) + nrm * .09, SNOW, rot=(0, ang, 0), bevel=.04))
        ex = x + sx * run; ez = ztop + rise - run * math.tan(pitch) + .12
        k = cy - D / 2 - .25
        while k < cy + D / 2 + .25:
            r_ = rnd.uniform(.07, .12); snow.append(ico('Cornice', r_, (ex, k, ez), SNOW, scale=(1, 1.9, .75), sub=1)); k += r_ * 2.6
    snow.append(turned('RidgeSnow', (x, cy - D / 2 - .25, ztop + rise + .1), (x, cy + D / 2 + .25, ztop + rise + .1), [(0, .06), (.5, .09), (1, .06)], SNOW, seg=6, smooth=False))
    return ztop + rise
ICE = mat('Ice', 0xCFE3F0, .2)

# ---- a food cache up on four stilts (out of reach of wolverines and bears): tin collars on the legs, a ladder that is
# lifted away when nobody needs it, laid against it now
x = 194
cc = item('Road_cache', x); crng = random.Random(12)
L1, R1, S1, T1 = [], [], [], []
for sx in (-1, 1):
    for sy in (-1, 1):
        L1.append(turned('Stilt', (x + sx * .72, sy * .62, -.3), (x + sx * .72, sy * .62, 1.95), [(0, .11), (1, .1)], LOGD, seg=7, smooth=False))
        T1.append(turned('Collar', (x + sx * .72, sy * .62, 1.05), (x + sx * .72, sy * .62, 1.45), [(0, .15), (1, .15)], PAIL, seg=8, smooth=False))
        S1.append(ico('StiltDrift', .3, (x + sx * .72, sy * .62, -.02), SNOWS, scale=(1.3, 1.3, .4), sub=1))
for sy in (-1, 1): L1.append(box('Sill', (1.9, .14, .14), (x, sy * .62, 2.0), LOGD))
L1.append(box('Floor', (2.0, 1.6, .08), (x, 0, 2.1), LOG))
S1.append(plump('FloorSnow', (.3, 1.5, .05), (x - .9, 0, 2.17), SNOW, crown=.02, bevel=.02))
ctop = logbox(L1, x, 0, 2.12, 1.6, 1.3, 1.05, .09, LOG, LOGD)
gable_roof(R1, S1, x, 0, ctop, 1.75, 1.45, math.radians(36), .3, ROOF, LOGD, crng)
T1.append(box('CacheDoor', (.55, .05, .7), (x, -.7, 2.6), DOOR, bevel=.01))
T1.append(box('Latch', (.12, .05, .04), (x + .2, -.73, 2.6), IRON))
for k in range(2): L1.append(turned('LadderRail', (x - .25 + k * .5, -1.75, -.05), (x - .25 + k * .5, -.8, 2.15), [(0, .035), (1, .03)], LOG, seg=5, smooth=False))
for k in range(6):
    t = (k + .6) / 7; L1.append(turned('Rung', (x - .27, -1.75 + .95 * t, -.05 + 2.2 * t), (x + .27, -1.75 + .95 * t, -.05 + 2.2 * t), [(0, .025), (1, .025)], LOGD, seg=4, smooth=False))
for parts in (L1, R1, S1, T1): put(join(parts, 'CacheParts'), cc)

# ---- a smokehouse by the shore for the catch: stone footing, dark boards blackened near the top, a louvred ridge vent ("Smoke")
x = 204
sh = item('Road_smokehouse', x); hrng = random.Random(13)
SM = mat('SmokedBoard', 0x3D2F27, .92)
P2, R2, S2 = [], [], []
P2.append(box('Footing', (1.6, 1.6, .5), (x, 0, .05), STONED, bevel=.03))
for k in range(7):
    for sy in (-1, 1): P2.append(box('Board', (.2, .05, 1.55), (x - .6 + k * .2, sy * .7, 1.07), LOGD if k % 3 else SM))
    for sx in (-1, 1): P2.append(box('Board', (.05, .2, 1.55), (x + sx * .7, -.6 + k * .2, 1.07), SM if k % 2 else LOGD))
    for sy in (-1, 1): P2.append(box('Soot', (.21, .052, .35), (x - .6 + k * .2, sy * .71, 1.67), CHAR))
ztop = 1.85
gable_roof(R2, S2, x, 0, ztop, 1.5, 1.4, math.radians(38), .22, ROOF, SM, hrng)
rz = ztop + .75 * math.tan(math.radians(38))
R2.append(box('Vent', (.4, .5, .22), (x, 0, rz + .12), SM, bevel=.01))
R2.append(box('VentCap', (.55, .6, .05), (x, 0, rz + .27), ROOF, bevel=.01))
S2.append(plump('VentSnow', (.5, .55, .05), (x, 0, rz + .32), SNOW, crown=.02, bevel=.02))
empty('Smoke', (x, 0, rz + .4), sh)
P2.append(box('Door', (.6, .05, 1.2), (x - .1, -.74, .9), DOOR, bevel=.01))
P2.append(box('Latch', (.14, .05, .04), (x + .12, -.77, .95), IRON))
for row in range(3):   # alder for the smoke, stacked by the wall
    for k in range(4): P2.append(turned('Alder', (x + .85, -.5 + k * .17 + (row % 2) * .08, .08 + row * .15), (x + 1.25, -.5 + k * .17 + (row % 2) * .08, .08 + row * .15), [(0, .07), (1, .07)], mat('AlderBark', 0x8E8478, .9), seg=5, smooth=False))
S2.append(plump('AlderSnow', (.42, .62, .05), (x + 1.05, -.25, .47), SNOW, crown=.02, bevel=.02))
S2.append(ico('SmDrift', .45, (x - .4, .8, 0), SNOWS, scale=(1.8, .8, .4), sub=1))
for parts in (P2, R2, S2): put(join(parts, 'SmokeParts'), sh)

# ---- a fish-drying rack: two A-frame trestles, three poles, split fish hung in pairs by their tails
x = 214
fr = item('Road_fishrack', x); frr = random.Random(14)
FISH, FISHT = mat('DriedFish', 0xA08A6C, .7), mat('DriedFishDark', 0x7A6650, .75)
P3 = []
for sx in (-1, 1):
    for sy in (-1, 1): P3.append(turned('Trestle', (x + sx * 1.7, sy * .65, -.25), (x + sx * 1.7, sy * .06, 2.05), [(0, .06), (1, .05)], LOGD, seg=5, smooth=False))
    P3.append(turned('Brace', (x + sx * 1.7, -.45, .7), (x + sx * 1.7, .45, .7), [(0, .04), (1, .04)], LOGD, seg=4, smooth=False))
poles = ((0, 1.95), (-.32, 1.25), (.32, 1.25))
for py_, pz_ in poles:
    P3.append(turned('Pole', (x - 2.0, py_, pz_), (x + 2.0, py_, pz_), [(0, .045), (1, .04)], LOG, seg=5, smooth=False))
    P3.append(turned('PoleSnow', (x - 1.9, py_, pz_ + .05), (x + 1.9, py_, pz_ + .05), [(0, .025), (.5, .035), (1, .025)], SNOW, seg=4, smooth=False))
for py_, pz_ in poles[1:]:
    fx = x - 1.45
    while fx < x + 1.5:
        for side in (-1, 1):   # a pair tied over the pole, one each side
            if frr.random() < .12: continue
            ln = frr.uniform(.32, .42); c_ = Vector((fx, py_ + side * .06, pz_ - .06 - ln / 2))
            P3.append(ico('Fish', 1.0, c_, FISH if frr.random() < .6 else FISHT, scale=(.06, .02, ln / 2), sub=1, rot=(side * .12, 0, frr.uniform(-.1, .1))))
            P3.append(cone('Tail', .06, .0, .09, c_ + Vector((0, 0, ln / 2 + .03)), FISHT, verts=3, rot=(math.pi, 0, 0)))
        fx += frr.uniform(.22, .3)
for sx in (-1, 1): P3.append(ico('RackDrift', .4, (x + sx * 1.7, 0, 0), SNOWS, scale=(1.2, 1.9, .45), sub=1))
put(join(P3, 'RackParts'), fr)

# ---- the village well: two courses of stone, a plank rim, a little roof on two posts, a windlass with its crank, rope and pail
x = 224
wl = item('Road_well', x); wrng = random.Random(15)
P4, R4, S4 = [], [], []
for course in range(3):
    for k in range(11):
        a = (k + course * .5) / 11 * math.tau
        P4.append(box('WellStone', (.28, .2, .2), (x + math.cos(a) * .6, math.sin(a) * .6, .08 + course * .19), STONE if (k + course) % 3 else STONED, rot=(0, 0, a + math.pi / 2), bevel=.04))
P4.append(torus('Rim', .6, .08, (x, 0, .64), LOGD, seg=14, ring=4))
S4.append(torus('RimSnow', .6, .07, (x, 0, .71), SNOW, seg=14, ring=4))
P4.append(cone('Water', .48, .48, .02, (x, 0, .3), HOLE, verts=12))
for sx in (-1, 1):
    P4.append(box('WellPost', (.12, .12, 1.95), (x + sx * .75, 0, .9), LOGD, bevel=.01))
    P4.append(box('PostBrace', (.06, .06, .5), (x + sx * .63, 0, 1.68), LOGD, rot=(0, sx * .7, 0)))
gable_roof(R4, S4, x, 0, 1.88, 1.65, 1.2, math.radians(34), .2, ROOF, LOGD, wrng)
P4.append(turned('Windlass', (x - .7, 0, 1.2), (x + .7, 0, 1.2), [(0, .08), (1, .08)], LOG, seg=7, smooth=False))
P4.append(turned('RopeWrap', (x - .3, 0, 1.2), (x + .2, 0, 1.2), [(0, .095), (1, .095)], mat('Rope', 0xB49A6A, .9), seg=7, smooth=False))
P4.append(box('Crank', (.05, .05, .35), (x + .86, 0, 1.06), IRON)); P4.append(box('CrankArm', (.2, .05, .05), (x + .8, 0, 1.2), IRON))
P4.append(turned('Handle', (x + .86, 0, .9), (x + .86, -.15, .9), [(0, .02), (1, .02)], LOG, seg=4, smooth=False))
P4.append(turned('Rope', (x - .05, -.09, 1.17), (x - .05, -.09, .82), [(0, .012), (1, .012)], mat('Rope', 0xB49A6A, .9), seg=4, smooth=False))
P4.append(cone('Pail', .13, .16, .24, (x - .05, -.09, .7), PAIL, verts=10))
P4.append(cone('PailOnRim', .14, .17, .26, (x + .45, -.62, .84), PAIL, verts=10))
S4.append(ico('WellDrift', .5, (x - .7, .5, 0), SNOWS, scale=(1.5, 1.1, .45), sub=1))
for parts in (P4, R4, S4): put(join(parts, 'WellParts'), wl)

# ---- a washing line between two T-posts with the wash frozen stiff on it: shirts, long johns, socks, a towel
x = 234
cl = item('Road_clothesline', x); lrng = random.Random(16)
P5 = []
for sx in (-1, 1):
    P5.append(turned('LinePost', (x + sx * 2.1, 0, -.3), (x + sx * 2.1, 0, 1.85), [(0, .06), (1, .055)], LOGD, seg=6, smooth=False))
    P5.append(box('LineBar', (.06, .8, .07), (x + sx * 2.1, 0, 1.8), LOGD))
    P5.append(capsnow(.07, (x + sx * 2.1, 0, 1.87)))
    P5.append(turned('BarSnow', (x + sx * 2.1, -.36, 1.86), (x + sx * 2.1, .36, 1.86), [(0, .025), (.5, .035), (1, .025)], SNOW, seg=4, smooth=False))
def sag(t, y0): return Vector((x - 2.1 + 4.2 * t, y0, 1.78 - .22 * math.sin(math.pi * t)))
for y0 in (-.3, .3): P5.append(tube('Line', [tuple(sag(t / 8, y0)) for t in range(9)], .008, mat('Rope', 0xB49A6A, .9), seg=4))
SHIRT = [(-.2, 0), (-.34, -.06), (-.38, -.22), (-.26, -.24), (-.2, -.16), (-.2, -.62), (.2, -.62), (.2, -.16), (.26, -.24), (.38, -.22), (.34, -.06), (.2, 0)]
JOHNS = [(-.2, 0), (-.32, -.08), (-.34, -.3), (-.22, -.3), (-.2, -.2), (-.2, -.6), (-.18, -1.05), (-.04, -1.05), (0, -.62), (.04, -1.05), (.18, -1.05), (.2, -.6), (.2, -.2), (.22, -.3), (.34, -.3), (.32, -.08), (.2, 0)]
SOCK = [(-.05, 0), (-.05, -.28), (.1, -.34), (.12, -.27), (.05, -.22), (.05, 0)]
TOWEL = [(-.28, 0), (-.28, -.55), (.28, -.55), (.28, 0)]
PEG = mat('Peg', 0xD8C9A8, .8)
for t, outline, m_, row in ((.16, SHIRT, WOOL3, -.3), (.36, JOHNS, WOOL1, -.3), (.56, SOCK, WOOL2, -.3), (.62, SOCK, WOOL1, -.3), (.82, TOWEL, mat('TowelBlue', 0x6C8FB3, .9), -.3),
                            (.25, TOWEL, WOOL2, .3), (.55, SHIRT, mat('ShirtBlue', 0x4D6E95, .9), .3), (.78, SOCK, WOOL3, .3)):
    p_ = sag(t, row); o = prism('Wash', outline, .03, m_, p_ + Vector((0, 0, -.01)), (lrng.uniform(-.06, .06), 0, lrng.uniform(-.05, .05))); P5.append(o)
    w_ = max(px for px, pz in outline) - min(px for px, pz in outline)
    for dx in (-w_ / 2 + .04, w_ / 2 - .04): P5.append(box('Peg', (.02, .03, .07), p_ + Vector((dx, 0, .02)), PEG))
P5.append(cone('Basket', .26, .32, .3, (x - 1.2, -.9, .15), mat('Wicker', 0xA88452, .9), verts=10))
P5.append(ico('BasketSnow', .26, (x - 1.2, -.9, .3), SNOW, scale=(1, 1, .3), sub=1))
put(join(P5, 'LineParts'), cl)

# ---- a sawhorse with a log across it and the bucksaw left in the cut, rounds already sawn, sawdust on the snow
x = 244
sw = item('Road_sawhorse', x); srr = random.Random(17)
P6 = []
for sx in (-1, 1):
    for k in (-1, 1): P6.append(box('XLeg', (.07, .07, 1.05), (x + sx * .45, 0, .45), LOGD, rot=(k * .55, 0, 0)))
P6.append(box('Tie', (1.0, .05, .05), (x, 0, .22), LOGD))
P6.append(turned('SawLog', (x - 1.1, .02, .82), (x + .9, -.02, .8), [(0, .14), (1, .12)], LOG, seg=8, smooth=False))
P6.append(cone('CutFace', .14, .14, .01, (x - 1.105, .02, .82), LOGE, verts=8, rot=(0, math.pi / 2, 0)))
P6.append(turned('LogSnow', (x - 1.0, .02, .95), (x + .8, -.02, .93), [(0, .04), (.5, .06), (1, .04)], SNOW, seg=5, smooth=False))
sc_ = Vector((x + .2, 0, .98))   # the bucksaw: an H-frame, a blade in the kerf, the twisted cord on top
P6.append(box('SawArm', (.04, .03, .62), sc_ + Vector((-.32, 0, .12)), LOG)); P6.append(box('SawArm', (.04, .03, .62), sc_ + Vector((.32, 0, .12)), LOG))
P6.append(box('SawStretcher', (.62, .025, .025), sc_ + Vector((0, 0, .12)), LOG))
P6.append(box('Blade', (.68, .006, .06), sc_ + Vector((0, 0, -.16)), IRON))
P6.append(turned('Cord', sc_ + Vector((-.32, 0, .42)), sc_ + Vector((.32, 0, .42)), [(0, .01), (1, .01)], mat('Rope', 0xB49A6A, .9), seg=4, smooth=False))
for k in range(4):   # sawn rounds
    a = k * 1.7; rx, ry = x + .7 + math.cos(a) * .35, .6 + math.sin(a) * .25
    P6.append(turned('Round', (rx, ry, 0), (rx, ry, .32), [(0, .13), (1, .13)], LOG, seg=8, smooth=False)); P6.append(cone('RoundTop', .125, .125, .01, (rx, ry, .325), LOGE, verts=8))
P6.append(cone('Sawdust', .55, .5, .02, (x - .2, .1, .01), mat('Sawdust', 0xD8B987, .95), verts=9))
put(join(P6, 'SawParts'), sw)

# ---- the high pass's mountain hut (build_road.py PLACES 'pass'): rubble-stone walls laid in rough courses, a steep shingle
# roof under a thick cap of snow, a stone chimney ("Smoke"), a plank door under a little hood with a lantern ("Lamp"), two
# small lit windows with green shutters, a carved board over the door, firewood stacked under the eaves, skis against the wall
x = 256
ph = item('Road_passhut', x); prng = random.Random(21)
P3, R3, S3, T3 = [], [], [], []
HW3, HD3, HH3 = 5.0, 4.0, 2.3
STONEL = mat('StoneLight', 0xA29E9C, .9)
z = -.1; row = 0
while z < HH3:   # courses of rough stones round the walls, each course offset, every stone a little proud or sunk
    ch = prng.uniform(.24, .32)
    for side in range(4):
        L_ = HW3 if side < 2 else HD3; t = -L_ / 2 - (.12 if row % 2 else 0)
        while t < L_ / 2:
            ln = min(prng.uniform(.38, .72), L_ / 2 + .14 - t)
            if ln > .08:
                c = t + ln / 2; d = prng.uniform(-.03, .03); m_ = (STONE, STONED, STONEL)[prng.randrange(3)]
                if side < 2: P3.append(box('Stone', (ln - .03, .34, ch - .03), (x + c, (side * 2 - 1) * (HD3 / 2 + d), z + ch / 2), m_, rot=(0, prng.uniform(-.05, .05), 0), bevel=.035))
                else: P3.append(box('Stone', (.34, ln - .03, ch - .03), (x + ((side - 2) * 2 - 1) * (HW3 / 2 + d), c, z + ch / 2), m_, rot=(prng.uniform(-.05, .05), 0, 0), bevel=.035))
            t += ln
    z += ch; row += 1
P3.append(box('WallCore', (HW3 - .2, HD3 - .2, z + .1), (x, 0, z / 2 - .05), STONED))   # behind the stones: no gaps to see through
for sx in (-1, 1):   # corner quoins: bigger dressed stones up each front corner
    for k in range(int(z / .45)):
        P3.append(box('Quoin', (.5 if k % 2 else .36, .38, .4), (x + sx * (HW3 / 2 - .08), -HD3 / 2 - .02, .1 + k * .45), STONEL, bevel=.04))
ztop3 = z
rtop = gable_roof(R3, S3, x, 0, ztop3, HW3 + .2, HD3 + .2, math.radians(40), .45, ROOF, LOGD, prng)
for sx in (-1, 1):   # the snow cap is thick up here: a second, softer layer over the roof's snow
    run = (HW3 + .2) / 2 + .45; L3 = run / math.cos(math.radians(40)); cx = x + sx * run / 2
    cz = ztop3 + (HW3 + .2) / 2 * math.tan(math.radians(40)) - run / 2 * math.tan(math.radians(40)) + .05
    nrm = Vector((sx * math.sin(math.radians(40)), 0, math.cos(math.radians(40))))
    S3.append(plump('RoofSnowDeep', (L3 - .2, HD3 + .5, .2), Vector((cx, 0, cz)) + nrm * .24, SNOW, crown=.08, bevel=.08, rot=(0, sx * math.radians(40), 0)))
# the chimney on the right gable, stones to above the ridge, a slab cap and snow on it
chx = x + HW3 / 2 - .9
for k in range(int((rtop + .7) / .3)):
    P3.append(box('ChimStone', (.7 + prng.uniform(-.04, .04), .62 + prng.uniform(-.04, .04), .28), (chx + prng.uniform(-.02, .02), .55, .14 + k * .3), (STONE, STONED)[k % 2], bevel=.03))
chtop = .14 + int((rtop + .7) / .3) * .3
P3.append(box('ChimCap', (.85, .78, .08), (chx, .55, chtop), STONED, bevel=.02))
S3.append(plump('ChimSnow', (.75, .68, .07), (chx, .55, chtop + .08), SNOW, crown=.03, bevel=.03))
empty('Smoke', (chx, .55, chtop + .25), ph)
# the door: planks, iron straps and a ring, a stone step, a little hood on two brackets, the lantern beside it
dx3 = x - .6
for k in range(5): T3.append(box('DoorPlank', (.18, .06, 1.75), (dx3 - .36 + k * .18, -HD3 / 2 - .17, .9), DOOR if k % 2 else LOGD, bevel=.008))
for hz in (.45, 1.4): T3.append(box('Strap', (.82, .02, .06), (dx3, -HD3 / 2 - .21, hz), IRON))
T3.append(torus('DoorRing', .06, .012, (dx3 + .25, -HD3 / 2 - .23, .95), IRON, seg=10, ring=4))
P3.append(box('Lintel', (1.25, .4, .2), (dx3, -HD3 / 2 - .02, 1.9), STONEL, bevel=.03))
P3.append(box('Step', (1.3, .55, .18), (dx3, -HD3 / 2 - .4, .05), STONED, bevel=.03))
for sx in (-1, 1): T3.append(box('HoodBracket', (.06, .55, .06), (dx3 + sx * .6, -HD3 / 2 - .38, 2.15), LOGD, rot=(math.radians(-30), 0, 0)))
T3.append(box('Hood', (1.5, .8, .06), (dx3, -HD3 / 2 - .42, 2.38), ROOF, rot=(math.radians(-18), 0, 0), bevel=.01))
S3.append(plump('HoodSnow', (1.45, .75, .09), (dx3, -HD3 / 2 - .42, 2.46), SNOW, crown=.04, bevel=.04, rot=(math.radians(-18), 0, 0)))
T3.append(box('LampArm', (.05, .35, .05), (dx3 + .95, -HD3 / 2 - .3, 1.95), IRON))
T3.append(box('LampGlass', (.15, .15, .2), (dx3 + .95, -HD3 / 2 - .47, 1.78), FLAME))
T3.append(cone('LampCap', .14, .02, .09, (dx3 + .95, -HD3 / 2 - .47, 1.93), IRON, verts=4, rot=(0, 0, math.radians(45))))
empty('Lamp', (dx3 + .95, -HD3 / 2 - .47, 1.78), ph)
# the board over the door: a carved plank (no lettering, just a pair of crossed ice axes burnt in) on two pegs
T3.append(box('HutBoard', (1.6, .05, .32), (dx3, -HD3 / 2 - .24, 2.62), LOGE, bevel=.015))
for a in (-.6, .6): T3.append(box('Axe', (.04, .02, .34), (dx3 + a * .25, -HD3 / 2 - .27, 2.62), LOGD, rot=(0, a, 0)))
# two small windows, deep in the stone, lit; shutters folded back; a sill with snow on it
for wx in (x + .9, x + 1.95):
    T3.append(box('WinGlass', (.5, .04, .55), (wx, -HD3 / 2 - .17, 1.35), GLASS))
    for sx in (-1, 1): T3.append(box('WinFrame', (.06, .07, .62), (wx + sx * .28, -HD3 / 2 - .19, 1.35), TRIM))
    for sz in (-1, 1): T3.append(box('WinFrame', (.62, .07, .06), (wx, -HD3 / 2 - .19, 1.35 + sz * .31), TRIM))
    T3.append(box('WinBar', (.03, .05, .55), (wx, -HD3 / 2 - .2, 1.35), TRIM))
    for sx in (-1, 1): T3.append(box('Shutter', (.3, .04, .62), (wx + sx * .47, -HD3 / 2 - .24, 1.35), mat('ShutterGreen', 0x3F6A4E, .8), bevel=.01))
    P3.append(box('Sill', (.75, .2, .06), (wx, -HD3 / 2 - .25, 1.03), STONEL, bevel=.015))
    S3.append(plump('SillSnow', (.7, .17, .05), (wx, -HD3 / 2 - .26, 1.08), SNOW, crown=.02, bevel=.02))
# firewood under the left eave, skis and poles against the front wall, drifts along the walls
for row in range(5):
    for k in range(5):
        T3.append(turned('HutWood', (x - HW3 / 2 - .75, -1.3 + k * .34 + (row % 2) * .12, .14 + row * .24), (x - HW3 / 2 - .2, -1.3 + k * .34 + (row % 2) * .12, .14 + row * .24), [(0, .12), (1, .12)], LOG if (row + k) % 3 else LOGE, seg=6, smooth=False))
S3.append(plump('WoodSnow', (.6, 1.75, .08), (x - HW3 / 2 - .47, -.55, 1.33), SNOW, crown=.04, bevel=.03))
for k, (sx_, lean) in enumerate(((x + .25, .2), (x + .4, .17))):
    T3.append(box('Ski', (.08, .03, 1.8), (sx_, -HD3 / 2 - .32, .9), (WOOL1, LOGE)[k], rot=(lean, 0, 0), bevel=.01))
T3.append(turned('SkiPole', (x - .02, -HD3 / 2 - .55, 0), (x + .02, -HD3 / 2 - .22, 1.3), [(0, .015), (1, .015)], IRON, seg=4, smooth=False))
for side, (cx_, cy_, sx_, sy_) in enumerate(((x, HD3 / 2 + .25, HW3 + .4, .9), (x + HW3 / 2 + .3, 0, .9, HD3), (x + 1.3, -HD3 / 2 - .3, 2.3, .7))):
    S3.append(ico('HutDrift', .5, (cx_, cy_, 0), SNOWS, scale=(sx_, sy_, .5), sub=1))
for parts in (P3, R3, S3, T3): put(join(parts, 'HutParts'), ph)

# ---- the summit cross on the pass: a cairn of frost-split stones, a larch cross with a little peaked roof over its head, a tin
# box for the summit book on the post, snow on the arms, a faded red-and-white ribbon tied below the crossbar
x = 268
sc_ = item('Road_summitcross', x); crng2 = random.Random(22)
P4, S4, T4 = [], [], []
for k in range(44):   # the cairn: big stones low, smaller up top, packed round the post's foot
    a = crng2.uniform(0, math.tau); lvl = k / 44; r = (1.0 - lvl * .8) * crng2.uniform(.18, 1.0)
    P4.append(ico('CairnStone', .3 - lvl * .13 + crng2.uniform(-.03, .05), (x + math.cos(a) * r, math.sin(a) * r * .9, .08 + lvl * 1.05), (STONE, STONED, STONEL)[k % 3],
                  scale=(1.3, 1.0, .7), sub=1, rot=(crng2.uniform(-.3, .3), crng2.uniform(-.3, .3), a)))
S4.append(ico('CairnSnow', .7, (x - .2, .15, .55), SNOW, scale=(1.3, 1.1, .45), sub=1))
S4.append(ico('CairnDrift', .9, (x + .2, .4, 0), SNOWS, scale=(2.2, 1.7, .4), sub=1))
LARCH = mat('Larch', 0x6B4B33, .85)
T4.append(box('CrossPost', (.18, .16, 3.6), (x, 0, 1.75), LARCH, bevel=.02))
T4.append(box('CrossBar', (1.6, .15, .16), (x, -.01, 2.75), LARCH, bevel=.02))
for sx in (-1, 1):   # the little roof over the head of the cross, its two boards and their snow
    T4.append(box('CrossRoof', (.36, .5, .035), (x + sx * .14, 0, 3.6), ROOF, rot=(0, sx * math.radians(35), 0), bevel=.005))
    S4.append(box('CrossRoofSnow', (.33, .46, .05), (x + sx * .145, 0, 3.64), SNOW, rot=(0, sx * math.radians(35), 0), bevel=.02))
    S4.append(turned('ArmSnow', (x + sx * .1, 0, 2.86), (x + sx * .78, 0, 2.86), [(0, .05), (.5, .055), (1, .03)], SNOW, seg=5, smooth=False))
for sx in (-1, 1):   # iron corner fittings where the bar crosses the post
    T4.append(box('Fitting', (.3, .17, .03), (x + sx * .2, -.01, 2.84), IRON))
T4.append(box('BookBox', (.26, .14, .32), (x, -.17, 1.55), PAIL, bevel=.015))
T4.append(box('BookLid', (.3, .17, .04), (x, -.17, 1.73), IRON, bevel=.01))
T4.append(torus('RibbonKnot', .1, .02, (x, 0, 2.45), WOOL1, seg=10, ring=4))
for k, (rx, rz, rot) in enumerate(((.06, 2.3, .25), (-.04, 2.25, -.3))):
    T4.append(box('RibbonTail', (.05, .01, .32), (x + rx, -.1, rz), (WOOL1, WOOL2)[k], rot=(0, rot, 0)))
for parts in (P4, S4, T4): put(join(parts, 'CrossParts'), sc_)
# ---- the lookout tower (Kevin 2026-12-13: "see the whole town from up there", with a fire-lookout reference photo): a timber
# fire-lookout tower across the road from the pull-out. Four steeply battered legs on stone footings, girts and X-braces, a
# zigzag stair climbing the outside of the front (two lanes side by side, landings at each end, hung off the legs on outriggers
# and outer posts), a wide deck with a walkway round a boarded cab (waist-high walls, open window bands, a door gap), a broad
# low hip roof, a lantern, and coin binoculars on the town side's walkway (-X; the front, -Y, faces the road).
# Parts named TCol* are its walkable collider (ramps, landings, deck, walls): they join into TowerCol, which mountain_road.gd
# hides; everything you see joins into NoColTower, which static_collision.gd skips.
X0 = 290.0
tw = item('Road_tower', X0)
TH, NF = 14.4, 8                    # the deck's height, the stair's flights
RISE = TH / NF
DK, CB = 3.4, 2.0                   # the deck's half-width (overhanging the leg tops), the cab's
LX = 2.6                            # landing centres at x = +-LX; flights run between x = +-(LX - .5)
LA, LB = -3.9, -4.9                 # lane centres in y: +x flights in A (next to the tower), -x flights in B (outside)
TW, TWD = mat('TowerWood', 0xB89A6A, .85), mat('TowerWoodDark', 0x8A7050, .88)
TROOF = mat('TowerRoof', 0x46606A, .7)
TWG, TWL = mat('TowerWoodGrey', 0x9C8A70, .9), mat('TowerWoodLight', 0xC9AE80, .82)   # weathered grey, fresh-cut replacement boards
TONES = [TW, TW, TW, TWG, TWD, TWL]
trng = random.Random(29)   # the tower's own hand: every board, lump and icicle a little different, the same every build
ICE_T = mat('Ice', 0xCFE3F0, .2)
TP, TC = [], []
def tp(o): TP.append(o); return o
def tc(o): TC.append(o); return o
def W3(x, y, z): return (X0 + x, y, z)
def legxy(z): return 2.95 - .95 * z / TH   # the legs lean in as they rise (2.95 at the ground, CB at the deck)
def prism(name, top, th, m):   # four top corners (x, y, z), dropped th straight down
    vs = [W3(*p) for p in top] + [W3(p[0], p[1], p[2] - th) for p in top]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
    me.update(); o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    bm_ = bmesh.new(); bm_.from_mesh(me); bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces); bm_.to_mesh(me); bm_.free()
    return o
def cwall(a, b, za, zb, h=1.05, t=.06):   # collider: a thin wall from (x, y) a to b, its foot rising za to zb, h tall
    d = Vector((b[0] - a[0], b[1] - a[1], 0)).normalized(); n = Vector((-d.y, d.x, 0)) * t / 2
    tc(prism('TColWall', [(a[0] - n.x, a[1] - n.y, za + h), (b[0] - n.x, b[1] - n.y, zb + h), (b[0] + n.x, b[1] + n.y, zb + h), (a[0] + n.x, a[1] + n.y, za + h)], h + .12, SNOW))
def cslab(x0, x1, y0, y1, z, th=.14):
    tc(prism('TColSlab', [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], th, SNOW))
def log(name, a, b, r, m=TW, seg=6):
    return tp(turned(name, W3(*a), W3(*b), [(0, r), (1, r * .95)], m, seg=seg, smooth=False))
def beam(name, a, b, w, h, m=TW):   # a sawn beam (square section) from a to b
    a, b = Vector(W3(*a)), Vector(W3(*b)); d = b - a
    o = box(name, (w, h, d.length), (a + b) / 2, m); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y')
    return tp(o)
def snowcap(a, b, r):   # a soft ridge of snow along a rail's top
    return tp(turned('TSnow', W3(a[0], a[1], a[2] + r * .8), W3(b[0], b[1], b[2] + r * .8), [(0, r * .5), (.12, r), (.88, r), (1, r * .5)], SNOW, seg=5, smooth=False))
# legs on stone footings, sunk 2.5 m so they meet any slope; girts and X-braces between them, none in the front's bottom bay
for sx in (-1, 1):
    for sy in (-1, 1):
        beam('TLeg', (sx * legxy(-2.5), sy * legxy(-2.5), -2.5), (sx * legxy(TH + .1), sy * legxy(TH + .1), TH + .1), .28, .28, TWD)
        tp(box('TFooting', (.75, .75, .5), W3(sx * legxy(0), sy * legxy(0), .05), STONE, bevel=.05))
        tp(ico('TFootSnow', .38, W3(sx * legxy(0), sy * legxy(0), .31), SNOW, scale=(1, 1, .28), sub=1))
        tc(box('TColLeg', (.36, .36, 3.0), W3(sx * legxy(1.2), sy * legxy(1.2), 1.2), SNOW))
GZ = [0.4, 3.6, 7.2, 10.8, TH - .3]
faces = [((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))]
for fi, (p, q) in enumerate(faces):
    for z in GZ[1:]:
        L = legxy(z); beam('TGirt', (p[0] * L, p[1] * L, z), (q[0] * L, q[1] * L, z), .16, .2)
    for k in range(len(GZ) - 1):
        if fi == 0 and k == 0: continue
        za, zb = GZ[k], GZ[k + 1]; La, Lb = legxy(za), legxy(zb)
        beam('TBrace', (p[0] * La, p[1] * La, za), (q[0] * Lb, q[1] * Lb, zb), .12, .14)
        beam('TBrace', (q[0] * La, q[1] * La, za), (p[0] * Lb, p[1] * Lb, zb), .12, .14)
# the stair: flight k climbs from the landing at x = -dir*LX to the one at +dir*LX, in lane A going +x, lane B going -x
YO, YI = LB - .5, LA + .5            # the stair's outer and inner edges in y
for k in range(NF):
    dr = 1 if k % 2 == 0 else -1; ly = LA if dr > 0 else LB
    za, zb = k * RISE, (k + 1) * RISE
    x0, x1 = -dr * (LX - .5), dr * (LX - .5)
    tc(prism('TColRamp', [(x0, ly - .5, za + .02), (x1, ly - .5, zb + .02), (x1, ly + .5, zb + .02), (x0, ly + .5, za + .02)], .14, SNOW))
    for e in (ly - .47, ly + .47):
        cwall((x0, e), (x1, e), za, zb)
        beam('TStringer', (x0, e, za - .12), (x1, e, zb - .12), .07, .22, TWD)
        for t in (0.0, .5, 1.0):
            z = za + (zb - za) * t; x = x0 + (x1 - x0) * t
            log('TPost', (x, e, z - .1), (x, e, z + .95), .04)
        log('TRail', (x0, e, za + .92), (x1, e, zb + .92), .04)
        log('TRailMid', (x0, e, za + .5), (x1, e, zb + .5), .03)
        if k % 2 == 0: snowcap((x0, e, za + .92), (x1, e, zb + .92), .04)
    NT = 9
    for i in range(NT):
        t = (i + .5) / NT; x = x0 + (x1 - x0) * t; z = za + RISE * (i + 1) / (NT + 1)
        tp(box('TTread', (.38, .92, .05), W3(x, ly, z), TW, bevel=.01))
        if (i + k) % 4 == 0:   # snow blown onto a few treads
            tp(ico('TTreadSnow', .15, W3(x, ly + .25, z + .035), SNOW, scale=(1.2, 1.6, .28), sub=1))
    # the landing at its top: across both lanes, on outriggers from the front legs; rails on its open sides
    lx = dr * LX; top = k == NF - 1
    cslab(lx - .5, lx + .5, YO, YI, zb + .02)
    tp(box('TLanding', (1.0, 2.0, .08), W3(lx, (YO + YI) / 2, zb - .02), TW, bevel=.01))
    tp(plump('TLandSnow', (.8, 1.6, .06), W3(lx, (YO + YI) / 2, zb + .03), SNOW, crown=.03, bevel=.03))
    L = legxy(zb)
    beam('TOutrigger', (dr * L, -L, zb - .16), (dr * L, YO - .1, zb - .16), .16, .2, TWD)
    beam('TOutStrut', (dr * legxy(zb - 1.6), -legxy(zb - 1.6), zb - 1.6), (dr * L, YO + .3, zb - .2), .1, .12)
    ends = [((lx + dr * .47, YO), (lx + dr * .47, YI)), ((lx - .5, YO + .03), (lx + .5, YO + .03))]
    if not top: ends.append(((lx - .5, YI - .03), (lx + .5, YI - .03)))   # the top landing opens onto the deck
    for a, b in ends:
        cwall(a, b, zb, zb)
        log('TRail', (a[0], a[1], zb + .92), (b[0], b[1], zb + .92), .04)
        log('TRailMid', (a[0], a[1], zb + .5), (b[0], b[1], zb + .5), .03)
# the stair's outer posts, from the ground to the top landing
for sx in (-1, 1):
    beam('TStairPost', (sx * (LX + .45), YO - .05, -1.0), (sx * (LX + .45), YO - .05, TH + 1.0), .18, .18, TWD)
    tp(box('TFooting', (.5, .5, .4), W3(sx * (LX + .45), YO - .05, .05), STONE, bevel=.04))
cslab(-LX - .5, -LX + .5, YO, YI, .12, .3)   # the bottom landing, on the ground
tp(box('TLanding', (1.0, 2.0, .1), W3(-LX, (YO + YI) / 2, .04), TW, bevel=.01))
# the deck: planks on joists, knee braces from the legs to its overhang, a walkway rail open where the stair arrives and at the
# front's other corner, where the zipline's jetty goes out (build_clay_zipline.py)
cslab(-DK, DK, -DK, DK, TH + .02, .18)
PW = .19
for i in range(int(2 * DK / PW)):   # planks across x, each its own tone and a hair off level; a gap between them
    x = -DK + PW * (i + .5)
    tp(box('TDeck', (PW - .015, 2 * DK, .1), W3(x, 0, TH - .04 + trng.uniform(-.006, .006)), trng.choice(TONES), rot=(trng.uniform(-.004, .004), 0, 0), bevel=.012))
for xb in (-DK + .15, -1.0, 1.0, DK - .15):
    beam('TJoist', (xb, -DK, TH - .22), (xb, DK, TH - .22), .14, .2, TWD)
for sx in (-1, 1):
    for sy in (-1, 1):
        L = legxy(TH - 1.6)
        beam('TKnee', (sx * L, sy * L, TH - 1.6), (sx * (DK - .3), sy * (DK - .3), TH - .3), .12, .14)
RIM = [((-LX + .5, -DK), (2.72, -DK)), ((DK, -2.3), (DK, DK)), ((DK, DK), (-DK, DK)), ((-DK, DK), (-DK, -DK))]
for a, b in RIM:
    cwall(a, b, TH, TH, 1.1)
    n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 1.0))
    for i in range(n + 1):
        t = i / n; p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        log('TRimPost', (p[0], p[1], TH - .3), (p[0], p[1], TH + 1.05), .05, TWD)
    log('TRimRail', (a[0], a[1], TH + 1.02), (b[0], b[1], TH + 1.02), .055)
    log('TRimRail', (a[0], a[1], TH + .55), (b[0], b[1], TH + .55), .04)
    snowcap((a[0], a[1], TH + 1.02), (b[0], b[1], TH + 1.02), .055)
log('TRimPost', (-DK, -DK, TH - .3), (-DK, -DK, TH + 1.05), .05, TWD)   # the corner by the stair's arrival
cwall((-DK, -DK), (-LX - .5, -DK), TH, TH, 1.1)
# the cab: boarded to the waist, an open window band (shutters propped out as awnings), a door gap on the front, posts
CH, WS = 2.4, 1.05                  # the cab's wall height, its sill
DOOR = (-1.3, -.4)                  # the door gap on the front wall, in x
CWALLS = [((-CB, -CB), (DOOR[0], -CB)), ((DOOR[1], -CB), (CB, -CB)), ((CB, -CB), (CB, CB)), ((CB, CB), (-CB, CB)), ((-CB, CB), (-CB, -CB))]
for a, b in CWALLS:
    cwall(a, b, TH, TH, CH)
    d = Vector((b[0] - a[0], b[1] - a[1], 0)); L = d.length; c = (Vector((a[0], a[1], 0)) + Vector((b[0], b[1], 0))) / 2
    ang = math.atan2(d.y, d.x)
    t = 0.0
    while t < L - .02:   # vertical boards, 15-26 cm wide, butted with a dark crack between; the odd one a newer, paler board
        bw = min(trng.uniform(.15, .26), L - t); p = Vector((a[0], a[1], 0)) + d.normalized() * (t + bw / 2)
        bh = WS + trng.uniform(-.03, .02)
        tp(box('TCabBoard', (bw - .012, .07, bh), W3(p.x, p.y, TH + bh / 2), trng.choice(TONES), rot=(0, 0, ang + trng.uniform(-.01, .01)), bevel=.008))
        t += bw
    n_ = Vector((-d.y, d.x, 0)).normalized()
    tp(box('TCabBack', (L, .02, WS - .02), W3(c.x + n_.x * .03, c.y + n_.y * .03, TH + WS / 2), TWD, rot=(0, 0, ang)))   # dark behind the cracks
    for z in (.22, WS - .2):   # battens across the boards, inside
        tp(box('TBatten', (L - .1, .03, .09), W3(c.x + n_.x * .05, c.y + n_.y * .05, TH + z), TWD, rot=(0, 0, ang)))
    tp(box('TSill', (L + .1, .2, .06), W3(c.x, c.y, TH + WS + .03), TWD, rot=(0, 0, ang)))
    tp(plump('TSillSnow', (L, .16, .05), W3(c.x, c.y, TH + WS + .08), SNOW, crown=.02, bevel=.02, rot=(0, 0, ang)))
    tp(box('THeader', (L + .1, .14, .16), W3(c.x, c.y, TH + CH - .08), TWD, rot=(0, 0, ang)))
    n_ = int(L / .9)
    for i in range(1, n_):   # window mullions
        p = Vector((a[0], a[1], 0)).lerp(Vector((b[0], b[1], 0)), i / n_)
        log('TMullion', (p.x, p.y, TH + WS), (p.x, p.y, TH + CH - .1), .03, TWD)
for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    beam('TCabPost', (sx * CB, sy * CB, TH), (sx * CB, sy * CB, TH + CH + .05), .16, .16, TWD)
for x in DOOR:
    beam('TDoorPost', (x, -CB, TH), (x, -CB, TH + CH), .12, .12, TWD)
for k, (a, b) in enumerate([((-CB, -CB), (CB, -CB)), ((CB, -CB), (CB, CB)), ((CB, CB), (-CB, CB)), ((-CB, CB), (-CB, -CB))]):
    d = Vector((b[0] - a[0], b[1] - a[1], 0)); n_ = Vector((d.y, -d.x, 0)).normalized(); c = (Vector((a[0], a[1], 0)) + Vector((b[0], b[1], 0))) / 2
    # the shutter, hinged at the header and propped out 70 degrees as an awning (its rot tilts about the wall's own line)
    sh = box('TShutter', (d.length - .2, .05, .9), W3(c.x + n_.x * .48, c.y + n_.y * .48, TH + CH - .1 - .15), TW, rot=(math.radians(-70), 0, math.atan2(d.y, d.x)), bevel=.01)
    tp(sh)
    tp(box('TShutterSnow', (d.length - .3, .3, .04), W3(c.x + n_.x * .5, c.y + n_.y * .5, TH + CH - .02), SNOW, rot=(math.radians(-20), 0, math.atan2(d.y, d.x)), bevel=.015))
    for t in (.15, .85):   # the props
        p = Vector((a[0], a[1], 0)).lerp(Vector((b[0], b[1], 0)), t)
        log('TShutterProp', (p.x + n_.x * .05, p.y + n_.y * .05, TH + WS + .05), (p.x + n_.x * .8, p.y + n_.y * .8, TH + CH - .3), .02, TWD)
# the roof: a broad low hip over the whole deck, standing-seam tin, snow on every slope, a little ridge vent
RZ, RR, RO = TH + CH + .05, 1.0, DK + .35   # eaves height, rise to the peak, overhang half-width
pk = (0, 0, RZ + RR)
for k in range(4):
    ang = k * math.pi / 2; ca, sa = math.cos(ang), math.sin(ang)
    def rot(x, y): return (x * ca - y * sa, x * sa + y * ca)
    p1, p2 = rot(-RO, -RO), rot(RO, -RO)
    tp(tri_mesh('TRoof', [W3(p1[0], p1[1], RZ), W3(p2[0], p2[1], RZ), W3(0, 0, RZ + RR)], TROOF))
    tp(tri_mesh('TRoofUnder', [W3(0, 0, RZ + RR - .06), W3(p2[0], p2[1], RZ - .06), W3(p1[0], p1[1], RZ - .06)], TWD))
    def on_roof(u, v, lift):   # face-local (u along the eave, v from the eave -RO up toward the peak 0) to a point on the slope
        x_, y_ = rot(u, v); return W3(x_, y_, RZ + RR * (1 + v / RO) + lift)
    u = -RO + .3
    while u < RO - .2:   # standing seams, from the eave up to where the hip cuts them off
        tp(turned('TSeam', on_roof(u, -RO, .02), on_roof(u, -max(abs(u), .05), .02), [(0, .018), (1, .018)], TROOF, seg=4, smooth=False))
        u += .42
    # the snow: a cap over the upper slope whose lower edge wanders, lumps along it; the tin shows below with its seams
    SN = 9; edge = [(-RO + .2 + (2 * RO - .4) * i / SN, -RO + trng.uniform(.45, .9)) for i in range(SN + 1)]
    for i in range(SN):
        (u0, v0), (u1, v1) = edge[i], edge[i + 1]
        if -abs(u0) < v0 or -abs(u1) < v1: continue
        tp(tri_mesh('TRoofSnow', [on_roof(u0, v0, .07), on_roof(u1, v1, .07), on_roof(0, -.02, .09)], SNOW))
        tp(ico('TRoofLump', trng.uniform(.12, .2), on_roof((u0 + u1) / 2, (v0 + v1) / 2, .06), SNOW, scale=(1.8, 1.1, .5), sub=1))
    e1, e2 = rot(-RO, -RO), rot(RO, -RO)
    log('TFascia', (e1[0], e1[1], RZ - .03), (e2[0], e2[1], RZ - .03), .06, TWD)
    u = -RO + .15
    while u < RO - .1:   # icicles: mostly short, now and then a long one with a little one beside it
        ln = trng.uniform(.08, .22) if trng.random() < .78 else trng.uniform(.32, .6)
        x_, y_ = rot(u, -RO - .02)
        tp(cone('TIcicle', .022 if ln < .3 else .032, .002, ln, W3(x_, y_, RZ - .06 - ln / 2), ICE_T, verts=4, rot=(math.pi, 0, 0)))
        if ln > .3:
            x2, y2 = rot(u + .06, -RO - .02); tp(cone('TIcicle', .016, .002, ln * .4, W3(x2, y2, RZ - .06 - ln * .2), ICE_T, verts=4, rot=(math.pi, 0, 0)))
        u += trng.uniform(.18, .45)
for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):   # rafters to the cab posts
    beam('TRafter', (sx * CB, sy * CB, TH + CH), (sx * RO * .95, sy * RO * .95, RZ - .1), .1, .12, TWD)
tp(box('TVent', (.4, .4, .25), W3(0, 0, RZ + RR + .05), TROOF, bevel=.03))
tp(ico('TVentSnow', .26, W3(0, 0, RZ + RR + .2), SNOW, scale=(1, 1, .4), sub=1))
tp(turned('TLampChain', W3(0, 0, TH + CH), W3(0, 0, TH + CH - .4), [(0, .015), (1, .015)], IRON, seg=4))
tp(box('TLampCap', (.22, .22, .06), W3(0, 0, TH + CH - .42), IRON))
tp(box('TLampGlass', (.16, .16, .22), W3(0, 0, TH + CH - .57), FLAME))
tp(box('TLampBase', (.2, .2, .04), W3(0, 0, TH + CH - .7), IRON))
put(empty('LampTower', W3(0, 0, TH + CH - .57)), tw)
# inside, lived in (Kevin 2026-12-13: "fill the inside ... give it life"): the fire-finder on its pedestal in the middle, a pot-belly
# stove in the back corner with its pipe out through the roof ("SmokeTower" smokes like any chimney), a kettle on it and wood
# by it, a cot with a wool blanket and a trunk under it, a desk with the logbook, a radio and an oil lamp, shelves of tins and
# books, a braided rug, socks and mittens drying on a line by the stove, a coat on a peg; out on the deck firewood, a shovel,
# snowshoes, a thermometer and a bird feeder; a weather vane and wind cups up on the roof.
WOODIN = mat('TowerWoodIn', 0x9A7A52, .85)
TIN, ENAMEL = mat('Tin', 0x8D9298, .45), mat('EnamelBlue', 0x3F6E9A, .35)
STOVE = mat('StoveIron', 0x26272A, .55)
PAPER, LEATHER = mat('Paper', 0xEDE3CC, .9), mat('Leather', 0x6A3F28, .7)
BOOKS = [mat('BookRed', 0x8E3B30, .8), mat('BookGreen', 0x3F5F45, .8), mat('BookBlue', 0x34506E, .8), mat('BookOchre', 0xB48A3C, .8), LEATHER]
def at_(x, y, z): return W3(x, y, TH + z)
# the fire-finder: a turned pedestal, a round top with the map under glass, the brass sighting ring and its two sights
tp(turned('TFinderPed', at_(0, .1, 0), at_(0, .1, .9), [(0, .28), (.06, .2), (.12, .09), (.85, .08), (.95, .14), (1, .16)], WOODIN, seg=10))
tp(turned('TFinderTop', at_(0, .1, .9), at_(0, .1, .97), [(0, .46), (1, .46)], TWD, seg=20))
tp(turned('TMap', at_(0, .1, .97), at_(0, .1, .975), [(0, .42), (1, .42)], mat('TowerMap', 0xDCCFA8, .8), seg=20))
tp(torus('TFinderRing', .43, .016, at_(0, .1, .985), BRASS, seg=28, ring=4))
for ang_ in (0.4, 0.4 + math.pi):
    tp(box('TFinderSight', (.03, .02, .12), at_(math.cos(ang_) * .43, .1 + math.sin(ang_) * .43, 1.04), BRASS))
tp(box('TFinderBar', (.86, .02, .01), at_(0, .1, 1.0), BRASS, rot=(0, 0, .4)))
for k in range(5):   # pencil marks: little sighting lines inked on the map
    a_ = trng.uniform(0, 6.28); tp(box('TMapLine', (trng.uniform(.08, .2), .004, .002), at_(math.cos(a_) * .2, .1 + math.sin(a_) * .2, .978), mat('Ink', 0x2B2A33, .9), rot=(0, 0, a_)))
tc(box('TColFinder', (.9, .9, 1.0), at_(0, .1, .5), SNOW))
# the stove in the back right corner on a stone hearth, a tin heat shield behind it
SX, SY = 1.35, 1.4
tp(box('THearth', (.9, .9, .08), at_(SX, SY, .04), STONE, bevel=.02))
tp(box('TShield', (.95, .03, .9), at_(SX, CB - .06, .55), TIN, bevel=.01)); tp(box('TShield', (.03, .95, .9), at_(CB - .06, SY, .55), TIN, bevel=.01))
tp(turned('TStove', at_(SX, SY, .14), at_(SX, SY, .85), [(0, .2), (.12, .25), (.45, .29), (.8, .24), (.92, .2), (1, .15)], STOVE, seg=12))
for k in range(3): tp(turned('TStoveLeg', at_(SX + math.cos(k * 2.1) * .17, SY + math.sin(k * 2.1) * .17, .08), at_(SX + math.cos(k * 2.1) * .15, SY + math.sin(k * 2.1) * .15, .2), [(0, .03), (1, .025)], STOVE, seg=5))
tp(box('TStoveDoor', (.03, .16, .14), at_(SX - .285, SY, .4), STOVE, bevel=.01))
tp(box('TStoveGlow', (.01, .11, .05), at_(SX - .3, SY, .36), EMBER))   # the fire showing through the draught slot
tp(turned('TStoveTop', at_(SX, SY, .85), at_(SX, SY, .9), [(0, .19), (1, .19)], STOVE, seg=12))
PIPE_TOP = RZ + RR * (1 - max(SX, SY) / RO) + .5
tp(turned('TPipe', at_(SX + .08, SY + .05, .9), W3(SX + .08, SY + .05, PIPE_TOP), [(0, .065), (1, .065)], STOVE, seg=8))
tp(cone('TPipeCap', .14, .02, .1, W3(SX + .08, SY + .05, PIPE_TOP + .14), STOVE, verts=8))
for k in range(3): log('TPipeCapLeg', (SX + .08 + math.cos(k * 2.1) * .06, SY + .05 + math.sin(k * 2.1) * .06, PIPE_TOP), (SX + .08 + math.cos(k * 2.1) * .1, SY + .05 + math.sin(k * 2.1) * .1, PIPE_TOP + .1), .01, STOVE)
put(empty('SmokeTower', W3(SX + .08, SY + .05, PIPE_TOP + .2)), tw)
tp(turned('TKettle', at_(SX - .05, SY - .04, .9), at_(SX - .05, SY - .04, 1.1), [(0, .1), (.3, .12), (.8, .09), (1, .04)], ENAMEL, seg=10))
tp(turned('TKettleSpout', at_(SX + .05, SY - .04, .97), at_(SX + .14, SY - .04, 1.07), [(0, .02), (1, .012)], ENAMEL, seg=5))
tp(torus('TKettleHandle', .06, .008, at_(SX - .05, SY - .04, 1.13), IRON, rot=(math.pi / 2, 0, 0), seg=10, ring=3))
tc(box('TColStove', (.8, .8, 1.1), at_(SX, SY, .55), SNOW))
for k in range(7):   # split wood in a crate by the stove
    tp(turned('TStoveWood', at_(SX - .62 + trng.uniform(-.04, .04), SY + .35 - .26 + k * .075, .12 + (k % 3) * .09), at_(SX - .62 + trng.uniform(-.04, .04), SY + .35 + .14 + k * .075 - .3, .14 + (k % 3) * .09), [(0, .045), (1, .04)], trng.choice((LOG, LOGD, TWL)), seg=5, smooth=False))
tp(box('TWoodCrate', (.34, .5, .2), at_(SX - .62, SY + .25, .1), TWD, bevel=.01))
# the cot along the left wall: frame, a ticking mattress, a red wool blanket folded back, a pillow, a quilt at its foot
CX0, CY0, CY1 = -1.55, -.35, 1.75
tp(box('TCotFrame', (.72, CY1 - CY0, .08), at_(CX0, (CY0 + CY1) / 2, .4), WOODIN, bevel=.015))
for sx_ in (-.32, .32):
    for sy_ in (CY0 + .06, CY1 - .06): beam('TCotLeg', (CX0 + sx_, sy_, 0), (CX0 + sx_, sy_, .4), .06, .06, WOODIN)
tp(plump('TMattress', (.66, CY1 - CY0 - .06, .13), at_(CX0, (CY0 + CY1) / 2, .5), mat('Ticking', 0xD9D2C2, .95), crown=.025, bevel=.04))
tp(plump('TBlanket', (.7, 1.25, .05), at_(CX0, CY0 + .7, .57), WOOL1, crown=.02, bevel=.025))
tp(plump('TBlanketFold', (.7, .22, .07), at_(CX0, CY0 + 1.38, .6), WOOL2, crown=.02, bevel=.03))
tp(plump('TPillow', (.5, .3, .1), at_(CX0, CY1 - .22, .62), WOOL2, crown=.04, bevel=.04, rot=(0, 0, .08)))
tp(plump('TQuilt', (.55, .4, .12), at_(CX0 + .05, CY0 + .25, .63), WOOL3, crown=.03, bevel=.04, rot=(0, 0, -.12)))
tp(box('TTrunk', (.45, .7, .32), at_(CX0 + .05, .55, .16), LEATHER, bevel=.02))
for dy in (-.2, .2): tp(box('TTrunkBand', (.47, .03, .34), at_(CX0 + .05, .55 + dy, .16), BRASS))
tc(box('TColCot', (.75, CY1 - CY0, .7), at_(CX0, (CY0 + CY1) / 2, .35), SNOW))
# the desk along the right wall, front half: logbook open with a pencil, the radio with its dial lit, an oil lamp, a mug
DX, DY = 1.6, -1.05
tp(box('TDesk', (.6, 1.3, .05), at_(DX, DY, .78), WOODIN, bevel=.01))
for sy_ in (-.58, .58): tp(box('TDeskSide', (.56, .05, .76), at_(DX, DY + sy_, .38), WOODIN))
tp(box('TLogbook', (.3, .42, .02), at_(DX - .05, DY + .25, .815), PAPER, rot=(0, 0, .1)))
tp(box('TLogCover', (.32, .44, .01), at_(DX - .05, DY + .25, .803), LEATHER, rot=(0, 0, .1)))
for k in range(6): tp(box('TLogLine', (.2, .004, .002), at_(DX - .05, DY + .12 + k * .045, .827), mat('Ink', 0x2B2A33, .9), rot=(0, 0, .1)))
tp(turned('TPencil', at_(DX - .2, DY + .05, .82), at_(DX - .08, DY + .15, .82), [(0, .006), (1, .006)], mat('PencilYellow', 0xE0B23A, .6), seg=6))
tp(box('TRadio', (.3, .4, .26), at_(DX + .1, DY - .35, .94), mat('RadioCase', 0x4B3A2C, .6), bevel=.02))
tp(box('TRadioFace', (.01, .3, .12), at_(DX - .055, DY - .35, .97), mat('RadioCloth', 0xB9A886, .9)))
tp(box('TRadioDial', (.012, .1, .04), at_(DX - .057, DY - .4, 1.05), glow('DialGlow', 0xFFCF7A, 2.0)))
for dy in (-.25, -.45): tp(turned('TRadioKnob', at_(DX - .05, DY + dy - .0, .87), at_(DX - .08, DY + dy, .87), [(0, .025), (1, .022)], IRON, seg=8))
tp(turned('TAntenna', at_(DX + .15, DY - .5, 1.07), at_(DX + .2, DY - .62, 1.6), [(0, .006), (1, .004)], TIN, seg=4))
tp(turned('TOilLamp', at_(DX + .05, DY + .5, .8), at_(DX + .05, DY + .5, .98), [(0, .07), (.3, .08), (.5, .03), (.55, .05), (1, .04)], BRASS, seg=10))
tp(turned('TOilChimney', at_(DX + .05, DY + .5, .98), at_(DX + .05, DY + .5, 1.12), [(0, .035), (.4, .05), (1, .03)], glow('OilFlame', 0xFFC873, 3.0), seg=8))
tp(turned('TMug', at_(DX - .15, DY - .02, .8), at_(DX - .15, DY - .02, .9), [(0, .04), (1, .045)], ENAMEL, seg=8))
tp(torus('TMugHandle', .028, .007, at_(DX - .15, DY + .03, .85), ENAMEL, rot=(math.pi / 2, 0, math.pi / 2), seg=8, ring=3))
tc(box('TColDesk', (.6, 1.3, .85), at_(DX, DY, .42), SNOW))
tp(turned('TChair', at_(DX - .55, DY + .1, 0), at_(DX - .55, DY + .1, .46), [(0, .17), (.1, .06), (.9, .06), (.92, .19), (1, .19)], WOODIN, seg=8))
# shelves on the back wall's left half, under the sill: tins, jars, books leaning, a little clock
for z in (.35, .72):
    tp(box('TShelf', (1.2, .22, .03), at_(-.75, CB - .16, z), WOODIN, bevel=.005))
    x = -1.3
    while x < -.2:
        r_ = trng.random()
        if r_ < .45:   # a book, sometimes leaning
            bw = trng.uniform(.03, .06); bh = trng.uniform(.17, .25)
            tp(box('TBook', (bw, .16, bh), at_(x, CB - .16, z + .015 + bh / 2), trng.choice(BOOKS), rot=(0, trng.choice((0, 0, .15)), 0), bevel=.004)); x += bw + .005
        elif r_ < .75:   # a tin
            tp(turned('TTin', at_(x + .04, CB - .16, z + .015), at_(x + .04, CB - .16, z + .015 + trng.uniform(.08, .14)), [(0, .04), (1, .04)], trng.choice((TIN, ENAMEL, WOOL1)), seg=8)); x += .1
        else:   # a jar of something
            tp(turned('TJar', at_(x + .045, CB - .16, z + .015), at_(x + .045, CB - .16, z + .16), [(0, .04), (.8, .045), (.85, .03), (1, .035)], trng.choice((mat('JarHoney', 0xC98A2B, .25), mat('JarJam', 0x7A2333, .25), ICE_T)), seg=8)); x += .11
tp(box('TClock', (.12, .06, .14), at_(-.3, CB - .16, .82), WOODIN, bevel=.01))
tp(turned('TClockFace', at_(-.3, CB - .19, .82), at_(-.3, CB - .195, .82), [(0, .045), (1, .045)], PAPER, seg=10))
# a braided rag rug, a line of drying socks and mittens near the stove, a coat on a peg by the door, a broom
for k, (rr, m_) in enumerate(((.6, WOOL1), (.52, WOOL2), (.42, WOOL3), (.3, WOOL1), (.18, WOOL2))):
    tp(turned('TRug', at_(-.3, -1.0, .005 + k * .001), at_(-.3, -1.0, .012 + k * .001), [(0, rr), (1, rr)], m_, seg=18))
tp(turned('TLine', at_(.4, CB - .1, 2.0), at_(CB - .1, .2, 2.0), [(0, .005), (1, .005)], PEG if 'PEG' in globals() else TWL, seg=3))
for k, (t_, m_) in enumerate(((.2, WOOL1), (.42, WOOL2), (.62, WOOL3), (.82, WOOL1))):
    q = Vector((.4, CB - .1, 0)).lerp(Vector((CB - .1, .2, 0)), t_)
    tp(plump('TSock', (.08, .03, .22), at_(q.x, q.y, 1.87 - .03 * math.sin(t_ * math.pi)), m_, crown=.01, bevel=.015, rot=(0, 0, math.radians(-45))))
beam('TPeg', (-.25, -CB + .08, 1.5), (-.25, -CB + .2, 1.52), .03, .03, WOODIN)
tp(plump('TCoat', (.42, .12, .75), at_(-.25, -CB + .14, 1.1), mat('CoatWool', 0x5B3B2B, .95), crown=.03, bevel=.05))
tp(box('THat', (.18, .18, .08), at_(-.25, -CB + .2, 1.55), WOOL3, bevel=.03))
tp(turned('TBroom', at_(-1.85, -1.85, .02), at_(-1.78, -1.75, 1.3), [(0, .012), (1, .012)], WOODIN, seg=5))
tp(cone('TBroomHead', .1, .03, .3, at_(-1.85, -1.85, .16), mat('Straw', 0xC9A85A, .9), verts=6))
# out on the deck: split wood stacked against the cab's right wall, a shovel and snowshoes by the door, a thermometer on the
# door post, a bird feeder hung from the eave on the town side
for row in range(4):
    for k in range(9):
        y_ = -1.4 + k * .3 + (.15 if row % 2 else 0)
        if y_ > 1.6: continue
        tp(turned('TStack', W3(CB + .12, y_, TH + .1 + row * .13), W3(CB + .52, y_ + trng.uniform(-.03, .03), TH + .1 + row * .13), [(0, .065), (1, .06)], trng.choice((LOG, LOGD, TWL, TW)), seg=6, smooth=False))
        tp(turned('TStackEnd', W3(CB + .52, y_, TH + .1 + row * .13), W3(CB + .525, y_, TH + .1 + row * .13), [(0, .055), (1, .055)], LOGE, seg=6))
tp(plump('TStackSnow', (.42, 2.6, .08), W3(CB + .32, .1, TH + .58), SNOW, crown=.03, bevel=.03))
tc(box('TColStack', (.45, 3.0, .6), W3(CB + .32, .1, TH + .3), SNOW))
tp(turned('TShovel', W3(-.15, -CB - .12, TH), W3(-.05, -CB - .18, TH + 1.15), [(0, .015), (1, .015)], WOODIN, seg=5))
tp(box('TShovelBlade', (.26, .03, .32), W3(-.16, -CB - .13, TH + .17), TIN, rot=(.08, 0, 0), bevel=.01))
for dx in (-1.55, -1.75):   # snowshoes leaning on the wall left of the door
    tp(torus('TSnowshoe', .14, .012, W3(dx, -CB - .1, TH + .5), WOODIN, rot=(math.radians(80), 0, 0), seg=12, ring=3))
    tp(box('TSnowshoeWeb', (.22, .005, .5), W3(dx, -CB - .1, TH + .5), mat('Rawhide', 0xCDB48A, .8), rot=(math.radians(-10), 0, 0)))
tp(box('TThermo', (.06, .015, .3), W3(DOOR[1] + .1, -CB - .07, TH + 1.5), PAPER))
tp(box('TThermoRed', (.008, .018, .14), W3(DOOR[1] + .1, -CB - .075, TH + 1.42), mat('ThermoRed', 0xC0392B, .4)))
FX, FY = -RO + .5, 1.6
log('TFeederString', (FX, FY, RZ - .05), (FX, FY, RZ - .5), .004, TWL)
tp(box('TFeederTray', (.25, .25, .03), W3(FX, FY, RZ - .7), TWD))
tp(cone('TFeederRoof', .22, .01, .12, W3(FX, FY, RZ - .48), TWD, verts=4, rot=(0, 0, math.radians(45))))
tp(box('TFeederSeed', (.18, .18, .03), W3(FX, FY, RZ - .68), mat('Seed', 0x8A6A3A, .95)))
tp(ico('TFeederSnow', .14, W3(FX, FY, RZ - .41), SNOW, scale=(1.2, 1.2, .4), sub=1))
# up on the roof by the vent: a weather vane (arrow and tail) and a cup anemometer
tp(turned('TVaneRod', W3(0, 0, RZ + RR + .1), W3(0, 0, RZ + RR + 1.1), [(0, .015), (1, .012)], IRON, seg=5))
tp(box('TVaneArrow', (.6, .01, .03), W3(.05, 0, RZ + RR + .95), IRON, rot=(0, 0, .6)))
tp(box('TVaneTail', (.14, .008, .14), W3(-.2, -.15, RZ + RR + .95), IRON, rot=(0, 0, .6)))
for k, ax in enumerate(((1, 0), (0, 1))):
    tp(box('TVaneNS', (.3 if k == 0 else .01, .01 if k == 0 else .3, .01), W3(0, 0, RZ + RR + .8), IRON))
for k in range(3):
    a_ = k * 2.094
    log('TCupArm', (0, 0, RZ + RR + 1.15), (math.cos(a_) * .18, math.sin(a_) * .18, RZ + RR + 1.15), .006, IRON)
    tp(ico('TCup', .04, W3(math.cos(a_) * .18, math.sin(a_) * .18, RZ + RR + 1.15), TIN, scale=(1, .6, 1), sub=1))
# coin binoculars on the town side's walkway: a post bolted to the deck, a yoke, the twin barrels with a hood, a coin box
BX, BY = -DK + .35, 0.0   # out on the walkway's rail side, leaving room to walk past
BH = .3                   # raised so the eyepieces look over the deck's rail
VG = mat('ViewerGreen', 0x2F5E4A, .5)
tp(turned('TBinoPost', W3(BX, BY, TH), W3(BX, BY, TH + BH + 1.0), [(0, .09), (.06, .06), (.94, .05), (1, .07)], IRON, seg=8))
tp(turned('TBinoYoke', W3(BX, BY - .17, TH + BH + 1.08), W3(BX, BY + .17, TH + BH + 1.08), [(0, .035), (1, .035)], IRON, seg=6))
for sy in (-1, 1):
    tp(turned('TBinoBarrel', W3(BX + .22, BY + sy * .085, TH + BH + 1.15), W3(BX - .24, BY + sy * .085, TH + BH + 1.15), [(0, .07), (.2, .075), (.75, .075), (.85, .095), (1, .1)], VG, seg=10))
    tp(turned('TBinoEyecup', W3(BX + .22, BY + sy * .085, TH + BH + 1.15), W3(BX + .3, BY + sy * .085, TH + BH + 1.15), [(0, .045), (1, .05)], IRON, seg=8))
    tp(turned('TBinoLens', W3(BX - .24, BY + sy * .085, TH + BH + 1.15), W3(BX - .245, BY + sy * .085, TH + BH + 1.15), [(0, .085), (1, .085)], ICE, seg=10))
tp(box('TBinoHood', (.5, .36, .05), W3(BX - .02, BY, TH + BH + 1.25), VG, bevel=.015))
tp(box('TBinoCoin', (.12, .1, .16), W3(BX + .05, BY - .13, TH + BH + .78), VG, bevel=.01))
tp(box('TBinoSlot', (.005, .04, .01), W3(BX + .11, BY - .13, TH + BH + .82), BRASS))
tp(ico('TBinoSnow', .12, W3(BX - .02, BY, TH + BH + 1.28), SNOW, scale=(1.8, 1.2, .3), sub=1))
tc(box('TColBino', (.3, .3, 1.5), W3(BX, BY, TH + .75), SNOW))
put(empty('BinoAt', W3(BX, BY, TH)), tw)
for o in TP: put(o, tw)
for o in TC: put(o, tw)

# ---- life along the drive (Kevin 2026-12-13: "fill the drive up with life"): the props the people of road_life.gd use. Each
# faces -Y (the road, or what they look at); the empties name where people stand or sit (road_life.gd reads them by name).
LRNG = random.Random(77)
CANVAS, CANVAS2 = mat('CanvasRed', 0xA8473A, .9), mat('CanvasKhaki', 0xB7A57A, .92)
ORANGE, ENAM, ENAMR = mat('FlagOrange', 0xE0772B, .6), mat('EnamelBlue', 0x3F6E9A, .35), mat('EnamelRed', 0xA83A30, .35)
TINM, BLACK = mat('Tin', 0x8D9298, .45), mat('Rubber', 0x1E1F22, .8)
LAKEICE = mat('RinkIce', 0x8FB4CF, .12)
def P(o): return put(o, cur)

# an ice-fishing spot: the snow shovelled off a patch of ice, two holes with slush rims, a canvas windbreak on poles, a bucket to sit
# on ("SeatFish", the fisher faces -Y over the hole), a tip-up with its orange flag over the second hole, the auger lying by, a
# toboggan with the tackle box, a thermos, two fish on the ice
x = 320; cur = item('Road_icefish', x)
P(cone('IceClear', 2.3, 2.2, .02, (x, -.4, .005), LAKEICE, verts=16))
for k in range(14):   # the snow shovelled into a lumpy ring round it
    a = k / 14 * math.tau; r = 2.45 + LRNG.uniform(-.1, .15)
    P(ico('IceBank', LRNG.uniform(.25, .4), (x + math.cos(a) * r, -.4 + math.sin(a) * r, .02), SNOW, scale=(1.6, 1, .45), sub=1, rot=(0, 0, a + math.pi / 2)))
for hx, hy in ((0, -.95), (1.1, -.2)):
    P(cone('Hole', .13, .13, .02, (x + hx, hy, .012), HOLE, verts=12))
    for k in range(7):
        a = k / 7 * math.tau; P(ico('Slush', .07, (x + hx + math.cos(a) * .19, hy + math.sin(a) * .19, .02), ICE, scale=(1.4, 1, .4), sub=1))
P(turned('Bucket', (x, 0, 0), (x, 0, .4), [(0, .14), (1, .17)], ORANGE, seg=12))   # upturned: the seat
P(cone('BucketTop', .14, .14, .02, (x, 0, .405), ORANGE, verts=12))
put(empty('SeatFish', (x, 0, .42)), cur)
for px in (-1.3, 0, 1.3):   # the windbreak behind the seat: three poles, canvas sagging between them
    P(turned('WindPole', (x + px, .75, -.2), (x + px * 1.04, .8, 1.35), [(0, .025), (1, .02)], LOGD, seg=5, smooth=False))
for a, b in ((-1.3, 0), (0, 1.3)):
    for k in range(5):
        t0, t1 = k / 5, (k + 1) / 5
        za, zb = .1 + .04 * math.sin(math.pi * t0), .1 + .04 * math.sin(math.pi * t1)
        P(tri_mesh('Canvas', [(x + a + (b - a) * t0, .77 + .05 * math.sin(math.pi * t0), za), (x + a + (b - a) * t1, .77 + .05 * math.sin(math.pi * t1), zb),
                              (x + a + (b - a) * t1, .8, 1.25), (x + a + (b - a) * t0, .8, 1.25)], CANVAS))
P(box('CanvasHem', (2.6, .03, .06), (x, .8, 1.27), CANVAS2))
P(ico('CanvasDrift', .5, (x, .95, .02), SNOW, scale=(2.8, .7, .5), sub=1))
P(turned('TipUp', (x + 1.1, -.2, .02), (x + 1.1, -.2, .5), [(0, .015), (1, .012)], LOGD, seg=4, smooth=False))
P(box('TipUpCross', (.6, .03, .03), (x + 1.1, -.2, .04), LOGD))
P(box('TipFlag', (.16, .01, .12), (x + 1.19, -.2, .56), ORANGE))
P(turned('Auger', (x - 1.2, -1.2, .05), (x - .1, -1.7, .05), [(0, .03), (.75, .03), (.76, .08), (1, .07)], TINM, seg=6))
P(box('AugerHandle', (.04, .5, .04), (x - 1.2, -1.2, .06), BLACK, rot=(0, 0, .43)))
P(box('Toboggan', (.5, 1.2, .05), (x - 1.15, .1, .03), LOG, bevel=.015, rot=(0, 0, .3)))
P(torus('TobogCurl', .12, .025, (x - 1.0, -.47, .14), LOG, rot=(math.pi / 2, 0, .3), seg=10, ring=4))
P(box('TackleBox', (.32, .2, .16), (x - 1.18, .25, .14), mat('TackleGreen', 0x4C6B4A, .6), bevel=.015, rot=(0, 0, .3)))
P(turned('Thermos', (x - .4, .3, 0), (x - .4, .3, .3), [(0, .045), (.9, .045), (.92, .035), (1, .035)], mat('ThermosGreen', 0x3F6A52, .4), seg=8))
for k, (fx, fy, fa) in enumerate(((.55, -1.35, .4), (.75, -1.15, -.3))):   # the catch: perch, striped
    P(ico('Fish', .06, (x + fx, fy, .03), mat('Perch', 0x9A9A5A, .4), scale=(2.6, 1, .7), sub=1, rot=(0, 0, fa)))
    P(cone('FishTail', .05, .0, .07, (x + fx - math.cos(fa) * .19, fy - math.sin(fa) * .19, .03), mat('Perch', 0x9A9A5A, .4), verts=4, rot=(0, math.pi / 2, fa + math.pi)))

# a rink swept on the ice: a 12 x 8 m oval polished clear, the snow pushed up round it, a broom and a shovel stuck in the bank,
# a log bench with boots under it. road_life.gd skates people round "RinkMid" (radii in the name's sizes: 5.2 x 3.2 inside)
x = 340; cur = item('Road_rink', x)
v_, f_ = [(x, 0, .012)], []
for k in range(40):
    a = k / 40 * math.tau; v_.append((x + math.cos(a) * 6.0, math.sin(a) * 4.0, .012))
for k in range(40): f_.append((0, 1 + k, 1 + (k + 1) % 40))
me = bpy.data.meshes.new('Rink'); me.from_pydata(v_, [], f_); me.update(); ob = bpy.data.objects.new('Rink', me); coll().objects.link(ob); me.materials.append(LAKEICE); P(ob)
for k in range(9):   # skate scratches: pale arcs on the polish
    a0 = LRNG.uniform(0, 6.28); rr = LRNG.uniform(1.5, 4.5)
    for j in range(6):
        a = a0 + j * .12; P(box('Scratch', (.5, .012, .002), (x + math.cos(a) * rr * 1.3, math.sin(a) * rr * .8, .015), ICE, rot=(0, 0, a + math.pi / 2)))
for k in range(34):
    a = k / 34 * math.tau; r = 1.0 + LRNG.uniform(-.03, .05)
    P(ico('RinkBank', LRNG.uniform(.35, .55), (x + math.cos(a) * 6.55 * r, math.sin(a) * 4.5 * r, .0), SNOW, scale=(1.5, 1, .55), sub=1, rot=(0, 0, a + math.pi / 2)))
put(empty('RinkMid', (x, 0, .02)), cur)
P(turned('BroomStick', (x + 6.3, .6, -.2), (x + 6.0, .7, 1.25), [(0, .018), (1, .018)], LOG, seg=5))
P(cone('BroomHead', .12, .04, .32, (x + 6.0, .7, 1.38), mat('Straw', 0xC9A85A, .9), verts=6))
P(turned('ShovelStick', (x + 6.1, -1.2, -.1), (x + 6.3, -1.3, 1.1), [(0, .018), (1, .018)], LOG, seg=5))
P(box('ShovelBlade', (.32, .04, .38), (x + 6.15, -1.22, .12), mat('ShovelRed', 0xB0402E, .5), rot=(.1, 0, 0), bevel=.01))
for sx in (-1, 1):
    P(turned('BenchStump', (x + sx * .6, 5.1, -.05), (x + sx * .6, 5.1, .35), [(0, .14), (1, .13)], LOGD, seg=7, smooth=False))
P(turned('BenchLog', (x - 1.0, 5.1, .42), (x + 1.0, 5.1, .42), [(0, .15), (1, .14)], LOG, seg=7, smooth=False))
P(plump('BenchSnow', (.7, .22, .06), (x + .55, 5.1, .57), SNOW, crown=.02, bevel=.03))
for bx in (-.35, -.15):   # a pair of winter boots under it, one tipped over
    P(box('Boot', (.12, .26, .2), (x + bx, 4.85, .1), mat('BootBrown', 0x5A3A26, .8), rot=(0, 0 if bx < -.2 else 1.4, .2 if bx > -.2 else 0), bevel=.03))

# a row of roadside mailboxes on a plank: four tin boxes of different colours and ages, a red flag up on one, a newspaper tube,
# snow on every lid. The carrier stands on the road side ("MailAt"), each box's door "Box0..3" faces -Y
x = 356; cur = item('Road_mailboxes', x)
for px in (-1.1, 1.1):
    P(turned('MailPost', (x + px, .05, -.4), (x + px, .05, 1.02), [(0, .07), (1, .065)], LOGD, seg=6, smooth=False))
P(box('MailPlank', (2.8, .34, .06), (x, .05, 1.05), LOG, bevel=.01))
P(box('MailBrace', (.05, .05, .5), (x - .8, .05, .82), LOGD, rot=(0, math.radians(40), 0)))
MCOL = [mat('MailGreen', 0x3E6B4F, .5), mat('MailRed', 0xA0372E, .5), TINM, mat('MailBlue', 0x34506E, .5)]
for k, bx in enumerate((-1.05, -.35, .35, 1.05)):
    w, d = (.22, .46) if k != 2 else (.26, .5)
    P(box('MailBox', (w, d, .2), (x + bx, .05, 1.18), MCOL[k], bevel=.01))
    P(turned('MailLid', (x + bx, .05 - d / 2, 1.28), (x + bx, .05 + d / 2, 1.28), [(0, w / 2), (1, w / 2)], MCOL[k], seg=12))
    P(box('MailDoor', (w + .01, .015, .3), (x + bx, .05 - d / 2 - .005, 1.23), MCOL[k]))
    P(box('MailLatch', (.04, .02, .03), (x + bx, .05 - d / 2 - .015, 1.29), BRASS))
    P(plump('MailSnow', (w * .9, d * .95, .06), (x + bx, .05, 1.41), SNOW, crown=.025, bevel=.025))
    put(empty('Box%d' % k, (x + bx, -.25, 1.22)), cur)
    if k == 1:   # the flag up: there's a letter going out
        P(box('FlagArm', (.015, .02, .32), (x + bx + w / 2 + .01, .1, 1.38), mat('FlagRed', 0xC0392B, .5)))
        P(box('FlagTip', (.015, .12, .09), (x + bx + w / 2 + .01, .05, 1.5), mat('FlagRed', 0xC0392B, .5)))
    else:
        P(box('FlagArm', (.015, .3, .02), (x + bx + w / 2 + .01, .1, 1.2), mat('FlagRed', 0xC0392B, .5)))
    for j in range(3):   # house numbers: little brass digits (bars) on the doors
        P(box('Num', (.02, .006, .05), (x + bx - .04 + j * .04, .05 - d / 2 - .015, 1.19), BRASS))
P(turned('PaperTube', (x - 1.3, -.05, .78), (x - 1.3, .3, .78), [(0, .07), (1, .07)], mat('TubeYellow', 0xD9A53A, .6), seg=10))
put(empty('MailAt', (x, -.95, 0)), cur)
P(ico('MailDrift', .45, (x, .3, -.02), SNOWS, scale=(3.2, 1, .5), sub=1))

# a hot cocoa stand for a pull-out: a plank counter with a boarded front, a striped canopy on four posts, a camp stove under a
# big enamel pot (steam: "SteamPot"), mugs on hooks, a marshmallow jar, a tin cash box, a hanging lantern ("Lamp"), a chalk board
# leaning on the front with a mug drawn on it, two upturned crates as stools. The vendor stands behind ("VendorAt") facing -Y
x = 372; cur = item('Road_cocoa', x)
CW, CD, CH_ = 1.8, .7, 1.0
for sx in (-1, 1):
    for sy in (-1, 1):
        P(turned('CocoaPost', (x + sx * CW / 2, sy * CD / 2, -.3), (x + sx * CW / 2, sy * CD / 2, 2.1 + (.25 if sy > 0 else 0)), [(0, .045), (1, .04)], LOGD, seg=6, smooth=False))
t = -CW / 2
while t < CW / 2 - .01:   # the front boards, each its own width
    bw = min(LRNG.uniform(.14, .22), CW / 2 - t)
    P(box('CocoaBoard', (bw - .01, .04, CH_ - .05), (x + t + bw / 2, -CD / 2, (CH_ - .05) / 2), LRNG.choice((LOG, LOG, LOGD, LOGE)), bevel=.006)); t += bw
for sx in (-1, 1): P(box('CocoaSide', (.04, CD, CH_ - .05), (x + sx * CW / 2, 0, (CH_ - .05) / 2), LOG))
P(box('Counter', (CW + .2, CD + .15, .06), (x, -.03, CH_), LOGD, bevel=.012))
P(plump('CounterSnow', (.4, .25, .03), (x + .75, -.2, CH_ + .04), SNOW, crown=.01, bevel=.015))
for k in range(8):   # the canopy: stripes, sloping from back (higher) to front, with a scalloped edge
    sx0 = -CW / 2 - .15 + k * (CW + .3) / 8; sx1 = sx0 + (CW + .3) / 8; m_ = CANVAS if k % 2 == 0 else WOOL2
    P(tri_mesh('Canopy', [(x + sx0, -CD / 2 - .35, 2.1), (x + sx1, -CD / 2 - .35, 2.1), (x + sx1, CD / 2 + .1, 2.38), (x + sx0, CD / 2 + .1, 2.38)], m_))
    P(tri_mesh('CanopyFlap', [(x + sx0, -CD / 2 - .35, 2.1), (x + (sx0 + sx1) / 2, -CD / 2 - .36, 1.95), (x + sx1, -CD / 2 - .35, 2.1)], m_))
P(plump('CanopySnow', (CW + .1, .5, .06), (x, .05, 2.3), SNOW, crown=.03, bevel=.03, rot=(math.radians(-17), 0, 0)))
P(box('Stove', (.36, .3, .12), (x - .35, .05, CH_ + .09), mat('StoveGreen', 0x44604C, .5), bevel=.01))
P(cone('Burner', .1, .1, .02, (x - .35, .05, CH_ + .16), EMBER, verts=10))
P(turned('CocoaPot', (x - .35, .05, CH_ + .17), (x - .35, .05, CH_ + .45), [(0, .15), (.85, .17), (1, .175)], ENAMR, seg=14))
P(cone('Cocoa', .16, .16, .01, (x - .35, .05, CH_ + .43), mat('CocoaBrown', 0x5A3322, .3), verts=14))
P(turned('Ladle', (x - .3, .02, CH_ + .4), (x - .2, -.05, CH_ + .72), [(0, .012), (1, .012)], TINM, seg=5))
put(empty('SteamPot', (x - .35, .05, CH_ + .5)), cur)
for k in range(5):   # mugs, upside down in a row, then two on hooks under the canopy
    P(turned('Mug', (x + .15 + k * .12, -.15, CH_ + .03), (x + .15 + k * .12, -.15, CH_ + .14), [(0, .045), (1, .04)], (ENAM, ENAMR, WOOL2)[k % 3], seg=8))
for k in range(2):
    P(turned('HookMug', (x + .5 + k * .2, -CD / 2 - .1, 1.7), (x + .5 + k * .2, -CD / 2 - .1, 1.82), [(0, .045), (1, .04)], (ENAM, ENAMR)[k], seg=8))
    P(box('Hook', (.01, .01, .2), (x + .5 + k * .2, -CD / 2 - .1, 1.95), IRON))
P(turned('MarshJar', (x + .75, .1, CH_ + .03), (x + .75, .1, CH_ + .25), [(0, .07), (.85, .07), (.9, .05), (1, .055)], ICE, seg=10))
for k in range(6): P(box('Marsh', (.04, .04, .04), (x + .75 + LRNG.uniform(-.03, .03), .1 + LRNG.uniform(-.03, .03), CH_ + .07 + k * .025), WOOL2, rot=(0, 0, LRNG.uniform(0, 1)), bevel=.01))
P(box('CashTin', (.22, .15, .08), (x + .2, .15, CH_ + .07), mat('CashTin', 0x6E8A7A, .4), bevel=.01))
P(box('LampHang', (.01, .01, .25), (x - .7, -CD / 2 - .15, 1.95), IRON))
P(box('LampGlassC', (.13, .13, .18), (x - .7, -CD / 2 - .15, 1.72), FLAME))
P(cone('LampCapC', .11, .02, .08, (x - .7, -CD / 2 - .15, 1.85), IRON, verts=4, rot=(0, 0, math.radians(45))))
put(empty('LampCocoa', (x - .7, -CD / 2 - .15, 1.72)), cur)
P(box('Chalkboard', (.55, .04, .75), (x + .55, -CD / 2 - .25, .38), mat('Chalk', 0x2A2E2C, .9), rot=(math.radians(-14), 0, 0)))
P(box('ChalkFrame', (.6, .05, .8), (x + .55, -CD / 2 - .23, .38), LOG, rot=(math.radians(-14), 0, 0)))
P(box('ChalkMug', (.18, .01, .2), (x + .5, -CD / 2 - .285, .4), WOOL2, rot=(math.radians(-14), 0, 0)))
P(torus('ChalkHandle', .06, .012, (x + .63, -CD / 2 - .285, .4), WOOL2, rot=(math.radians(76), 0, 0), seg=10, ring=3))
for k in range(3): P(box('ChalkSteam', (.015, .01, .1), (x + .46 + k * .04, -CD / 2 - .3, .56), WOOL2, rot=(math.radians(-14), .3 * (k - 1), 0)))
for k, (sx, sy) in enumerate(((-.5, -1.25), (.2, -1.35))):   # crates to sit on
    P(box('Crate', (.4, .4, .38), (x + sx, sy, .19), LOG if k else LOGE, rot=(0, 0, .2 * (k * 2 - 1)), bevel=.01))
    P(plump('CrateSnow', (.3, .3, .04), (x + sx, sy, .41), SNOW, crown=.01, bevel=.015))
put(empty('VendorAt', (x, .75, 0)), cur)
P(ico('CocoaDrift', .5, (x - 1.2, .4, -.05), SNOWS, scale=(1.2, 2, .5), sub=1))

# a woodcutter's yard: a big stump chopping block with the axe's bite marks, a round waiting on it, split pieces flung about,
# chips on the trodden snow, the rounds still to split, and the stack growing against two stakes. The woodcutter stands at
# "ChopAt" facing the block (-Y); the round on the block is "ChopRound" (road_life.gd splits it and sets it back)
x = 388; cur = item('Road_chop', x)
P(cone('Trodden', 2.2, 2.1, .03, (x, -.3, .005), PACK, verts=14))
P(turned('Block', (x, -1.0, -.05), (x, -1.0, .45), [(0, .34), (.15, .3), (1, .29)], LOGD, seg=10, smooth=False))
P(cone('BlockTop', .29, .29, .02, (x, -1.0, .455), LOGE, verts=10))
for k in range(4): P(box('Bite', (.18, .01, .012), (x + LRNG.uniform(-.1, .1), -1.0 + LRNG.uniform(-.1, .1), .468), LOGD, rot=(0, 0, LRNG.uniform(0, 3))))
for k in range(9):   # chips
    a = LRNG.uniform(0, 6.28); r = LRNG.uniform(.4, 1.3)
    P(box('Chip', (.07, .04, .012), (x + math.cos(a) * r, -1.0 + math.sin(a) * r, .02), LOGE, rot=(0, 0, LRNG.uniform(0, 3))))
for k in range(6):   # split pieces flung either side
    a = LRNG.choice((-.3, .3, 2.8, 3.4)) + LRNG.uniform(-.3, .3); r = LRNG.uniform(.6, 1.1)
    P(box('Split', (.1, .12, .38), (x + math.cos(a) * r, -1.0 + math.sin(a) * r, .06), LOGE if k % 2 else LOG, rot=(math.pi / 2, LRNG.uniform(-.2, .2), a), bevel=.01))
for k, (rx, ry) in enumerate(((-1.6, -.4), (-1.9, .1), (-1.4, .3), (-1.75, -1.0))):   # rounds waiting
    P(turned('Round', (x + rx, ry, 0), (x + rx, ry, .4), [(0, .2 + .03 * (k % 2)), (1, .19 + .03 * (k % 2))], LOG, seg=8, smooth=False))
    P(cone('RoundTop', .2, .2, .01, (x + rx, ry, .405), LOGE, verts=8)); P(capsnow(.14, (x + rx, ry, .43)))
for sx in (-1, 1): P(turned('StackStake', (x + 1.2 + sx * .8, 1.0, -.3), (x + 1.2 + sx * .8, 1.0, 1.1), [(0, .04), (1, .035)], LOGD, seg=5, smooth=False))
for row in range(5):
    for k in range(7):
        px = x + .55 + k * .2 + (.1 if row % 2 else 0)
        if px > x + 1.95: continue
        P(turned('StackPiece', (px, .82, .08 + row * .16), (px + LRNG.uniform(-.02, .02), 1.2, .08 + row * .16 + LRNG.uniform(-.01, .01)), [(0, .075), (1, .07)], LRNG.choice((LOG, LOGD, LOGE)), seg=5, smooth=False))
        P(cone('StackEnd', .065, .065, .01, (px, .815, .08 + row * .16), LOGE, verts=5, rot=(math.pi / 2, 0, 0)))
P(plump('StackSnow', (1.5, .45, .07), (x + 1.2, 1.0, .9), SNOW, crown=.03, bevel=.03))
put(empty('ChopAt', (x, -.25, 0)), cur)
put(empty('ChopRound', (x, -1.0, .47)), cur)

# a split round on its own, the piece road_life.gd stands on the block and knocks into two halves
x = 400; cur = item('Road_round', x)
for sx in (-1, 1):
    P(box('RoundHalf', (.17, .34, .36), (x + sx * .09, 0, .18), LOG, bevel=.02))
    P(box('RoundFace', (.01, .3, .33), (x + sx * .005, 0, .18), LOGE))

# a bird feeder on a post: a tray with a lip and seed, a little peaked roof with snow on it, a suet cage hung under one end
x = 406; cur = item('Road_feeder', x)
P(turned('FeederPost', (x, 0, -.4), (x, 0, 1.4), [(0, .05), (1, .045)], LOGD, seg=6, smooth=False))
P(box('FeederTray', (.42, .32, .03), (x, 0, 1.42), LOG, bevel=.006))
for sx in (-1, 1): P(box('TrayLip', (.42, .015, .04), (x, sx * .16, 1.45), LOGD)); P(box('TrayLip', (.015, .32, .04), (x + sx * .21, 0, 1.45), LOGD))
P(box('Seed', (.36, .26, .02), (x, 0, 1.445), mat('Seed', 0x8A6A3A, .95)))
for k in range(12): P(ico('Sunflower', .012, (x + LRNG.uniform(-.17, .17), LRNG.uniform(-.12, .12), 1.46), mat('SeedDark', 0x2B2622, .8), scale=(1.6, 1, .6), sub=1, rot=(0, 0, LRNG.uniform(0, 3))))
for sx in (-1, 1): P(turned('RoofPost', (x + sx * .17, sx * .12, 1.43), (x + sx * .17, sx * .12, 1.68), [(0, .012), (1, .012)], LOGD, seg=4))
for sy in (-1, 1): P(box('FeederRoof', (.52, .26, .02), (x, sy * .1, 1.75), LOGD, rot=(sy * math.radians(32), 0, 0)))
P(plump('FeederRoofSnow', (.5, .34, .07), (x, 0, 1.86), SNOW, crown=.03, bevel=.03))
P(box('SuetHang', (.005, .005, .12), (x + .19, 0, 1.36), IRON))
P(box('Suet', (.1, .05, .1), (x + .19, 0, 1.26), mat('Suet', 0xD8C79A, .9)))
for sz in (1.21, 1.31): P(box('SuetCage', (.11, .06, .008), (x + .19, 0, sz), IRON))
P(ico('PostDrift', .25, (x, 0, 0), SNOWS, scale=(1.3, 1.1, .4), sub=1))
for k in range(3): put(empty('Perch%d' % k, (x - .14 + k * .14, (-.13, .13, -.13)[k], 1.47)), cur)

# a winter bird (a bullfinch): grey back, black cap and tail, a rose breast, a stubby dark beak. Faces -Y; road_life.gd pecks and
# hops it on the feeders, and it flits off when a car comes by
x = 418; cur = item('Road_bird', x)
P(ico('BirdBody', .045, (x, 0, .045), mat('BirdGrey', 0x8E8C94, .8), scale=(1, 1.35, .95), sub=2))
P(ico('BirdBreast', .04, (x, -.025, .04), mat('BirdRose', 0xD4675A, .7), scale=(1.05, 1.1, .9), sub=2))
P(ico('BirdHead', .03, (x, -.05, .085), mat('BirdBlack', 0x222226, .7), scale=(1, 1, 1), sub=2))
P(cone('Beak', .012, .0, .025, (x, -.08, .082), mat('BirdBlack', 0x222226, .7), verts=5, rot=(math.radians(90), 0, 0)))
P(box('BirdTail', (.03, .06, .01), (x, .07, .055), mat('BirdBlack', 0x222226, .7), rot=(math.radians(-25), 0, 0)))
for sx in (-1, 1): P(box('BirdWing', (.01, .06, .035), (x + sx * .04, .01, .055), mat('BirdBlack', 0x222226, .7), rot=(math.radians(-15), 0, 0)))
for sx in (-1, 1): P(box('BirdLeg', (.004, .004, .02), (x + sx * .012, 0, .008), IRON))

# bunting strung across the road on two tall poles 16 m apart: a sagging line of cloth pennants in the inn's colours, a lantern on
# each pole. The poles stand deep (2 m) so uneven verges still hold them
x = 440; cur = item('Road_bunting', x)
BSPAN, BTOP = 8.0, 5.2
for sx in (-1, 1):
    P(turned('BuntPole', (x + sx * BSPAN, .0, -2.0), (x + sx * BSPAN * .995, .0, BTOP + .3), [(0, .085), (1, .065)], LOGD, seg=7, smooth=False))
    P(capsnow(.08, (x + sx * BSPAN * .995, 0, BTOP + .32)))
    P(box('BuntLampArm', (.5, .05, .05), (x + sx * (BSPAN - .25), 0, 3.0), LOGD))
    P(box('BuntLamp', (.15, .15, .2), (x + sx * (BSPAN - .45), 0, 2.78), FLAME))
    P(cone('BuntLampCap', .13, .02, .08, (x + sx * (BSPAN - .45), 0, 2.92), IRON, verts=4, rot=(0, 0, math.radians(45))))
    P(ico('BuntDrift', .45, (x + sx * BSPAN, 0, 0), SNOWS, scale=(1.4, 1.2, .5), sub=1))
def bsag(t): return BTOP - 1.1 * math.sin(math.pi * t)
pts = [(x - BSPAN + 2 * BSPAN * k / 24, 0, bsag(k / 24)) for k in range(25)]
P(tube('BuntLine', pts, .012, IRON, seg=4))
BCOL = [WOOL1, WOOL2, WOOL3, mat('WoolMustard', 0xD9A53A, .9), ENAM]
for k in range(30):
    t = (k + .5) / 30; px = x - BSPAN + 2 * BSPAN * t; pz = bsag(t); dt = 2 * BSPAN / 30 * .42
    ang = math.atan2(bsag(t + .01) - bsag(t - .01), 2 * BSPAN * .02)
    P(tri_mesh('Pennant', [(px - dt * math.cos(ang), 0, pz - dt * math.sin(ang)), (px + dt * math.cos(ang), 0, pz + dt * math.sin(ang)), (px + LRNG.uniform(-.03, .03), LRNG.uniform(-.04, .04), pz - .36)], BCOL[k % 5]))
    P(tri_mesh('PennantB', [(px + dt * math.cos(ang), .003, pz + dt * math.sin(ang)), (px - dt * math.cos(ang), .003, pz - dt * math.sin(ang)), (px, .003, pz - .36)], BCOL[k % 5]))

# the snowplow's blade and beacon (road_traffic.gd fits them to an oncoming wagon): a curved steel moldboard angled across the
# front, yellow with a black cutting edge, push frame, marker rods; an amber beacon on a roof bar ("Beacon" glows, the game spins a light)
x = 460; cur = item('Road_plowblade', x)
PLOWY = mat('PlowYellow', 0xE0A82A, .5)
for k in range(5):   # the moldboard curls forward toward its top
    z0, z1 = .1 + k * .14, .1 + (k + 1) * .14; y0, y1 = -.1 * (k / 5) ** 2 * 3, -.1 * ((k + 1) / 5) ** 2 * 3
    P(tri_mesh('Moldboard', [(x - 1.15, y0, z0), (x + 1.15, y0 + .35, z0), (x + 1.15, y1 + .35, z1), (x - 1.15, y1, z1)], PLOWY))
    P(tri_mesh('MoldBack', [(x - 1.15, y1 + .01, z1), (x + 1.15, y1 + .36, z1), (x + 1.15, y0 + .36, z0), (x - 1.15, y0 + .01, z0)], mat('PlowBack', 0x6E5A22, .6)))
P(box('CutEdge', (2.32, .04, .08), (x, .17, .07), BLACK, rot=(0, 0, math.atan2(.35, 2.3))))
for sx in (-.5, .5): P(box('PushArm', (.08, .7, .08), (x + sx * .8, .6, .4), IRON))
P(box('PlowFrame', (1.3, .1, .1), (x, .9, .45), IRON))
for sx in (-1, 1): P(turned('MarkerRod', (x + sx * 1.12, .02 + (.35 if sx > 0 else 0), .7), (x + sx * 1.12, .02 + (.35 if sx > 0 else 0), 1.55), [(0, .01), (1, .01)], ORANGE, seg=4))
P(ico('BladeSnow', .35, (x - .3, -.35, .25), SNOW, scale=(2.4, .9, .6), sub=1))
x = 470; cur = item('Road_beacon', x)
P(box('BeaconBar', (1.2, .08, .05), (x, 0, .03), IRON))
for sx in (-1, 1):
    P(turned('Beacon', (x + sx * .45, 0, .05), (x + sx * .45, 0, .2), [(0, .07), (.7, .065), (1, .03)], glow('BeaconAmber', 0xFFA020, 4.0), seg=10))

# a warning triangle on its little folding stand, set out behind the stranded wagon (road_life.gd): red reflective border, a white
# middle, a red lamp-glow strip so it shows in the headlights
x = 476; cur = item('Road_triangle', x)
TRI_R = glow('TriRed', 0xD23A2A, 1.2)
for k in range(3):
    a0, a1 = math.radians(90 + k * 120), math.radians(90 + (k + 1) * 120)
    p0 = (x + .25 * math.cos(a0), 0, .3 + .25 * math.sin(a0)); p1 = (x + .25 * math.cos(a1), 0, .3 + .25 * math.sin(a1))
    P(turned('TriSide', p0, p1, [(0, .025), (1, .025)], TRI_R, seg=4))
P(tri_mesh('TriMid', [(x + .17 * math.cos(math.radians(90 + k * 120)), -.005, .3 + .17 * math.sin(math.radians(90 + k * 120))) for k in range(3)], WOOL2))
P(box('TriFoot', (.4, .05, .02), (x, 0, .02), IRON))
for sx in (-1, 1): P(box('TriLeg', (.015, .25, .015), (x + sx * .15, .1, .03), IRON, rot=(0, 0, sx * .5)))

# things the people hold (each held at its origin, the long way up +Z): an axe, a jigging rod, a bundle of letters, a mug, a scraper
x = 480; cur = item('Road_axe', x)
P(turned('AxeHandle', (x, 0, -.12), (x, 0, .62), [(0, .02), (.5, .017), (1, .02)], mat('Hickory', 0xB48A56, .6), seg=6))
P(box('AxeHead', (.04, .2, .1), (x, -.06, .6), IRON, bevel=.01))
P(box('AxeEdge', (.042, .02, .12), (x, -.16, .6), TINM))
x = 484; cur = item('Road_rod', x)
P(turned('RodGrip', (x, 0, -.08), (x, 0, .1), [(0, .02), (1, .018)], mat('Cork', 0xB89468, .8), seg=6))
P(turned('Rod', (x, 0, .1), (x, 0, .6), [(0, .008), (1, .003)], BLACK, seg=4))
P(torus('Reel', .03, .01, (x + .02, 0, .02), TINM, rot=(0, math.pi / 2, 0), seg=8, ring=3))
P(box('RodLine', (.002, .002, .55), (x, 0, .32), WOOL2))
x = 488; cur = item('Road_letters', x)
P(box('Letters', (.16, .04, .11), (x, 0, .0), WOOL2, bevel=.005))
P(box('LetterTop', (.15, .01, .1), (x + .01, -.025, .01), mat('Envelope', 0xD9C9A3, .9), rot=(0, .15, 0)))
P(box('String', (.004, .045, .112), (x, 0, 0), WOOL1))
x = 492; cur = item('Road_mug', x)
P(turned('MugH', (x, 0, -.05), (x, 0, .06), [(0, .042), (1, .045)], ENAM, seg=8))
P(torus('MugHandle', .025, .007, (x + .05, 0, 0), ENAM, rot=(math.pi / 2, 0, 0), seg=8, ring=3))
P(cone('MugCocoa', .04, .04, .005, (x, 0, .055), mat('CocoaBrown', 0x5A3322, .3), verts=8))
x = 496; cur = item('Road_mailbag', x)
P(plump('Bag', (.36, .13, .3), (x, 0, 0), mat('BagCanvas', 0x6E5A3C, .9), crown=.03, bevel=.04))
P(box('BagFlap', (.37, .14, .14), (x, -.01, .1), mat('BagLeather', 0x4A3020, .7), bevel=.02))
P(box('BagStrap', (.05, .02, .55), (x, .07, .38), mat('BagLeather', 0x4A3020, .7), rot=(0, .5, 0)))

if PREVIEW:
    for o in TC: o.hide_render = True   # the tower's collider is hidden in the game too
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        pts_ = [c.matrix_world @ Vector(v) for c in rt.children_recursive if c.type == 'MESH' for v in c.bound_box]   # frame each prop by its size
        span = max(max(p_[i] for p_ in pts_) - min(p_[i] for p_ in pts_) for i in range(3)); top_ = max(p_.z for p_ in pts_)
        k, tz = {'Road_snowman': (.9, .8), 'Road_shrine': (.9, 1.1), 'Road_bench': (.8, .4)}.get(rt.name, (span * .62, top_ * .42))
        for tag, off in (('', Vector((1.4 * k, -2.6 * k, tz + .6 * k))), ('_back', Vector((-1.8 * k, 2.4 * k, tz + .9 * k)))):
            cam.location = rt.location + off; cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PREVIEW, rt.name + tag + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots:   # one mesh per prop (several materials): one collider in the game, not one per stone and button
    parts = [c for c in rt.children_recursive if c.type == 'MESH']
    for c in parts:
        mw = c.matrix_world.copy(); c.parent = None; c.matrix_world = mw
    if rt.name == 'Road_tower':   # the tower walks on its own simple collider (TowerCol), never on every tread and brace
        cols = [c for c in parts if c.name.startswith('TCol')]; bino = [c for c in parts if c.name.startswith('TBino')]
        looks = [c for c in parts if not c.name.startswith(('TCol', 'TBino'))]
        parent_keep(join(cols, 'TowerCol'), rt); parent_keep(join(looks, 'NoColTower'), rt)
        parent_keep(join(bino, 'NoColBino'), rt)   # its own mesh: lookout_tower.gd hides it while you look through it
        continue
    j = join(parts, rt.name + '_mesh'); parent_keep(j, rt)
for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'roadside.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('ROADSIDE_OK', len(roots))
