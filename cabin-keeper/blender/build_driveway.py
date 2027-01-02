"""
The driveway's dressing for the Godot 2.0 mountain inn (godot/scripts/driveway.gd): what lines the plowed lane from the
road up to the yard gate.

  blender.exe -b --factory-startup --python build_driveway.py -- [<out_dir>] [--preview <preview_dir>]
  (or exec() it in a running Blender, e.g. over MCP for Blender: it clears the scene instead of resetting the app)

Writes <out_dir>/driveway.glb (default godot/assets/models). One root empty per prop at the origin, standing on z 0, its
front toward -Y (Godot +Z, the road end of the lane). Props the game plants many of are ONE mesh (MultiMesh-friendly).
  Drive_lantern    a squared post with an iron crook and a hanging tin lantern (glass "LampGlass", a candle); empty "LightAt"
  Drive_marker     a plow marker stake, its top banded orange and reflective white
  Drive_sign       two log posts and a crossbar, a carved MOUNTAIN INN board on chains, and under it a plank on two hooks:
                   children "SignOpen" and "SignClosed" (the game shows the one that matches the door sign). A gooseneck
                   lamp on the crossbar leans out over the board's front (glass "LampGlass"; empty "SignLightAt" at the bulb)
  Drive_leanto     a lean-to woodshed: plank back wall, sloped roof with a snow load, a split-log stack and a chopping stump
  Drive_rowan      not used since 2027-01-01 (build_clay_outside.py -- rowan); a rowan: grey trunk, bare forking boughs, clusters of red berries, snow on the forks; ONE mesh
  Drive_stone1..3  flagstones for the path from the bay to the gate: irregular, pale granite in two tones, bevelled, a
                   little snow lodged on one edge; ONE mesh each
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
ARGS = [a for a in ARGS if not a.startswith('--') or a == '--preview']
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
if bpy.app.background:
    bpy.ops.wm.read_factory_settings(use_empty=True)
else:   # a live Blender (MCP): keep the app and its add-ons, empty the scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for coll_ in (bpy.data.meshes, bpy.data.materials, bpy.data.curves, bpy.data.metaballs, bpy.data.cameras):
        for d in list(coll_): coll_.remove(d)
rnd = random.Random(23)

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
    return j
def snow_cap(name, loc, size, res=.03):   # a lumpy soft slab: a squashed blob, flat underneath
    return blob(name, [{'co': (loc[0] + dx * size[0], loc[1] + dy * size[1], loc[2]), 'r': max(size) * s_,
                        'size': (size[0] / max(size), size[1] / max(size), size[2] / max(size))}
                       for dx, dy, s_ in ((0, 0, .55), (-.3, .05, .4), (.3, -.05, .4))], SNOW, res=res, ratio=.45)
def text(body, size, loc, m, depth=.006, rot_z=0.0):
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    font = os.path.join(HERE, 'fonts', 'Ultra-Regular.ttf')
    if os.path.exists(font): t.data.font = bpy.data.fonts.load(font, check_existing=True)
    t.data.body = body; t.data.size = size; t.data.extrude = depth; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    bpy.ops.object.convert(target='MESH')
    t.rotation_euler = (math.pi / 2, 0, rot_z); t.location = loc
    t.data.materials.clear(); t.data.materials.append(m); select_only(t)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return t

SNOW = mat('Snow', 0xEEF2F8, .9)
POST, POSTD, ENDG = mat('DrvPost', 0x6E4A30, .85), mat('DrvPostDark', 0x4A3020, .88), mat('DrvLogEnd', 0xC9A777, .8)
BARK, BARKD = mat('DrvBark', 0x5C4634, .95), mat('DrvBarkDark', 0x3E2F24, .95)
IRON = mat('DrvIron', 0x2B2A2A, .5)
TIN = mat('DrvTin', 0x3A3C3E, .45)
GLASS = mat('LampGlass', 0xFFD9A0, .2)       # driveway.gd lights it at dusk, the same name the town's lamps use
WAX, FLAME = mat('DrvWax', 0xF2E6CC, .6), mat('LuminFlame', 0xFFB347, .3)
ORANGE, REFL = mat('DrvMarkerOrange', 0xE8611A, .45), mat('DrvMarkerWhite', 0xF2F2EE, .3)
STAKE = mat('DrvMarkerStake', 0x2C2C2E, .6)
BOARD, LETTER = mat('DrvBoard', 0x7E5232, .75), mat('DrvLetters', 0xF1DDAE, .6)
OPENG, CLOSEDR = mat('DrvOpen', 0x5E8C4A, .6), mat('DrvClosed', 0xA8392E, .6)
PLANK, PLANKD = mat('DrvPlank', 0x8A6040, .85), mat('DrvPlankDark', 0x5E4029, .9)
SPLIT = mat('DrvSplit', 0xD2B184, .8)
ROWAN, BERRY, BERRYD = mat('RowanBark', 0x6F6A62, .9), mat('RowanBerry', 0xC8281E, .35), mat('RowanBerryDark', 0x8E1A14, .4)
STONE, STONEL, STONED = mat('DrvStone', 0x8A8F98, .92), mat('DrvStoneLight', 0x9EA2A9, .92), mat('DrvStoneDark', 0x6C717A, .95)
ENAMEL = mat('DrvEnamel', 0x2F4A3A, .5)

# ---------------------------------------------------------------- the lantern post
lp = item('Drive_lantern')
put(box('LPost', (.13, .13, 2.05), (0, 0, 1.025), POST, bevel=.014), lp)
put(box('LPostCap', (.17, .17, .045), (0, 0, 2.07), POSTD, bevel=.01), lp)
put(snow_cap('LPostSnow', (0, 0, 2.11), (.1, .1, .04)), lp)
for k in range(3):   # a couple of saw kerfs and a darker grain band so the post isn't a plain bar
    put(box('LPostBand', (.134, .134, .012), (0, 0, .35 + k * .62), POSTD), lp)
# the crook: out over the lane side (-X in the prop's frame; the game turns it), curling down to a hook
crook = [(0, 0, 1.92), (-.18, 0, 2.0), (-.38, 0, 2.02), (-.52, 0, 1.97), (-.56, 0, 1.9)]
put(tube('LCrook', crook, .014, IRON, 6), lp)
put(tube('LBrace', [(0, 0, 1.68), (-.14, 0, 1.8), (-.3, 0, 1.99)], .009, IRON, 5), lp)
put(tube('LHook', [(-.56, 0, 1.9), (-.56, 0, 1.86), (-.545, 0, 1.845)], .006, IRON, 5), lp)
# the tin lantern hanging from the hook: a base, four corner posts, glass panes, a peaked cap, a bail
LX, LZ = -.56, 1.62     # the lantern's centre
put(box('LBase', (.15, .15, .03), (LX, 0, LZ - .12), TIN, bevel=.006), lp)
for sx in (-1, 1):
    for sy in (-1, 1):
        put(box('LCorner', (.016, .016, .22), (LX + sx * .065, sy * .065, LZ - .005), TIN), lp)
for (sx, sy, w, d) in ((0, -1, .12, .006), (0, 1, .12, .006), (-1, 0, .006, .12), (1, 0, .006, .12)):
    put(box('LPane', (w, d, .2), (LX + sx * .062, sy * .062, LZ - .005), GLASS), lp)
put(cone('LCap', .115, .02, .09, (LX, 0, LZ + .15), TIN, verts=4, rot=(0, 0, math.pi / 4)), lp)
put(box('LCapRim', (.16, .16, .016), (LX, 0, LZ + .11), TIN, bevel=.004), lp)
put(torus('LBail', .045, .005, (LX, 0, LZ + .225), IRON, rot=(math.pi / 2, 0, 0), seg=10, ring=4), lp)
put(snow_cap('LCapSnow', (LX, 0, LZ + .17), (.06, .06, .025), res=.02), lp)
put(turned('LCandle', (LX, 0, LZ - .105), (LX, 0, LZ - .02), [(0, .02), (1, .02)], WAX, seg=8), lp)
put(ico('LFlame', .012, (LX, 0, LZ - .0), FLAME, scale=(1, 1, 1.8), sub=1), lp)
put(empty('LightAt', (LX, 0, LZ)), lp)

# ---------------------------------------------------------------- the plow marker stake
mk = item('Drive_marker')
parts = [tube('MStake', [(0, 0, -.05), (0, 0, 1.25)], .014, STAKE, 6),
         tube('MOrange', [(0, 0, 1.25), (0, 0, 1.55)], .016, ORANGE, 6),
         tube('MRefl', [(0, 0, 1.33), (0, 0, 1.4)], .0175, REFL, 6),
         cone('MTip', .016, .004, .04, (0, 0, 1.57), ORANGE, verts=6),
         snow_cap('MFoot', (0, 0, .0), (.07, .07, .03), res=.02)]
put(join(parts, 'Drive_markerMesh'), mk)


# ---------------------------------------------------------------- the inn sign at the road end
sg = item('Drive_sign')
for sx in (-1, 1):   # two peeled log posts, a touch out of true
    put(tube('SPost', [(sx * .95, 0, -.1), (sx * .955, .005, 1.2), (sx * .95, 0, 2.35)], [.085, .08, .075], BARK, 8), sg)
    put(cone('SPostEnd', .075, .07, .02, (sx * .95, 0, 2.36), ENDG, verts=8), sg)
    put(snow_cap('SPostSnow', (sx * .95, 0, 2.39), (.08, .08, .035), res=.02), sg)
put(tube('SBar', [(-1.25, 0, 2.2), (0, .01, 2.21), (1.25, 0, 2.2)], [.07, .075, .07], BARK, 8), sg)
for sx in (-1, 1): put(cone('SBarEnd', .07, .07, .02, (sx * 1.26, 0, 2.2), ENDG, verts=8, rot=(0, math.pi / 2, 0)), sg)
put(blob('SBarSnow', [{'co': (-1.1 + k * .22, 0, 2.28), 'r': .06, 'size': (1.6, 1.05, .45)} for k in range(11)], SNOW, res=.02, ratio=.45), sg)
# the board: thick, rounded corners, a carved rim, raised letters both faces
BZ = 1.68
put(box('SBoard', (1.5, .07, .46), (0, 0, BZ), BOARD, bevel=.03), sg)
for sy in (-1, 1):
    for (w, h, dx, dz) in ((1.38, .02, 0, .19), (1.38, .02, 0, -.19), (.02, .38, .69, 0), (.02, .38, -.69, 0)):
        put(box('SRim', (w, .012, h), (dx, sy * .038, BZ + dz), POSTD), sg)
    put(text('MOUNTAIN INN', .19, (0, sy * .04, BZ + .03), LETTER, rot_z=0 if sy < 0 else math.pi), sg)
    put(text('ROOMS  .  SOUP  .  A WARM FIRE', .055, (0, sy * .04, BZ - .12), LETTER, depth=.004, rot_z=0 if sy < 0 else math.pi), sg)
put(blob('SBoardSnow', [{'co': (-.6 + k * .15, 0, BZ + .235), 'r': .04, 'size': (1.8, .9, .55)} for k in range(9)], SNOW, res=.015, ratio=.45), sg)
for dx in (-.55, .55):   # chains of links up to the crossbar
    for k in range(9):   # up to the underside of the crossbar
        put(torus('SLink', .017, .0045, (dx, 0, BZ + .24 + k * .03), IRON, rot=(math.pi / 2 if k % 2 else 0, 0, math.pi / 2 if k % 2 else 0), seg=10, ring=4), sg)
# the gooseneck lamp: a foot clamped on the crossbar, the neck curving up and out over the front, a green enamel shade
# tipped back toward the board, a warm bulb under it, snow on the shade
put(box('LampFoot', (.09, .07, .03), (0, 0, 2.285), IRON, bevel=.006), sg)
neck = [(0, 0, 2.29), (0, -.02, 2.45), (0, -.12, 2.6), (0, -.3, 2.645), (0, -.42, 2.61), (0, -.465, 2.57)]
put(tube('LampNeck', neck, .012, IRON, 6), sg)
LT = math.radians(35)                                    # the shade's mouth tipped back toward the board (+Y) and down
LC = Vector((0, -.47, 2.52)); LD = Vector((0, math.sin(LT), -math.cos(LT)))
shade = cone('LampShade', .1, .03, .09, tuple(LC), ENAMEL, verts=10, rot=(LT, 0, 0))
sol = shade.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .006; select_only(shade); bpy.ops.object.modifier_apply(modifier=sol.name)
put(shade, sg)
put(torus('LampRim', .098, .006, tuple(LC + LD * .045), ENAMEL, rot=(LT, 0, 0), seg=12, ring=4), sg)
put(ico('LampBulb', .028, tuple(LC + LD * .02), GLASS, sub=2), sg)
put(blob('LampSnow', [{'co': tuple(LC - LD * .05 + Vector((0, 0, .012))), 'r': .05, 'size': (1.3, 1.0, .45)}], SNOW, res=.012, ratio=.5), sg)
put(empty('SignLightAt', tuple(LC + LD * .05)), sg)
# the plank under it on two S-hooks: OPEN and CLOSED, two children the game swaps
PZ = BZ - .42
for dx in (-.3, .3):
    put(tube('SHook', [(dx, 0, BZ - .23), (dx + .012, 0, BZ - .27), (dx, 0, BZ - .31), (dx - .01, 0, PZ + .1)], .005, IRON, 5), sg)
for nm, word, m in (('SignOpen', 'OPEN', OPENG), ('SignClosed', 'CLOSED', CLOSEDR)):
    e = empty(nm, (0, 0, PZ)); put(e, sg)
    put(box(nm + 'Plank', (.78, .04, .2), (0, 0, PZ), m, bevel=.012), e)
    for sy in (-1, 1):
        put(text(word, .12, (0, sy * .023, PZ), LETTER, depth=.004, rot_z=0 if sy < 0 else math.pi), e)

# ---------------------------------------------------------------- the lean-to woodshed beside the bay
lt = item('Drive_leanto')
W, D, HF, HB = 2.6, 1.15, 1.75, 1.3    # width (X), depth (Y, open front at -Y), front and back height
for sx in (-1, 1):
    put(box('LtPostF', (.1, .1, HF), (sx * W / 2, -D / 2, HF / 2), POST, bevel=.01), lt)
    put(box('LtPostB', (.1, .1, HB), (sx * W / 2, D / 2, HB / 2), POST, bevel=.01), lt)
for k in range(7):   # the back wall: rough planks, slightly uneven
    z = .1 + k * .17
    if z > HB - .08: break
    put(box('LtBack', (W + .06, .025, .155), (0, D / 2 + .05, z + .08), PLANK if k % 2 else PLANKD, rot=(0, rnd.uniform(-.01, .01), 0)), lt)
for sx in (-1, 1):   # side braces
    put(box('LtSide', (.025, D, .1), (sx * W / 2, 0, .5), PLANKD), lt)
# the roof: planks across, sloping from the front down to the back, eaves overhanging
ang = math.atan2(HF - HB, D)
for k in range(9):
    x = -W / 2 - .12 + k * (W + .24) / 8.0
    put(box('LtRoof', ((W + .24) / 8.0 - .01, D + .4, .03), (x, 0, (HF + HB) / 2 + .04), PLANK if k % 2 else PLANKD, rot=(-ang, 0, 0)), lt)   # high at the open front
put(box('LtRafterF', (W + .3, .08, .08), (0, -D / 2, HF), POSTD), lt)
put(box('LtRafterB', (W + .3, .08, .08), (0, D / 2, HB), POSTD), lt)
# the snow load: one soft slab lying on the roof planks, following the slope (front high), thickest in the middle and
# thinning to nothing at the eaves, with a slow lumpy swell; a thin solidify gives it an underside resting on the planks
def roof_snow():
    nx, ny = 18, 7
    x0, x1, y0, y1 = -W / 2 - .06, W / 2 + .06, -D / 2 - .16, D / 2 + .16
    ztop = lambda y: (HF + HB) / 2 + .04 + .015 / math.cos(ang) - y * math.tan(ang)
    vs, fs = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i / nx, j / ny; x = x0 + (x1 - x0) * u; y = y0 + (y1 - y0) * v
            edge = min(u, 1 - u, v, 1 - v)
            t = .11 * min(1.0, edge / .18) ** .6 * (1 + .25 * math.sin(x * 3.1 + y * 5.0) * math.cos(x * 1.7))
            vs.append((x, y, ztop(y) + .004 + t))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i; fs.append((a, a + 1, a + nx + 2, a + nx + 1))
    me = bpy.data.meshes.new('LtRoofSnow'); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new('LtRoofSnow', me); coll().objects.link(o); o.data.materials.append(SNOW)
    sol = o.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .012; sol.offset = -1
    select_only(o); bpy.ops.object.modifier_apply(modifier=sol.name)
    for p_ in me.polygons: p_.use_smooth = True
    return o
put(roof_snow(), lt)
# the stack: rows of split logs, ends toward the open front, a little ragged
parts = []
for row in range(6):   # rows nest into the ones under them, every other row shifted half a log
    for k in range(13):
        x = -W / 2 + .2 + k * .17 + (row % 2) * .085
        if x > W / 2 - .15: continue
        z = .08 + .08 + row * .135
        r = rnd.uniform(.075, .085); L = rnd.uniform(.4, .5); y = -.05 + rnd.uniform(-.04, .04)
        parts.append(tube('Log', [(x, y - L / 2, z), (x, y + L / 2, z)], r, BARKD if (row + k) % 3 else BARK, 6))
        parts.append(cone('LogEnd', r * .98, r * .98, .01, (x, y - L / 2 - .004, z), SPLIT, verts=6, rot=(math.pi / 2, 0, 0)))
parts.append(box('LtSkid', (W - .1, .1, .08), (0, -.1, .04), POSTD))
put(join(parts, 'LtStack'), lt)
put(snow_cap('LtStackSnow', (0, -.2, .16 + 5 * .135 + .07), (.9, .2, .03), res=.03), lt)
put(tube('LtStump', [(1.75, -.9, 0), (1.75, -.9, .45)], [.22, .2], BARK, 9), lt)
put(cone('LtStumpTop', .2, .2, .012, (1.75, -.9, .456), SPLIT, verts=9), lt)
put(snow_cap('LtStumpSnow', (1.75, -.9, .47), (.12, .12, .03), res=.02), lt)

# ---------------------------------------------------------------- the rowan with berries: ONE mesh
def rowan(name, h, seed):
    r = random.Random(seed); parts = []
    trunk = [(0, 0, -.1), (.04, .02, h * .3), (-.02, .05, h * .6), (.03, .03, h * .82)]
    parts.append(tube('t', trunk, [.13, .1, .075, .045], ROWAN, 7))
    for k in range(11):   # boughs spiralling up, angled up and out, each forking; berry clusters at the tips
        t = .32 + k * .055; base = Vector((0, .03, h * t)); a = k * 2.3 + r.uniform(-.4, .4); ln = (1.5 - t) * r.uniform(.75, 1.15)
        d = Vector((math.cos(a), math.sin(a), 0)); mid = base + d * ln * .5 + Vector((0, 0, ln * .4)); end = base + d * ln + Vector((0, 0, ln * .55))
        parts.append(tube('b', [base, mid, end], [.035, .022, .008], ROWAN, 5))
        tw = mid + d.cross(Vector((0, 0, 1))) * ln * .25 * (1 if k % 2 else -1) + Vector((0, 0, ln * .35))
        parts.append(tube('b', [mid, tw], [.016, .006], ROWAN, 4))
        for tip in (end, tw):   # a hanging cluster of berries on short stalks from the twig's tip, packed tight
            hub = tip + Vector((0, 0, -.06))
            parts.append(tube('st', [tip, hub], .004, ROWAN, 4))
            for j in range(16):
                c = hub + Vector((r.uniform(-.045, .045), r.uniform(-.045, .045), r.uniform(-.05, .015)))
                parts.append(ico('berry', r.uniform(.017, .023), tuple(c), BERRY if j % 3 else BERRYD, sub=1))
        if k % 3 == 1:   # snow in the crook where the bough leaves the trunk, resting on both
            c = base + d * .12 + Vector((0, 0, .06))
            parts.append(blob('s', [{'co': tuple(c), 'r': .07, 'size': (1.3, 1.0, .6)}], SNOW, res=.03, ratio=.45))
    parts.append(snow_cap('foot', (0, 0, 0), (.35, .35, .06), res=.05))
    return join(parts, name)
rw = item('Drive_rowan'); put(rowan('Drive_rowanMesh', 4.2, 5), rw)

# ---------------------------------------------------------------- flagstones: an irregular outline, extruded, bevelled,
#      the top two tones of pale granite in patches, a lip of snow lodged on one side
for i, (sx, sy, seed) in enumerate(((.42, .33, 1), (.37, .3, 2), (.46, .3, 3))):
    st = item('Drive_stone%d' % (i + 1))
    r = random.Random(seed)
    n = 9
    pts = []
    for k in range(n):
        a = k / n * 2 * math.pi + r.uniform(-.15, .15)
        f = r.uniform(.82, 1.0)
        pts.append((math.cos(a) * sx / 2 * f, math.sin(a) * sy / 2 * f))
    import bmesh
    bm = bmesh.new()
    lo_ = [bm.verts.new((x, y, -.04)) for x, y in pts]; hi_ = [bm.verts.new((x, y, .03)) for x, y in pts]
    bm.faces.new(hi_); bm.faces.new(lo_[::-1])
    for k in range(n): bm.faces.new((lo_[k], lo_[(k + 1) % n], hi_[(k + 1) % n], hi_[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('Drive_stone%dMesh' % (i + 1)); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new('Drive_stone%dMesh' % (i + 1), me); coll().objects.link(o); o.data.materials.append(STONE)
    bev = o.modifiers.new('bev', 'BEVEL'); bev.width = .018; bev.segments = 2
    sub = o.modifiers.new('sub', 'SUBSURF'); sub.levels = 1
    select_only(o); bpy.ops.object.modifier_apply(modifier=bev.name); bpy.ops.object.modifier_apply(modifier=sub.name)
    for v in o.data.vertices:   # a slightly domed, uneven top
        if v.co.z > 0:
            v.co.z += .012 * (1 - min(1, (v.co.x / (sx / 2)) ** 2 + (v.co.y / (sy / 2)) ** 2)) + .004 * math.sin(v.co.x * 31 + seed) * math.cos(v.co.y * 27)
    paint(o, [(STONED, lambda c, n_: n_.z < .6), (STONEL, lambda c, n_: math.sin(c.x * 23 + seed) * math.cos(c.y * 19) > .35)])
    for p_ in o.data.polygons: p_.use_smooth = False
    put(o, st)
    a = r.uniform(0, 6.28)   # snow lodged against one edge, lapping onto the top
    ex, ey = math.cos(a) * sx * .4, math.sin(a) * sy * .4
    put(blob('StoneSnow', [{'co': (ex, ey, .02), 'r': .07, 'size': (1.4, 1.0, .35)}, {'co': (ex * 1.15, ey * 1.15, .01), 'r': .06, 'size': (1.2, 1.0, .3)}], SNOW, res=.015, ratio=.45), st)
    j_ = join([c for c in st.children if c.type == 'MESH'], 'Drive_stone%dMesh' % (i + 1)); j_.parent = st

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
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; size = max((hi - lo).length, .05)
        cam.location = c + Vector((.7, -1.0, .45)).normalized() * size * 1.6
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects: o.hide_render = False
    bpy.data.objects.remove(cam, do_unlink=True)

# spread the roots out for a look in a live Blender; the export puts them back at the origin
os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type in ('MESH', 'EMPTY'): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'driveway.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
if not bpy.app.background:
    for i, rt in enumerate(roots): rt.location.x = i * 3.2
print('DRIVEWAY_OK', [r.name for r in roots])
