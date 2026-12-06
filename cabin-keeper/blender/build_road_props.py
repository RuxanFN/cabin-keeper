"""
Clutter and birches for the Godot 2.0 drive (godot/scripts/road_scatter.gd places them with a seed and rules).

  blender.exe -b --factory-startup --python build_road_props.py -- <out_dir> [--preview <preview_dir>] [--only Prop_sledhay]

Writes <out_dir>/road_props.glb. Every prop is an empty at the origin with its parts under it, standing on z 0 (the game sinks it a little
into the snow) and facing -Y (Godot +Z):
  Prop_branch1/2   a fallen pine bough with needles and a snow ridge / a bare limb with snow on top
  Prop_woodpile    a stack of split logs between two stakes, a snow cap on top
  Prop_mailbox     a post with a loaf-shaped box, a red flag and a snow cap
  Prop_sledhay     a wooden sled with a hay bale and a rope
  Prop_sledwood    the same sled loaded with split firewood under a canvas
  Prop_fencepost1/2  a post stub in a drift with a scrap of wire (the rest is buried)
  Tree_birch1/2    bare birches for the creek banks: white bark with dark dashes, thin boughs, snow on the forks. ONE mesh each
Reuses the helpers in build_models.py (above the Biscuit marker).
"""
import bpy, math, os, sys, random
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
ONLY = ARGS[ARGS.index('--only') + 1].split(',') if '--only' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name):
    r = empty(name, (0, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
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
def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name
    for p in j.data.polygons: p.use_smooth = False
    return j
def cyl(name, a, b, r, m, seg=8):   # a straight round log from a to b
    return tube(name, [a, b], r, m, seg)

SNOW, SNOWS = mat('Snow', 0xEEF2F8, .9), mat('SnowShade', 0xDCE3EE, .92)
WOOD, WOODD, WOODE = mat('RpLog', 0x80603F, .85), mat('RpLogDark', 0x5E4430, .88), mat('RpLogEnd', 0xC9A777, .8)
NEEDLE, TWIG = mat('RpNeedle', 0x2F5A3F, .9), mat('RpTwig', 0x5B4230, .9)
HAY, HAYD, ROPE = mat('RpHay', 0xD8B65A, 1.0), mat('RpHayDark', 0xB18F3F, 1.0), mat('RpRope', 0xB89A6B, .95)
IRON, RED, TARP = mat('RpIron', 0x34363A, .6), mat('RpMailRed', 0xC0392B, .6), mat('RpTarp', 0x3E5F73, .95)
BOX = mat('RpMailbox', 0x3F5E52, .6)
BIRCH, MARK, BTWIG = mat('BirchBark', 0xE9E5DB, .85), mat('BirchMark', 0x2A2623, .9), mat('BirchTwig', 0x6A4E3C, .9)
rnd = random.Random(11)

def snow_cap(name, loc, size, m=SNOW, rot=(0, 0, 0), res=.05):   # a lumpy soft slab: a squashed blob, flat underneath
    return blob(name, [{'co': (loc[0] + dx * size[0], loc[1] + dy * size[1], loc[2]), 'r': max(size) * s_, 'size': (size[0] / max(size) * 1.0, size[1] / max(size) * 1.0, size[2] / max(size))}
                       for dx, dy, s_ in ((0, 0, .55), (-.3, .05, .4), (.3, -.05, .4))], m, res=res, ratio=.4)

# ---- fallen branches
b1 = item('Prop_branch1')
main = [(-.85, .05, .06), (-.3, 0, .08), (.35, -.04, .07), (.9, .02, .1)]
put(tube('BoughMain', main, [.045, .04, .03, .018], WOOD, 6), b1)
for t, y, ln, lift in ((-.55, -1, .45, .16), (-.1, 1, .5, .2), (.3, -1, .4, .18), (.6, 1, .32, .15)):
    x = t; p0 = Vector((x, 0, .07)); p1 = Vector((x + ln * .5, y * ln, .08 + lift)); p2 = Vector((x + ln, y * ln * 1.5, .06 + lift * .6))
    put(tube('BoughTwig', [p0, p1, p2], [.016, .012, .006], WOOD, 5), b1)
    for q in (.5, .8, 1.0):   # needle tufts along the twig
        c = p0.lerp(p2, q); put(cone('Needles', .1, .015, .2, (c.x, c.y, c.z + .02), NEEDLE, verts=6, rot=(0, math.pi / 2 + rnd.uniform(-.3, .3), rnd.uniform(0, 1.5))), b1)
for k, x in enumerate((-.7, -.2, .3)):
    put(cone('Needles', .12, .015, .26, (x, 0, .1), NEEDLE, verts=6, rot=(0, math.pi / 2, .2 * k)), b1)
put(snow_cap('BoughSnow', (-.2, 0, .13), (.7, .12, .05), SNOW), b1)

b2 = item('Prop_branch2')
put(tube('LimbMain', [(-1.1, 0, .09), (-.4, .05, .1), (.3, -.04, .12), (1.0, .02, .09)], [.09, .075, .06, .035], WOODD, 7), b2)
put(tube('LimbFork', [(-.1, .04, .1), (.15, .4, .16), (.35, .75, .2)], [.04, .03, .015], WOODD, 6), b2)
put(tube('LimbFork', [(.5, -.03, .1), (.8, -.35, .16), (.95, -.62, .2)], [.035, .025, .012], WOODD, 6), b2)
put(tube('LimbTwig', [(-.6, .05, .1), (-.5, -.3, .14)], [.025, .01], WOODD, 5), b2)
put(cone('LimbEnd', .09, .09, .01, (-1.1, 0, .09), WOODE, verts=8, rot=(0, math.pi / 2, 0)), b2)
put(snow_cap('LimbSnow', (0, 0, .17), (.9, .13, .06), SNOW), b2)

# ---- woodpile: 4 rows of split logs, ends toward -Y (the road), two stakes, a snow cap
wp = item('Prop_woodpile')
for row in range(4):
    n = 6 - (row % 2)
    for k in range(n):
        x = (k - (n - 1) / 2) * .15; z = .08 + row * .135; r = .062 + rnd.uniform(-.008, .01)
        put(cyl('Log', (x, .5, z), (x, -.5, z), r, WOOD if (k + row) % 3 else WOODD, 7), wp)
        put(cone('LogEnd', r * .86, r * .86, .012, (x, -.505, z), WOODE, verts=7, rot=(math.pi / 2, 0, 0)), wp)
for sx in (-1, 1):
    put(box('Stake', (.06, .06, .7), (sx * .5, 0, .35), WOODD, bevel=.008), wp)
    put(box('StakeBack', (.06, .06, .7), (sx * .5, .52, .35), WOODD, bevel=.008), wp)
put(box('Beam', (1.05, .06, .05), (0, .52, .66), WOODD, bevel=.008), wp)
put(snow_cap('WoodSnow', (0, 0, .64), (.95, .5, .09), SNOW, res=.07), wp)
put(snow_cap('WoodDrift', (0, -.35, .04), (1.2, .45, .09), SNOWS, res=.07), wp)

# ---- mailbox: a post, a green loaf box, a red flag, snow on the lid
mb = item('Prop_mailbox')
put(box('MailPost', (.09, .09, 1.05), (0, 0, .525), WOODD, bevel=.01), mb)
put(box('MailArm', (.08, .42, .06), (0, -.15, 1.02), WOODD, bevel=.008), mb)
put(box('MailBoxBody', (.24, .46, .17), (0, -.2, 1.13), BOX, bevel=.03), mb)
put(cone('MailBoxLid', .125, .125, .46, (0, -.2, 1.215), BOX, verts=14, rot=(math.pi / 2, 0, 0)), mb)
put(box('MailDoor', (.22, .012, .2), (0, -.436, 1.16), IRON, bevel=.004), mb)
put(box('MailFlagArm', (.016, .016, .26), (.14, -.12, 1.24), RED, bevel=.003), mb)
put(box('MailFlag', (.012, .1, .06), (.14, -.18, 1.35), RED, bevel=.003), mb)
put(snow_cap('MailSnow', (0, -.2, 1.31), (.2, .44, .05), SNOW, res=.03), mb)
put(snow_cap('MailDrift', (0, 0, .05), (.45, .45, .1), SNOWS, res=.06), mb)

# ---- sleds: two runners with a curled nose, slatted deck, hay bale or firewood
def sled(name, load):
    s = item(name)
    for sx in (-1, 1):
        put(tube('Runner', [(sx * .3, .75, .26), (sx * .3, .64, .13), (sx * .3, .45, .06), (sx * .3, -.7, .06), (sx * .3, -.82, .09)], .028, WOODD, 6), s)
        for y in (.4, -.5): put(box('Post', (.05, .05, .2), (sx * .3, y, .15), WOODD, bevel=.006), s)
    for k in range(7):
        put(box('Slat', (.74, .1, .035), (0, .45 - k * .17, .26), WOOD if k % 2 else WOODD, bevel=.006), s)
    put(box('SledBar', (.78, .05, .04), (0, .6, .3), WOODD, bevel=.006), s)
    put(tube('SledRope', [(-.28, .8, .26), (-.5, 1.4, .1), (-.2, 2.0, .04)], .012, ROPE, 5), s)
    load(s)
    return s
def hay(s):
    put(blob('HayBale', [{'co': (0, -.05, .5), 'r': .3, 'size': (1.0, 1.2, .8)}, {'co': (.05, .1, .62), 'r': .22}, {'co': (-.08, -.2, .55), 'r': .22}], HAY, res=.05, ratio=.45), s)
    for z in (.4, .62): put(torus('HayRope', .27, .012, (0, -.02, z + .02), ROPE, seg=12, ring=4, rot=(0, 0, 0)), s)
    for k in range(6):
        a = k * 1.1; put(tube('HayStraw', [(math.cos(a) * .2, math.sin(a) * .3, .58 + (k % 3) * .06), (math.cos(a) * .4, math.sin(a) * .5, .7 + (k % 2) * .1)], .007, HAYD, 4), s)
    put(snow_cap('HaySnow', (0, -.05, .72), (.4, .5, .05), SNOW, res=.05), s)
def firewood(s):
    for row in range(3):
        n = 4 - (row % 2)
        for k in range(n):
            x = (k - (n - 1) / 2) * .15; z = .35 + row * .13
            put(cyl('SledLog', (x, .3, z), (x, -.3, z), .06, WOOD if (k + row) % 2 else WOODD, 7), s)
            put(cone('SledLogEnd', .052, .052, .012, (x, -.305, z), WOODE, verts=7, rot=(math.pi / 2, 0, 0)), s)
    put(box('SledStake', (.04, .04, .4), (-.32, 0, .45), WOODD), s); put(box('SledStake', (.04, .04, .4), (.32, 0, .45), WOODD), s)
    put(snow_cap('WoodLoadSnow', (0, 0, .73), (.4, .34, .06), SNOW, res=.05), s)
sled('Prop_sledhay', hay); sled('Prop_sledwood', firewood)

# ---- fence posts that mostly drowned in the drift
for n, lean, h in (('Prop_fencepost1', .08, .62), ('Prop_fencepost2', -.12, .45)):
    f = item(n)
    put(tube('FencePost', [(0, 0, 0), (lean * .3, 0, h * .5), (lean, 0, h)], [.06, .055, .05], WOODD, 6), f)
    put(cone('PostTop', .052, .032, .06, (lean, 0, h + .02), WOODE, verts=6), f)
    put(tube('FenceWire', [(lean * .6, 0, h * .7), (lean * .6 + .3, .08, h * .55), (lean * .6 + .55, .22, h * .3)], .006, IRON, 4), f)
    put(snow_cap('PostDrift', (0, 0, .06), (.55, .45, .16), SNOW, res=.06), f)
    put(snow_cap('PostCap', (lean, 0, h + .05), (.1, .1, .04), SNOW, res=.03), f)

# ---- birches: ONE mesh each. A white trunk with dark dashes, thin boughs that fork, snow on the forks
def birch(name, h, lean, forked, seed):
    r = random.Random(seed); parts = []
    def lim(pts, rad, m): parts.append(tube('p', pts, rad, m, 5))
    top = (lean[0] * h, lean[1] * h, h)
    path = [(top[0] * (t ** 1.5), top[1] * (t ** 1.5), h * t) for t in (0, .25, .5, .75, 1.0)]
    lim(path, [.1, .08, .065, .045, .02], BIRCH)
    for k in range(7):   # dark dashes ringing the trunk
        t = .12 + k * .1; p = Vector((top[0] * t ** 1.5, top[1] * t ** 1.5, h * t)); rad = .095 - .06 * t
        parts.append(box('m', (rad * 2.1, rad * 2.1, .035 + .02 * (k % 2)), tuple(p), MARK, rot=(0, 0, r.uniform(0, 3))))
    if forked:   # a second stem splitting off low
        lim([(0, 0, .2), (.25, -.1, .8), (.5, -.2, 1.9), (.7, -.2, h * .78)], [.07, .055, .04, .015], BIRCH)
    for k in range(9):   # boughs spiralling up the upper trunk, each forking once
        t = .38 + k * .07; base = Vector((top[0] * t ** 1.5, top[1] * t ** 1.5, h * t)); a = k * 2.4 + r.uniform(-.4, .4); ln = (1.1 - t * .6) * r.uniform(.8, 1.2)
        d = Vector((math.cos(a), math.sin(a), 0)); mid = base + d * ln * .5 + Vector((0, 0, ln * .45)); end = base + d * ln + Vector((0, 0, ln * .75))
        lim([base, mid, end], [.022, .016, .006], BTWIG)
        lim([mid, mid + d * ln * .3 + Vector((0, 0, ln * .36))], [.012, .005], BTWIG)
        if k % 3 == 0:
            c = mid; parts.append(blob('s', [{'co': tuple(c + Vector((0, 0, .05))), 'r': .14, 'size': (1.2, 1.0, .35)}], SNOW, res=.06, ratio=.4))
    return join(parts, name)
for n, h, lean, forked, seed in (('Tree_birch1', 4.4, (.03, .02), False, 3), ('Tree_birch2', 3.5, (-.08, .03), True, 9)):
    root = item(n); put(birch(n + 'Mesh', h, lean, forked, seed), root)

# one mesh per prop (several materials): the game plants each kind as a MultiMesh, so a woodpile costs 5 draw calls, not 40
for rt in roots:
    if rt.name.startswith('Prop_'):
        j = join([o for o in rt.children if o.type == 'MESH'], rt.name + 'Mesh'); j.parent = rt

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 460; sc.render.resolution_y = 400
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.45, 0.5, 0.6)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 50
    bpy.context.view_layer.update()
    for rt in roots:
        objs = [o for o in rt.children_recursive if o.type == 'MESH']
        if not objs or (ONLY and rt.name not in ONLY): continue
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; size = max((hi - lo).length, .05)
        cam.location = c + Vector((.7, -1.0, .45)).normalized() * size * 1.9
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
        print(rt.name, 'tris', sum(len(o.data.polygons) for o in objs), 'height', round(hi.z - lo.z, 2))
    for o in bpy.data.objects: o.hide_render = False

os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type in ('MESH', 'EMPTY'): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_props.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('PROPS_OK')
