"""
The cabin itself and its furniture, for Cabin Keeper.

  blender.exe -b --factory-startup --python build_cabin.py -- <out_dir> [--preview]

Writes cabin.glb. Coordinates are authored in the GAME's frame (x right, y up, z toward the front door)
through g(x, y, z), which converts to Blender (x, -z, y); the glTF exporter turns that back into the game frame.
Nodes:
  Cabin_shell   round-log walls with chinking and crossed corners, plank floor, log beams, gables,
                plank roof with a thick snow blanket and icicles, and the stone fireplace + chimney.
  Cabin_porch   deck, log posts, porch roof with snow and icicles.
  Item_door     plank door with iron strap hinges and a wreath (hinge at x=0, opens toward +x).
  Item_bed, Item_table, Item_chair, Item_shelf, Item_cot (blanket node: CotBlanket), Item_bench,
  Item_stove (window material: StoveGlow), Item_rug, Item_woodrack,
  Item_dutchoven, Item_cauldron (soup pot on its fireplace crane), Item_kettle, Item_bakeset, Item_tray_raw, Item_cookies.
Furniture is built around its own origin, facing +z in the game (chair backs toward -z).
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, 'build_models.py'), encoding='utf8').read().split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(here, 'build_models.py')}
exec(compile(src.replace("ARGS = sys.argv", "ARGS = []\n_ignored = sys.argv"), 'helpers', 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else here
PREVIEW = '--preview' in ARGS
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)

def g(x, y, z): return (x, -z, y)          # game frame -> Blender frame
M = {k: mat(k, c, r) for k, c, r in [
    ('LogA', 0x8E5A33, .85), ('LogB', 0x9C6439, .85), ('LogC', 0x83512E, .85), ('LogEnd', 0xD3A46A, .8), ('LogRing', 0xA97A47, .8),
    ('Chink', 0xC9B79A, .95), ('Floor1', 0x6B4226, .7), ('Floor2', 0x784B2C, .7), ('Floor3', 0x61391F, .7), ('FloorDark', 0x2E1B10, 1),
    ('Plank', 0x6E4428, .8), ('Plank2', 0x5E3A22, .8), ('Beam', 0x5A3720, .8), ('Snow', 0xEEF2F8, .9), ('SnowShade', 0xDCE5F1, .9), ('Ice', 0xCFE7FB, .08),
    ('Stone1', 0x8C8278, .95), ('Stone2', 0x9B9086, .95), ('Stone3', 0x7E756C, .95), ('Stone4', 0xA39A8F, .95), ('Mortar', 0x4B4540, 1), ('Soot', 0x140C08, 1),
    ('Iron', 0x2A2725, .5), ('DoorWood', 0x7A4A2A, .75), ('DoorWood2', 0x86532F, .75), ('Wreath', 0x2E5A3C, .9), ('Berry', 0xC0392B, .4), ('Bow', 0xB8322A, .6),
    ('Wood', 0x6A4128, .7), ('WoodLight', 0x8A5A36, .7), ('WoodDark', 0x4A2E1B, .75), ('Linen', 0xF1E8D8, .9), ('Pillow', 0xF7F1E6, .9),
    ('Q1', 0xB9483B, .9), ('Q2', 0xE2C28A, .9), ('Q3', 0x557A8C, .9), ('Q4', 0xE8DCC7, .9), ('Q5', 0x8E5A7A, .9), ('Q6', 0xD07A3E, .9), ('Q7', 0x6E8B5B, .9),
    ('Runner', 0xC9473A, .9), ('Wax', 0xF3E6C8, .6), ('Flame', 0xFFD28A, .2), ('Brass', 0xC9A04F, .35), ('MugA', 0x557A8C, .5), ('MugB', 0xE2C28A, .5),
    ('Canvas', 0xD9CBB0, .95), ('CotBlanket', 0x557A8C, .9), ('Stripe', 0xE2C28A, .9), ('Cushion', 0xB86A3C, .9),
    ('StoveIron', 0x2B2826, .5), ('StoveGlow', 0xFF8A3D, .3), ('RugA', 0xA0594C, .95), ('RugB', 0xC9A160, .95), ('RugC', 0x6F8466, .95), ('RugD', 0xE6D8BE, .95), ('RugE', 0x7E6A84, .95),
    ('CastIron', 0x1F1C1B, .45), ('IronHi', 0x3A3431, .35), ('Enamel', 0xB5503C, .4), ('EnamelCream', 0xF3E6C8, .45), ('Dough', 0xF2DDB4, .8), ('Flour', 0xF8F4EC, 1), ('Bowl', 0xC98582, .45), ('Tray', 0x9AA0A6, .35), ('Plate', 0xF1E3CF, .4),
    ('Cookie', 0xD9A35E, .8), ('CookieEdge', 0xB57A3A, .8), ('Icing', 0xFFF6EC, .6), ('IcingPink', 0xF2A7A2, .6), ('Choc', 0x4A2A18, .6)]}
random_pick = lambda *keys: M[random.choice(keys)]

def join(objs, name):
    objs = [o for o in objs if o]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)   # origin at the world origin
    return o
def soft(name, size, loc, m, rot=(0, 0, 0), bevel=.03, segs=2):
    o = box(name, size, loc, m, rot=rot)
    mod = o.modifiers.new('bev', 'BEVEL'); mod.width = min(bevel, min(size) * .45); mod.segments = segs; mod.limit_method = 'NONE'
    select_only(o)
    try: bpy.ops.object.modifier_apply(modifier=mod.name)
    except RuntimeError: o.modifiers.remove(mod)   # a sliver too thin to bevel: keep it square
    bpy.ops.object.shade_flat()
    return o
def gsoft(name, x0, x1, y0, y1, z0, z1, m, bevel=.03, segs=2, rot=(0, 0, 0)):
    """Bevelled box from game-frame bounds."""
    return soft(name, (x1 - x0, z1 - z0, y1 - y0), g((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), m, rot=rot, bevel=bevel, segs=segs)
def rod(name, a, b, r, m, verts=10, r2=None):
    a, b = Vector(a), Vector(b); d = b - a
    o = cone(name, r, r if r2 is None else r2, d.length, tuple((a + b) / 2), m, verts=verts)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return o
def log(a, b, r, parts, caps=True):
    m = random_pick('LogA', 'LogB', 'LogC')
    parts.append(rod('Log', a, b, r, m, verts=10))
    if caps:
        a, b = Vector(a), Vector(b); d = (b - a).normalized()
        for p, s in ((a, -1), (b, 1)):
            parts.append(rod('LogEnd', p - d * s * .004, p + d * s * .008, r * .9, M['LogEnd'], verts=10))
            parts.append(torus('LogRing', r * .45, .006, tuple(p + d * s * .009), M['LogRing'], seg=10, ring=3))
            parts[-1].rotation_mode = 'QUATERNION'; parts[-1].rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
            select_only(parts[-1]); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
roots = []
def item(name):
    r = empty(name, (0, 0, 0)); roots.append(r); return r
def adopt(root, objs):
    for o in objs: parent_keep(o, root)

# ================================================================ the shell
H, ROW, T = 2.8, .28, .2
shell = []
WIN_FRONT = (-1.7, 1.3, 1.0, 2.05); DOOR = (2.0, 1.1, 0, 2.15); WIN_LEFT = (.3, 1.3, 1.0, 2.05); WIN_RIGHT = (-1.9, 1.0, 1.1, 1.95)
def wall(axis, fixed, a0, a1, openings, extend_even):
    """Round logs, one per row, interrupted by openings; corners alternate rows like notched logs."""
    # chinking backing behind the logs
    cur = a0
    def back(u0, u1, y0, y1):
        if u1 - u0 < .01 or y1 - y0 < .01: return
        if axis == 'x': shell.append(gsoft('Chink', u0, u1, y0, y1, fixed - .08, fixed + .08, M['Chink'], bevel=.005, segs=1))
        else: shell.append(gsoft('Chink', fixed - .08, fixed + .08, y0, y1, u0, u1, M['Chink'], bevel=.005, segs=1))
    for (c, w, y0, y1) in openings:
        back(cur, c - w / 2, 0, H); back(c - w / 2, c + w / 2, 0, y0); back(c - w / 2, c + w / 2, y1, H); cur = c + w / 2
    back(cur, a1, 0, H)
    # front/back walls sit on the full rows, side walls half a row up, so the logs interlock at the corners
    # like a real notched cabin and every row runs past the corner (no gaps that read as floating stubs)
    for k in range(10):
        y = .14 + k * ROW + (0 if extend_even else ROW / 2)
        if y > H + .1: continue
        ext = .27
        if k == 0 and not extend_even:   # a low sill log fills the half row under the side walls
            if axis == 'x': log(g(a0, .075, fixed), g(a1, .075, fixed), .095, shell)
            else: log(g(fixed, .075, a0), g(fixed, .075, a1), .095, shell)
        spans = [(a0 - ext, a1 + ext)]
        for (c, w, y0, y1) in openings:
            if y0 - .05 <= y <= y1 + .05:
                new = []
                for (s, e) in spans:
                    if c - w / 2 > s: new.append((s, min(e, c - w / 2)))
                    if c + w / 2 < e: new.append((max(s, c + w / 2), e))
                spans = new
        r = .148 * (.94 + random.random() * .08)
        for (s, e) in spans:
            if e - s < .05: continue
            if axis == 'x': log(g(s, y, fixed), g(e, y, fixed), r, shell)
            else: log(g(fixed, y, s), g(fixed, y, e), r, shell)
wall('x', 3.1, -4.2, 4.2, [WIN_FRONT, DOOR], True)
wall('x', -3.1, -4.2, 4.2, [], True)
wall('z', -4.1, -3.0, 3.0, [WIN_LEFT], False)
wall('z', 4.1, -3.0, 3.0, [WIN_RIGHT], False)
# floor: bevelled boards over a dark subfloor
shell.append(gsoft('Subfloor', -4.2, 4.2, -.22, -.02, -3.2, 3.2, M['FloorDark'], bevel=.004, segs=1))
z = -3.2
while z < 3.2:
    s = -4.2
    while s < 4.2:
        e = min(4.2, s + 1.3 + random.random() * 2.3)
        shell.append(gsoft('Board', s + .008, e - .008, -.05, -.002 - random.random() * .003, z + .01, z + .31, random_pick('Floor1', 'Floor2', 'Floor3'), bevel=.012, segs=1))
        s = e
    z += .32
# beams and ridge as logs
for bx in (-2.6, 0, 2.6): log(g(bx, 2.73, -3.05), g(bx, 2.73, 3.05), .1, shell, caps=False)
log(g(-4.3, 4.16, 0), g(4.3, 4.16, 0), .11, shell)
# gables: vertical boards under the roof line
for sx in (-1, 1):
    zc = -3.25
    while zc < 3.25:
        top = 2.8 + 1.55 * (1 - abs(zc + .13) / 3.3)
        if top - 2.8 > .05: shell.append(gsoft('Gable', sx * 4.1 - .09, sx * 4.1 + .09, 2.8, top, zc, zc + .25, random_pick('Plank', 'Plank2'), bevel=.01, segs=1))
        zc += .26
def _mesh(name, vs, fs, m, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = smooth
    return o
def eave_lip(name, x0, x1, y, z, r, seed=0.0):
    """A smooth rolled lip of snow along an eave: an oval tube that swells and dips gently, with closed, rounded ends."""
    n, seg, vs, fs = 72, 14, [], []
    for i in range(n + 1):
        t = i / n; x = x0 + (x1 - x0) * t
        end = min(1.0, min(t, 1 - t) / .025) ** .5
        rr = r * (1 + .13 * math.sin(t * 21.7 + seed) + .07 * math.sin(t * 53.1 + 1.3 + seed)) * (.35 + .65 * end)
        cy = y + .012 * math.sin(t * 13.3 + seed)
        for k in range(seg):
            a = k / seg * 2 * math.pi
            vs.append(g(x, cy + math.sin(a) * rr * .72, z + math.cos(a) * rr * 1.05))
    for i in range(n):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    vs.append(g(x0 - r * .1, y, z)); c0 = len(vs) - 1; fs += [(c0, (k + 1) % seg, k) for k in range(seg)]
    vs.append(g(x1 + r * .1, y, z)); c1 = len(vs) - 1; base = n * seg; fs += [(c1, base + k, base + (k + 1) % seg) for k in range(seg)]
    return _mesh(name, vs, fs, M['Snow'])
def icicle(name, x, ytop, z, length, r, rnd=None):
    """A proper icicle: an oval, slightly twisting cross-section, frozen-drip rings that get closer together
    toward the tip, a gentle bend, and a tiny drop of meltwater hanging off the point."""
    rnd = rnd or random
    seg, rings = 12, 20
    vs, fs = [], []
    bend_x, bend_z = (rnd.random() - .5) * .05 * length, (rnd.random() - .5) * .05 * length
    ov = .82 + rnd.random() * .14; twist = rnd.random() * 3.0
    ph1, ph2 = rnd.random() * 6.28, rnd.random() * 6.28
    for j in range(rings + 1):
        t = j / rings                                   # 0 at the root, 1 at the tip
        taper = (1 - t) ** 1.35                          # a long, fine point
        root = 1 + .35 * max(0.0, 1 - t / .12) ** 2      # flares where it freezes onto the eave
        ripple = 1 + .09 * math.sin(t * (18 + 10 * t) + ph1) * (1 - t * .6) + .04 * math.sin(t * 41 + ph2)
        rr = r * max(taper, 0.0) * root * ripple
        yy = ytop - t * length
        cx = x + bend_x * t * t; cz = z + bend_z * t * t
        for k in range(seg):
            a = k / seg * 2 * math.pi + twist * t
            vs.append(g(cx + math.cos(a) * rr, yy, cz + math.sin(a) * rr * ov))
    for j in range(rings):
        for k in range(seg): fs.append((j * seg + k, j * seg + (k + 1) % seg, (j + 1) * seg + (k + 1) % seg, (j + 1) * seg + k))
    vs.append(g(x, ytop + .006, z)); c = len(vs) - 1; fs += [(c, (k + 1) % seg, k) for k in range(seg)]
    o = _mesh(name, vs, fs, M['Ice'])
    parts = [o]
    if length > .12 and rnd.random() < .6:              # a meltwater drop clinging to the point
        tip = (x + bend_x, ytop - length - .002, z + bend_z)
        d = ico(name + 'Drop', r * .26, g(*tip), M['Ice'], scale=(1, 1, 1.3), sub=2)
        select_only(d); bpy.ops.object.shade_smooth(); parts.append(d)
    return parts
def icicle_run(name, x0, x1, ytop, z, base_len, out, corner_boost=.6):
    """Icicles hanging from an eave the way they really form: in little clusters (one long one with shorter
    neighbours), gaps between clusters, and longer ones toward the corners where meltwater collects.
    A thin frozen ridge runs under the snow lip and every icicle grows from it."""
    rnd = random.Random(int((x0 + z) * 100) & 0xffff)
    ridge = []
    n = 90
    for i in range(n + 1):
        t = i / n; x = x0 + (x1 - x0) * t
        ridge.append(g(x, ytop + .008 * math.sin(t * 37 + z), z))
    x = x0 + rnd.random() * .15
    while x < x1 - .05:
        edge = 1 - min(x - x0, x1 - x) / ((x1 - x0) / 2)      # 0 in the middle, 1 at the corners
        size = base_len * (.8 + rnd.random() * .5) * (1 + corner_boost * edge * edge)
        k = rnd.choice((1, 2, 2, 3, 3, 3))
        offs = sorted(rnd.uniform(-.07, .07) for _ in range(k))
        lead = rnd.randrange(k)
        for i, o in enumerate(offs):
            L = size * (1 if i == lead else .3 + rnd.random() * .45)
            r = .012 + .014 * min(1, L / .35) + rnd.random() * .004
            out.extend(icicle(name, x + o, ytop - .004, z + rnd.uniform(-.012, .012), L, r, rnd))
        x += .26 + rnd.random() * .42
def tube_ice(name, pts, r, seg=8):
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.orthogonal().normalized(); b = t.cross(a)
        rr = r * (1 + .25 * math.sin(i * .9))
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    return _mesh(name, vs, fs, M['Ice'])
# roof: planks, a thick snow blanket, a rolled snow lip along the eaves, and icicles
PEAK = H + 1.55
run, rise = 3.75, 1.55 * 3.75 / 3.3
L = math.hypot(run, rise) + .12; ang = math.atan2(rise, run)
for sz in (1, -1):                 # +1 = front (toward the porch)
    cy = PEAK - rise / 2 + .08
    th = ang if sz > 0 else -ang
    for i in range(12):
        x = -4.5 + i * .75 + .375
        o = soft('RoofPlank', (.72, L, .14), (0, 0, 0), random_pick('Plank', 'Plank2'), bevel=.015, segs=1)
        o.rotation_euler = (th, 0, 0); select_only(o); bpy.ops.object.transform_apply(rotation=True)
        o.location = g(x, cy, sz * run / 2); shell.append(o)
    # a continuous board deck just inside the planks' top faces: the gaps between planks show dark wood, not the snow above
    dk = box('RoofDeck', (9.0, L - .02, .1), (0, 0, 0), M['Plank2'])
    dk.rotation_euler = (th, 0, 0); select_only(dk); bpy.ops.object.transform_apply(rotation=True)
    dk.location = g(0, cy, sz * run / 2); shell.append(dk)
    sn = soft('RoofSnow', (9.2, L + .1, .22), (0, 0, 0), M['Snow'], bevel=.08, segs=3)
    sn.rotation_euler = (th, 0, 0); select_only(sn); bpy.ops.object.transform_apply(rotation=True)
    sn.location = g(0, cy + .18, sz * (run / 2 + .02)); shell.append(sn)
    eave_y, eave_z = PEAK - rise - .02, sz * (run + .03)
    shell.append(eave_lip('EaveSnow', -4.55, 4.55, eave_y + .1, eave_z, .1, seed=sz * 2.0))
    icicle_run('Icicle', -4.45, 4.45, eave_y + .03, eave_z, .26, shell)
    for i in range(6):     # rafter tails under the eaves
        x = -3.9 + i * 1.56
        shell.append(gsoft('Rafter', x - .06, x + .06, eave_y - .05, eave_y + .07, sz * 3.25 - .2, sz * 3.25 + .2, M['Beam'], bevel=.01, segs=1))
# fireplace: rounded stones over mortar
def stones(x0, x1, y0, y1, z0, z1, rowh=.2):
    shell.append(gsoft('Mortar', x0 + .02, x1 - .02, y0, y1 - .01, z0 + .02, z1 - .02, M['Mortar'], bevel=.005, segs=1))
    y = y0
    while y < y1 - .02:
        h = min(rowh * (.85 + random.random() * .3), y1 - y); x = x0 - random.random() * .05
        while x < x1 - .02:
            w = min(x1 - x, .18 + random.random() * .22)
            if w > .04:
                d = (z1 - z0) + .02 + random.random() * .04
                shell.append(gsoft('Stone', x + .012, x + w - .012, y + .012, y + h - .012, (z0 + z1) / 2 - d / 2, (z0 + z1) / 2 + d / 2,
                                   random_pick('Stone1', 'Stone2', 'Stone3', 'Stone4'), bevel=.035, segs=2, rot=(0, 0, (random.random() - .5) * .04)))
            x += w
        y += h
stones(-1.4, 1.4, 0, .14, -3.0, -2.0, .14)
stones(-1.2, -.7, .14, 1.14, -3.0, -2.36)
stones(.7, 1.2, .14, 1.14, -3.0, -2.36)
stones(-1.2, 1.2, 1.14, 1.5, -3.0, -2.36, .18)
stones(-.95, .95, 1.62, 2.8, -3.0, -2.46)
stones(-.65, .65, 0, 5.6, -3.7, -3.2, .3)
shell.append(gsoft('ChimneyCap', -.78, .78, 5.55, 5.75, -3.82, -3.08, M['Stone3'], bevel=.04))
shell.append(gsoft('Mantel', -1.45, 1.45, 1.5, 1.62, -3.0, -2.18, M['WoodDark'], bevel=.025, segs=2))
for sx in (-1, 1): shell.append(gsoft('Corbel', sx * 1.05 - .06, sx * 1.05 + .06, 1.32, 1.5, -2.42, -2.22, M['WoodDark'], bevel=.02))
shell.append(gsoft('Soot', -.7, .7, .14, 1.05, -2.99, -2.94, M['Soot'], bevel=.003, segs=1))
shell.append(gsoft('Firebox', -.7, .7, .14, .16, -2.95, -2.38, M['Soot'], bevel=.003, segs=1))
cabin_shell = join(shell, 'Cabin_shell')
roots.append(cabin_shell)

# ================================================================ porch
porch = []
porch.append(gsoft('PorchBase', -4.4, 4.4, -.04, .02, 3.2, 5.2, M['FloorDark'], bevel=.004, segs=1))
zz = 3.25
while zz < 5.15:
    s = -4.4
    while s < 4.4:
        e = min(4.4, s + 2 + random.random() * 2.5)
        porch.append(gsoft('Deck', s + .01, e - .01, .02, .075, zz + .01, zz + .25, random_pick('Floor1', 'Floor2', 'Plank'), bevel=.012, segs=1))
        s = e
    zz += .28
for px in (-4.25, -1.4, 1.4, 4.25): log(g(px, .07, 5.1), g(px, 2.5, 5.1), .09, porch, caps=False)
log(g(-4.4, 2.45, 5.1), g(4.4, 2.45, 5.1), .1, porch)
for i in range(12):
    x = -4.5 + i * .75 + .375
    o = soft('PorchRoof', (.72, 2.3, .12), (0, 0, 0), random_pick('Plank', 'Plank2'), bevel=.015, segs=1)
    o.rotation_euler = (.18, 0, 0); select_only(o); bpy.ops.object.transform_apply(rotation=True)
    o.location = g(x, 2.62, 4.25); porch.append(o)
ps = soft('PorchSnow', (9.1, 2.35, .16), (0, 0, 0), M['Snow'], bevel=.06, segs=3)
ps.rotation_euler = (.18, 0, 0); select_only(ps); bpy.ops.object.transform_apply(rotation=True); ps.location = g(0, 2.77, 4.27); porch.append(ps)
porch.append(eave_lip('PorchEave', -4.5, 4.5, 2.62, 5.41, .085, seed=4.0))   # sits on the roof edge; nothing hangs into the porch
icicle_run('Icicle', -4.4, 4.4, 2.565, 5.44, .2, porch, corner_boost=.4)
cabin_porch = join(porch, 'Cabin_porch'); roots.append(cabin_porch)

# ================================================================ door (hinge at x=0, spans +x, outside faces +z)
dr = item('Item_door'); parts = []
W, DH = 1.1, 2.15
for i in range(5):
    x0 = i * W / 5
    parts.append(gsoft('DoorPlank', x0 + .006, x0 + W / 5 - .006, 0, DH, -.035, .035, random_pick('DoorWood', 'DoorWood2'), bevel=.012, segs=1))
for yy in (.45, 1.65): parts.append(gsoft('DoorBatten', .05, W - .05, yy - .06, yy + .06, -.06, -.035, M['DoorWood2'], bevel=.01, segs=1))
brace = gsoft('DoorBrace', -.53, .53, -.045, .045, -.058, -.036, M['DoorWood2'], bevel=.01, segs=1)
brace.rotation_euler = (0, math.atan2(1.08, .95), 0); select_only(brace); bpy.ops.object.transform_apply(rotation=True); brace.location = g(W / 2, 1.05, -.047); parts.append(brace)
for yy in (.45, 1.65):
    parts.append(gsoft('Hinge', 0, .55, yy - .03, yy + .03, .035, .05, M['Iron'], bevel=.008, segs=1))
    parts.append(rod('HingeBolt', g(.05, yy, .03), g(.05, yy, .06), .014, M['Iron'], verts=6))
parts.append(ico('Knob', .045, g(W - .12, 1.0, .07), M['Brass'], sub=1)); parts.append(ico('KnobIn', .045, g(W - .12, 1.0, -.07), M['Brass'], sub=1))
parts.append(gsoft('Latch', W - .2, W - .05, .97, 1.03, .035, .05, M['Iron'], bevel=.006, segs=1))
wr = torus('Wreath', .2, .07, g(W / 2, 1.62, .1), M['Wreath'], rot=(math.pi / 2, 0, 0), seg=14, ring=6); parts.append(wr)
for i in range(9):
    a = i / 9 * 2 * math.pi; parts.append(ico('Berry', .028, g(W / 2 + math.cos(a) * .2, 1.62 + math.sin(a) * .2, .17), M['Berry'], sub=1))
for s in (1, -1): parts.append(torus('BowLoop', .045, .016, g(W / 2 + s * .05, 1.4, .13), M['Bow'], rot=(math.pi / 2, 0, s * .5), seg=8, ring=3))
adopt(dr, parts)

# ================================================================ furniture
def furniture(name, build):
    r = item(name); parts = []; build(parts); adopt(r, parts); return r
def bed(p):
    for sx in (-1, 1):
        for sz, top in ((-1, 1.05), (1, .72)):
            p.append(rod('Post', g(sx * .6, 0, sz * 1.05), g(sx * .6, top, sz * 1.05), .05, M['Wood'], verts=8))
            p.append(ico('Finial', .06, g(sx * .6, top + .03, sz * 1.05), M['WoodLight'], sub=1))
        p.append(gsoft('SideRail', sx * .6 - .04, sx * .6 + .04, .18, .34, -1.02, 1.02, M['Wood'], bevel=.012))
    for sz in (-1, 1): p.append(gsoft('EndRail', -.58, .58, .18, .34, sz * 1.05 - .04, sz * 1.05 + .04, M['Wood'], bevel=.012))
    p.append(gsoft('HeadRail', -.58, .58, .88, .98, -1.09, -1.01, M['Wood'], bevel=.015))
    for i in range(6): p.append(rod('Slat', g(-.42 + i * .168, .34, -1.05), g(-.42 + i * .168, .88, -1.05), .02, M['WoodLight'], verts=6))
    p.append(gsoft('FootRail', -.58, .58, .58, .66, 1.01, 1.09, M['Wood'], bevel=.015))
    p.append(gsoft('Mattress', -.56, .56, .32, .5, -1.0, 1.0, M['Linen'], bevel=.06, segs=3))
    qc = ['Q1', 'Q2', 'Q3', 'Q4', 'Q5', 'Q6', 'Q7']
    for i in range(4):
        for j in range(5):
            x0 = -.6 + i * .3; z0 = -.33 + j * .29
            p.append(gsoft('Patch', x0 + .004, x0 + .296, .49, .57, z0 + .004, z0 + .286, M[qc[(i * 3 + j * 5) % 7]], bevel=.03, segs=2))
    for s in (-1, 1): p.append(blob('PillowBlob', [{'co': g(s * .22, .58, -.78), 'r': .1, 'size': (2.1, 1.3, .6)}], M['Pillow'], res=.03, ratio=.4))
TLEG = [(0, .62), (.04, .78), (.08, .7), (.12, .82), (.16, .82), (.2, .66), (.55, .8), (.75, .9), (.8, 1.0), (.84, .8), (.92, .95), (.96, 1.0), (1, 1.0)]
def turned_g(name, a, b, r, m, prof, seg=10): return turned(name, g(*a), g(*b), [(t, k * r) for t, k in prof], m, seg=seg)
def table(p):
    # a farmhouse table: four planks between breadboard ends held by pegs, a beaded apron, turned legs with square tops,
    # and an H-stretcher low down. Top at .8 (the game reads it off the "Top" meshes and sets the candle and mugs on it).
    for i in range(4):
        z0 = -.44 + i * .22
        p.append(gsoft('TopBoard', -.6, .6, .75, .8, z0 + .002, z0 + .218, M['Wood'], bevel=.008, segs=2))
    p.append(gsoft('TopUnder', -.6, .6, .73, .755, -.43, .43, M['WoodDark'], bevel=.004, segs=1))   # under the plank gaps: shadow, not floor
    for sx in (-1, 1):
        p.append(gsoft('TopEnd', min(sx * .6, sx * .66), max(sx * .6, sx * .66), .75, .8, -.44, .44, M['Wood'], bevel=.01, segs=2))
        for k in (-1, 0, 1): p.append(ico('TopPeg', .011, g(sx * .63, .8, k * .3), M['WoodDark'], scale=(1, 1, .35), sub=1))
    for sz in (-1, 1):
        p.append(gsoft('Apron', -.52, .52, .62, .73, sz * .34 - .02, sz * .34 + .02, M['WoodDark'], bevel=.008, segs=1))
        p.append(rod('ApronBead', g(-.52, .625, sz * .362), g(.52, .625, sz * .362), .008, M['WoodDark'], verts=6))
    for sx in (-1, 1):
        p.append(gsoft('Apron', sx * .56 - .02, sx * .56 + .02, .62, .73, -.3, .3, M['WoodDark'], bevel=.008, segs=1))
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * .56, sz * .34
            p.append(gsoft('LegBlock', x - .042, x + .042, .6, .73, z - .042, z + .042, M['WoodDark'], bevel=.008, segs=2))
            p.append(turned_g('Leg', (x, 0, z), (x, .6, z), .046, M['WoodDark'], TLEG))
        p.append(turned_g('Stretcher', (sx * .56, .14, -.34), (sx * .56, .14, .34), .018, M['WoodDark'], [(0, 1), (.1, .8), (.45, .9), (.5, 1.2), (.55, .9), (.9, .8), (1, 1)], seg=8))
    p.append(turned_g('Stretcher', (-.56, .14, 0), (.56, .14, 0), .02, M['WoodDark'], [(0, 1), (.08, .8), (.46, .9), (.5, 1.25), (.54, .9), (.92, .8), (1, 1)], seg=8))
    # the runner, hanging a little over each end, with tassels
    p.append(gsoft('Runner', -.66, .66, .8, .806, -.15, .15, M['Runner'], bevel=.002, segs=1))
    for sx in (-1, 1):
        p.append(gsoft('Runner', sx * .666 - .004, sx * .666 + .004, .69, .806, -.15, .15, M['Runner'], bevel=.002, segs=1))
        for k in range(3):
            tz = -.13 + k * .13
            p.append(cone('RunnerTassel', .012, .003, .04, g(sx * .668, .665, tz), M['Runner'], verts=6, rot=(0, 0, 0)))
    p.append(cone('Holder', .06, .045, .025, g(.15, .815, .05), M['Brass'], verts=10))
    p.append(cone('Candle', .03, .03, .16, g(.15, .905, .05), M['Wax'], verts=10))
    p.append(ico('Flame', .02, g(.15, 1.0, .05), M['Flame'], scale=(1, 1, 1.8), sub=1))
    for x, z, m in ((-.3, -.1, 'MugA'), (-.15, .18, 'MugB')):
        p.append(cone('Mug', .045, .04, .1, g(x, .85, z), M[m], verts=10))
        p.append(torus('MugHandle', .028, .008, g(x + .05, .85, z), M[m], rot=(math.pi / 2, 0, 0), seg=8, ring=3))
def chair(p):
    # a ladder-back chair: dished seat, turned front legs, back posts that run up from the floor with finials, three
    # curved slats, turned stretchers, and a tie-on cushion. Seat top .48, pad to ~.52 (the game sits people on it).
    seat = gsoft('Seat', -.24, .24, .44, .48, -.225, .225, M['WoodLight'], bevel=.016)
    bend(seat, lambda c: Vector((c.x, c.y, c.z - .01 * max(0, 1 - (c.x / .22) ** 2) * max(0, 1 - (c.y / .21) ** 2) * (c.z > 0))))
    p.append(seat)
    LP = [(0, .75), (.05, .9), (.1, .8), (.3, .95), (.5, .85), (.56, 1.15), (.62, 1.15), (.68, .85), (.92, .95), (1, 1.0)]
    for sx in (-1, 1):
        p.append(turned_g('CLeg', (sx * .215, 0, .2), (sx * .2, .44, .185), .024, M['Wood'], LP, seg=8))
        p.append(turned_g('BackPost', (sx * .215, 0, -.2), (sx * .205, 1.0, -.255), .025, M['Wood'],
                          [(0, .75), (.04, .9), (.12, .8), (.24, 1.15), (.28, 1.15), (.32, .85), (.95, .85), (1, .8)], seg=8))
        p.append(ico('Finial', .03, g(sx * .205, 1.03, -.258), M['Wood'], scale=(1, 1, 1.3), sub=2))
        p.append(turned_g('Stretcher', (sx * .21, .16, -.19), (sx * .21, .16, .19), .012, M['Wood'], [(0, 1), (.45, .9), (.5, 1.25), (.55, .9), (1, 1)], seg=6))
    p.append(turned_g('Stretcher', (-.21, .2, .19), (.21, .2, .19), .013, M['Wood'], [(0, 1), (.45, .9), (.5, 1.3), (.55, .9), (1, 1)], seg=6))
    p.append(turned_g('Stretcher', (-.21, .24, -.2), (.21, .24, -.2), .012, M['Wood'], [(0, 1), (1, 1)], seg=6))
    for yy, hh in ((.62, .06), (.77, .07), (.93, .09)):   # ladder slats, bowed back to hug a back, the top one tallest
        zb = -.2 - .055 * (yy - .48) / .52
        sl = gsoft('BackRail', -.2, .2, yy - hh / 2, yy + hh / 2, zb - .012, zb + .012, M['WoodLight'], bevel=.008)
        bend(sl, lambda c: Vector((c.x, c.y + .35 * (.04 - c.x * c.x) * -1 + .014, c.z + (.012 if yy > .9 else 0) * max(0, 1 - (c.x / .2) ** 2))))
        p.append(sl)
    pad = plump('Pad', (.4, .38, .035), g(0, .497, .01), M['Cushion'], crown=.012, bevel=.014)
    p.append(pad)
    for sx in (-1, 1):   # ties round the back posts
        tp = [g(sx * .17, .5, -.18), g(sx * .195, .51, -.21), g(sx * .232, .5, -.222), g(sx * .238, .47, -.21), g(sx * .232, .43, -.2)]
        for a_, b_ in zip(tp, tp[1:]): p.append(rod('PadTie', a_, b_, .006, M['Cushion'], verts=5))
for k, c, r in [('Herb', 0x6E8B4A, .9), ('HerbDry', 0x9C8A4E, .9), ('Garlic', 0xEFE6D6, .7), ('Crock', 0xC9A77A, .4), ('CrockDark', 0x7A5A3A, .5),
                ('JamRed', 0xA8323A, .25), ('JamAmber', 0xD08A2A, .25), ('Gingham', 0xC94A3C, .9), ('TwineC', 0xC8B08A, .9)]:
    M[k] = mat(k, c, r)
def shelf(p):
    # sides: thick boards with a softened top and a shaped foot
    for sz in (-1, 1):
        p.append(gsoft('Side', -.26, .26, .02, 1.9, sz * .7 - .035, sz * .7 + .035, M['WoodDark'], bevel=.016, segs=2))
        p.append(gsoft('SideFoot', -.27, .27, 0, .06, sz * .7 - .045, sz * .7 + .045, M['Beam'], bevel=.01))
    # back: vertical planks in two tones
    zc = -.665
    for i in range(7):
        w = 1.33 / 7
        p.append(gsoft('BackPlank', -.255, -.225, .02, 1.88, zc + i * w + .003, zc + (i + 1) * w - .003, M['Plank' if i % 2 else 'Plank2'], bevel=.004, segs=1))
    # shelves with a raised front lip so nothing rolls off
    for yy in (.12, .62, 1.12, 1.62):
        p.append(gsoft('Shelf', -.235, .235, yy - .022, yy + .018, -.665, .665, M['Wood'], bevel=.008, segs=1))
        p.append(gsoft('ShelfLip', .215, .245, yy + .012, yy + .05, -.665, .665, M['WoodLight'], bevel=.006, segs=1))
    p.append(gsoft('Kick', .2, .25, .02, .1, -.665, .665, M['WoodDark'], bevel=.008, segs=1))
    # stepped crown with little dentil blocks
    p.append(gsoft('Crown1', -.27, .27, 1.88, 1.93, -.745, .745, M['WoodDark'], bevel=.01))
    p.append(gsoft('Crown2', -.29, .3, 1.93, 1.975, -.78, .78, M['Beam'], bevel=.014))
    for i in range(13):
        zz = -.66 + i * .11
        p.append(gsoft('Dentil', .265, .29, 1.85, 1.88, zz - .025, zz + .025, M['WoodLight'], bevel=.004, segs=1))
    # a garlic braid hanging on the side (the drying herbs that hung inside were removed: they floated in front of the jars)
    for k in range(6):
        p.append(ico('Garlic', .028 - k * .002, g(.27, 1.45 - k * .065, .74 - (k % 2) * .015), M['Garlic'], scale=(1, 1, 1.15), sub=1))
    p.append(rod('GarlicRope', g(.27, 1.52, .74), g(.27, 1.1, .73), .005, M['TwineC'], verts=5))
    # on top: a crock, two jars of preserves with gingham tops, and a folded cloth
    p.append(rod('Crock', g(0, 1.975, -.45), g(0, 2.17, -.45), .09, M['Crock'], verts=14, r2=.075))
    p.append(cone('CrockLid', .08, .07, .025, g(0, 2.18, -.45), M['CrockDark'], verts=14))
    p.append(ico('CrockKnob', .018, g(0, 2.2, -.45), M['CrockDark'], sub=1))
    for zz, jam in ((-.1, 'JamRed'), (.08, 'JamAmber')):
        p.append(rod('Jar', g(.02, 1.975, zz), g(.02, 2.1, zz), .05, M[jam], verts=12))
        p.append(rod('JarNeck', g(.02, 2.095, zz), g(.02, 2.115, zz), .042, M['Wax'], verts=12))
        p.append(cone('Gingham', .066, .058, .02, g(.02, 2.12, zz), M['Gingham'], verts=10))
        p.append(torus('JarTie', .051, .005, g(.02, 2.105, zz), M['TwineC'], seg=12, ring=3))
    p.append(gsoft('Cloth', -.12, .14, 1.975, 2.0, .3, .55, M['Linen'], bevel=.008))
    p.append(gsoft('ClothStripe', -.121, .141, 1.976, 2.001, .4, .43, M['Runner'], bevel=.003, segs=1))
def cot(p):
    for sx in (-1, 1):
        p.append(gsoft('CotRail', sx * .34 - .03, sx * .34 + .03, .27, .33, -.98, .98, M['Wood'], bevel=.01))
        for sz in (-1, 1): p.append(rod('CotLeg', g(sx * .32, 0, sz * .92), g(sx * .32, .3, sz * .92), .025, M['Wood'], verts=6))
    p.append(gsoft('Sling', -.33, .33, .3, .36, -.95, .95, M['Canvas'], bevel=.015))
    p.append(gsoft('Pad', -.32, .32, .35, .41, -.93, .93, M['Linen'], bevel=.025, segs=2))
    p.append(blob('CotPillow', [{'co': g(0, .45, -.75), 'r': .11, 'size': (2.2, 1.1, .55)}], M['Pillow'], res=.03, ratio=.4))
    # no folded blanket on the cot: a sleeping guest gets their own quilt (sleeperQuilt in the game)
def bench(p):
    p.append(gsoft('BenchTop', -.6, .6, .42, .48, -.2, .2, M['WoodLight'], bevel=.015))
    for sx in (-1, 1):
        p.append(gsoft('BenchLeg', sx * .48 - .05, sx * .48 + .05, 0, .42, -.16, .16, M['Wood'], bevel=.012))
    p.append(gsoft('BenchStretch', -.45, .45, .12, .17, -.03, .03, M['Wood'], bevel=.01))
    p.append(gsoft('BenchPad', -.55, .55, .48, .54, -.17, .17, M['Cushion'], bevel=.02, segs=2))
def stove(p):
    p.append(rod('Belly', g(0, .14, 0), g(0, .66, 0), .25, M['StoveIron'], verts=14, r2=.22))
    p.append(cone('Top', .27, .27, .04, g(0, .68, 0), M['StoveIron'], verts=14))
    p.append(cone('Base', .26, .26, .04, g(0, .13, 0), M['StoveIron'], verts=14))
    for a in range(3): p.append(rod('SLeg', g(math.cos(a * 2.1) * .18, 0, math.sin(a * 2.1) * .18), g(math.cos(a * 2.1) * .16, .13, math.sin(a * 2.1) * .16), .025, M['StoveIron'], verts=6))
    p.append(gsoft('Window', -.09, .09, .3, .44, .2, .24, M['StoveGlow'], bevel=.01, segs=1))
    p.append(gsoft('Grate', -.12, .12, .28, .46, .225, .245, M['StoveIron'], bevel=.004, segs=1))
    p.append(rod('Pipe', g(0, .7, -.05), g(0, 2.6, -.05), .07, M['StoveIron'], verts=10))
    p.append(cone('Collar', .11, .11, .04, g(0, 2.58, -.05), M['StoveIron'], verts=10))
    p.append(ico('Knob', .03, g(.12, .37, .25), M['Brass'], sub=1))
def rug(p):
    cols = ['RugA', 'RugB', 'RugC', 'RugD', 'RugE', 'RugB']
    # a stitched backing under the braids, so the floor never shows between two rings
    p.append(cone('RugBase', 1.16, 1.16, .014, g(0, .007, 0), M['RugA'], verts=56))
    for i in range(7):
        rr = 1.1 - i * .155
        if rr < .1: break
        # minor radius a touch over half the spacing (hexagonal cross-section), so neighbouring braids press together
        t = torus('Braid', rr, .09, g(0, .02, 0), M[cols[i % len(cols)]], seg=48, ring=6)
        t.scale = (1, 1, .28); select_only(t); bpy.ops.object.transform_apply(scale=True); p.append(t)
    p.append(cone('RugCenter', .12, .12, .03, g(0, .018, 0), M['RugD'], verts=12))
def woodrack(p):
    for sx in (-1, 1):
        for sz in (-1, 1): p.append(rod('RackPost', g(sx * .88, 0, sz * .42), g(sx * .88, 1.15 + (.1 if sz < 0 else 0), sz * .42), .05, M['Wood'], verts=8))
    p.append(gsoft('RackFloor', -.9, .9, 0, .05, -.45, .45, M['Wood'], bevel=.01))
    roof = soft('RackRoof', (2.0, 1.1, .07), (0, 0, 0), M['Plank'], bevel=.012, segs=1)
    roof.rotation_euler = (-.12, 0, 0); select_only(roof); bpy.ops.object.transform_apply(rotation=True); roof.location = g(0, 1.27, 0); p.append(roof)
    sn = soft('RackSnow', (2.05, 1.12, .12), (0, 0, 0), M['Snow'], bevel=.04, segs=3)
    sn.rotation_euler = (-.12, 0, 0); select_only(sn); bpy.ops.object.transform_apply(rotation=True); sn.location = g(0, 1.36, 0); p.append(sn)
    x = -.95
    while x < .95:
        l = .06 + random.random() * .14
        p.append(cone('RackIcicle', .018, .002, l, g(x, 1.2 - l / 2, .58), M['Ice'], verts=5)); x += .15 + random.random() * .2
def lathe(name, pts, m, seg=24, at=(0, 0, 0), smooth=True):
    """A vessel from a profile [(y, r)] round a vertical axis through `at` (game frame); the profile may turn back down for the inside."""
    x, y, z = at; lo = min(p[0] for p in pts) - .01; hi = max(p[0] for p in pts) + .01
    return turned(name, g(x, y + lo, z), g(x, y + hi, z), [((py - lo) / (hi - lo), r) for py, r in pts], m, seg=seg, smooth=smooth)
def bar(name, pts, r, m, sides=1):
    """Round wrought-iron bar along game-frame points."""
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = sides; cu.use_fill_caps = True
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts): p.co = (*g(*c), 1)
    o = bpy.data.objects.new(name, cu); coll().objects.link(o); o.data.materials.append(m)
    select_only(o); bpy.ops.object.convert(target='MESH'); bpy.ops.object.shade_smooth(); return o
def link(name, at, vertical_plane_x, m, h=.034, w=.022, r=.0055):
    """One oval chain link standing upright, in the x-y plane or turned a quarter."""
    x, y, z = at; pts = []
    for k in range(17):
        a = k / 16 * 2 * math.pi; u, v = math.cos(a) * w / 2, math.sin(a) * h / 2
        pts.append((x + u, y + v, z) if vertical_plane_x else (x, y + v, z + u))
    return bar(name, pts, r, m)
def ears(p, r, y, m, major=.018, minor=.006):
    for s in (1, -1): p.append(torus('Ear', major, minor, g(s * r, y, 0), m, rot=(0, math.pi / 2, 0), seg=10, ring=4))
def cauldron(p):
    """Soup pot hanging from a fireplace crane. Origin = pot centre; the soup disc sits at y -.05..+.04, ladle inside."""
    I, H = M['CastIron'], M['IronHi']
    p.append(lathe('Cauldron', [(-.196, .03), (-.194, .08), (-.182, .135), (-.155, .175), (-.105, .205), (-.04, .219), (.02, .218), (.07, .206), (.1, .193),
                                (.116, .188), (.128, .196), (.138, .205), (.145, .206),
                                (.145, .194), (.133, .184), (.116, .177), (.09, .184), (.04, .204), (-.04, .207), (-.1, .194), (-.15, .165), (-.176, .125), (-.184, .07), (-.186, .02)], I, seg=24))
    p.append(torus('Lip', .2, .007, g(0, .145, 0), H, seg=24, ring=5))
    p.append(torus('Band', .218, .006, g(0, -.02, 0), H, seg=24, ring=4))        # the casting seam round the belly
    for a in range(3):
        c, s = math.cos(a * 2.094 + .5), math.sin(a * 2.094 + .5)
        p.append(turned_g('Foot', (c * .12, -.17, s * .12), (c * .135, -.232, s * .135), .022, I, [(0, 1), (.6, .8), (1, .55)], seg=7))
    ears(p, .205, .1, H)
    # bail handle: ends hook through the ears, arches up to the S-hook
    arc = [(.19, .1, 0), (.235, .1, 0)] + [(.235 * math.cos(a), .1 + .24 * math.sin(a), 0) for a in [k / 14 * math.pi for k in range(1, 14)]] + [(-.235, .1, 0), (-.19, .1, 0)]
    p.append(bar('Bail', arc, .0065, I))
    # S-hook and two links up to the crane arm
    p.append(bar('SHook', [(.012 * math.cos(a), .352 + .012 * math.sin(a), 0) for a in [-math.pi / 2 + k / 8 * 1.6 * math.pi for k in range(9)]] +
                         [(-.012 * math.cos(a), .382 + .012 * math.sin(a), 0) for a in [-math.pi / 2 - k / 8 * 1.6 * math.pi for k in range(9)][::-1]], .0045, I))
    p.append(link('Link', (0, .414, 0), False, I)); p.append(link('Link', (0, .444, 0), True, I)); p.append(link('Link', (0, .474, 0), False, I))
    # the crane: a post pinned to the firebox's right wall, an arm out over the fire and a diagonal brace
    p.append(bar('CranePost', [(.295, -.37, 0), (.295, .56, 0)], .016, I))
    for y in (-.25, .46): p.append(gsoft('Pintle', .295, .325, y - .02, y + .02, -.018, .018, I, bevel=.004, segs=1))
    p.append(bar('CraneArm', [(.295, .5, 0), (.05, .5, 0), (-.02, .5, 0), (-.04, .485, 0), (-.04, .47, 0)], .012, I))
    p.append(bar('CraneBrace', [(.295, .18, 0), (.17, .34, 0), (.07, .5, 0)], .01, I))
    p.append(ico('CraneKnob', .02, g(.295, .565, 0), H, sub=1))
    p.append(bar('Scroll', [(.295, .3, 0)] + [(.23 + .04 * math.cos(a), .38 + .04 * math.sin(a), 0) for a in [k / 10 * 1.6 * math.pi for k in range(11)]], .006, I))
def kettle(p):
    """Red enamel kettle with a cream knob, lid rim and spout lip; spout toward +x. Origin = its foot."""
    E, C, I = M['Enamel'], M['EnamelCream'], M['CastIron']
    prof = [(0, .092), (.004, .112), (.013, .123), (.045, .13), (.09, .128), (.13, .115), (.158, .093), (.176, .07), (.184, .062), (.188, .058), (.188, .053), (.176, .05)]
    p.append(lathe('KettleBody', prof, E, seg=20))
    p.append(torus('Foot', .113, .006, g(0, .006, 0), I, seg=20, ring=4))
    p.append(lathe('KettleLid', [(.178, .066), (.186, .068), (.194, .063), (.208, .047), (.219, .028), (.223, .015), (.224, .001)], E, seg=20))
    p.append(lathe('Knob', [(.222, .012), (.226, .02), (.236, .022), (.245, .016), (.248, .002)], C, seg=10))
    p.append(torus('LidRim', .066, .004, g(0, .184, 0), C, seg=20, ring=4))
    p.append(turned_g('Spout', (.1, .06, 0), (.215, .2, 0), .03, E, [(0, 1.15), (.25, .85), (.6, .62), (.9, .55), (1, .6)], seg=10))
    p.append(turned_g('SpoutLip', (.213, .198, 0), (.224, .211, 0), .019, C, [(0, 1), (1, 1)], seg=10))
    ears(p, .085, .172, I, .014, .005)
    arc = [(.075, .172, 0), (.1, .172, 0)] + [(.1 * math.cos(a), .172 + .14 * math.sin(a), 0) for a in [k / 12 * math.pi for k in range(1, 12)]] + [(-.1, .172, 0), (-.075, .172, 0)]
    p.append(bar('KettleBail', arc, .0045, I))
    p.append(turned_g('Grip', (-.04, .31, 0), (.04, .31, 0), .016, M['WoodDark'],   # dark, so the copper-kettle upgrade (reddish = enamel) leaves it alone
                       [(0, .7), (.15, 1), (.85, 1), (1, .7)], seg=8))
def dutchoven(p):
    """Cast-iron camp oven: three legs, lug ears, a flanged lid with a loop handle, the bail folded back. Origin = its feet."""
    I, H = M['CastIron'], M['IronHi']
    p.append(lathe('OvenPot', [(.03, .1), (.032, .135), (.04, .152), (.1, .158), (.17, .157), (.186, .162), (.192, .164),
                               (.192, .152), (.18, .146), (.05, .144)], I, seg=24))
    for a in range(3):
        c, s = math.cos(a * 2.094 + .3), math.sin(a * 2.094 + .3)
        p.append(turned_g('OvenFoot', (c * .105, .034, s * .105), (c * .11, 0, s * .11), .02, I, [(0, 1), (.7, .85), (1, .75)], seg=7))
    p.append(lathe('OvenLid', [(.188, .171), (.196, .172), (.203, .164), (.212, .12), (.216, .06), (.217, .001)], I, seg=24))
    fl = torus('LidFlange', .158, .009, g(0, .222, 0), H, seg=24, ring=5); fl.scale = (1, 1, 1.7); p.append(fl)
    p.append(torus('LidLoop', .028, .0075, g(0, .236, 0), H, rot=(math.pi / 2, 0, 0), seg=12, ring=4))
    ears(p, .17, .165, H, .016, .006)
    t = math.radians(78)   # the bail lies folded back against the pot
    arc = [(.158, .165, 0), (.188, .165, 0)] + [(.188 * math.cos(a), .165 + .188 * math.sin(a) * math.cos(t), -.188 * math.sin(a) * math.sin(t)) for a in [k / 14 * math.pi for k in range(1, 14)]] + [(-.188, .165, 0), (-.158, .165, 0)]
    p.append(bar('OvenBail', arc, .005, I))
def bakeset(p):
    p.append(cone('MixBowl', .13, .08, .09, g(0, .045, 0), M['Bowl'], verts=14))
    p.append(blob('DoughBall', [{'co': g(0, .1, 0), 'r': .07, 'size': (1.2, .8, 1.2)}], M['Dough'], res=.012, ratio=.45))
    p.append(rod('Pin', g(.1, .03, .2), g(.42, .03, .1), .025, M['WoodLight'], verts=10))
    for s, q in ((.1, .2), (.42, .1)):
        d = Vector((.32, 0, -.1)).normalized() * .07 * (1 if s > .2 else -1)
        p.append(rod('PinHandle', g(s, .03, q), g(s + d.x, .03, q + d.z), .012, M['WoodLight'], verts=6))
    p.append(blob('FlourDust', [{'co': g(.25 + random.random() * .1, .004, .02 + random.random() * .15), 'r': .03} for _ in range(5)], M['Flour'], res=.015, ratio=.4))
def tray_raw(p):
    p.append(gsoft('TrayBase', -.2, .2, 0, .015, -.14, .14, M['Tray'], bevel=.006, segs=1))
    for sx in (-1, 1): p.append(gsoft('TrayLip', sx * .2 - .01, sx * .2 + .01, 0, .03, -.14, .14, M['Tray'], bevel=.004, segs=1))
    for i in range(3):
        for j in range(2): p.append(cone('Raw', .045, .045, .012, g(-.12 + i * .12, .022, -.06 + j * .12), M['Dough'], verts=10))
def cookies(p):
    p.append(cone('Plate', .16, .12, .02, g(0, .01, 0), M['Plate'], verts=16))
    p.append(torus('PlateRim', .155, .01, g(0, .02, 0), M['Plate'], seg=16, ring=3))
    spots = [(0, .03, 0), (-.07, .03, .045), (.075, .03, -.035), (.06, .05, .06), (-.05, .05, -.06), (0, .065, .01)]
    for i, (x, y, z) in enumerate(spots):
        c = cone('Cookie', .045, .043, .014, g(x, y, z), M['Cookie'], verts=12)
        c.rotation_euler = ((random.random() - .5) * .3, (random.random() - .5) * .3, 0); p.append(c)
        if i % 2 == 0:
            for k in range(3): p.append(ico('Chip', .007, g(x + (random.random() - .5) * .05, y + .009, z + (random.random() - .5) * .05), M['Choc'], sub=1))
        else:
            p.append(cone('Icing', .032, .03, .004, g(x, y + .009, z), M['IcingPink' if i == 3 else 'Icing'], verts=10))
for name, fn in [('Item_bed', bed), ('Item_table', table), ('Item_chair', chair), ('Item_shelf', shelf), ('Item_cot', cot), ('Item_bench', bench),
                 ('Item_stove', stove), ('Item_rug', rug), ('Item_woodrack', woodrack), ('Item_dutchoven', dutchoven), ('Item_cauldron', cauldron), ('Item_kettle', kettle), ('Item_bakeset', bakeset),
                 ('Item_tray_raw', tray_raw), ('Item_cookies', cookies)]:
    furniture(name, fn)

if PREVIEW:
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 1400; sc.render.resolution_y = 900
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    def shot(path, loc, target, lens=24):
        cam.location = loc; d = Vector(target) - Vector(loc); cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens
        sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    # furniture spread out in a row for a look
    for i, r in enumerate([x for x in roots if x.name.startswith('Item_')]): r.location = (14 + i * 1.6, 0, 0)
    shot(os.path.join(OUT, 'preview_cabin_out.png'), g(9, 4.5, 15), g(0, 1.6, 0), 28)
    shot(os.path.join(OUT, 'preview_cabin_in.png'), g(2.5, 1.7, 2.2), g(-.5, 1.1, -2.6), 18)
    shot(os.path.join(OUT, 'preview_icicles_porch.png'), g(-3.2, 1.9, 6.6), g(-3.9, 2.35, 5.4), 40)
    shot(os.path.join(OUT, 'preview_icicles_back.png'), g(3.2, 1.6, -5.6), g(4.0, 2.2, -3.8), 40)
    shot(os.path.join(OUT, 'preview_furniture2.png'), (24, -7, 2.4), (24, 0, .5), 30)
    for r in roots: r.location = (0, 0, 0)

bpy.ops.object.select_all(action='DESELECT')
for r in roots:
    r.select_set(True)
    for c in r.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'cabin.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print('CABIN_OK', len(roots))
