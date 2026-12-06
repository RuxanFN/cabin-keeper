"""
The keeper's own car for Godot 2.0: a little mustard 4x4 wagon with a cream roof, wood side rails, chunky snow tyres, a
spare on the back, a roof rack with a strapped crate of firewood and a pair of skis, and snow on the roof and hood.

  blender.exe -b --factory-startup --python build_car.py -- <out_dir> [--preview <preview_dir>]

<out_dir> is normally godot/assets/models; writes keeper_car.glb. Metres, Blender Z up, front toward Blender +Y (Godot -Z).
Guest cars keep Town_car (build_town.py).

Node contract (drive_car.gd):
  WheelFL/FR/BL/BR  pivots at the wheel centres (x +-.80, y +-1.20, z .38; tyre radius .38). The game copies each
                    VehicleWheel3D transform onto them, so they follow suspension, steering and spin.
  DoorL / DoorR     hinge pivots at each front door's front edge (swing outward: Godot rotation.y < 0 for DoorL).
  HeadL/HeadR, TailL/TailR  light markers at the lamp lenses. Lens materials are named Headlight and Taillight.
  Body, Glass, Cabin meshes; the collider in drive_car.tscn follows BODY_PROFILE and the greenhouse below.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

SOLVERS = [i.identifier for i in bpy.types.BooleanModifier.bl_rna.properties['solver'].enum_items]
SOLVER = 'EXACT' if 'EXACT' in SOLVERS else SOLVERS[0]

# ---------------------------------------------------------------- materials
PAINT = mat('CarPaintMustard', 0xD39A2C, .42)
CREAM = mat('CarRoofCream', 0xEFE4C8, .5)
WOOD = mat('CarWood', 0x8A5A36, .7)
WOODL = mat('CarWoodLight', 0xB07A4A, .75)
DARK = mat('CarRubber', 0x2A2826, .85)
UNDER = mat('CarUnder', 0x1C1B1C, .95)
CHROME = mat('CarChrome', 0xC9CCD0, .28)
CHROME.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .6
TIRE = mat('Tire', 0x232226, .92)
STEEL = mat('CarWheelCream', 0xEADFC4, .45)
INT = mat('CarInterior', 0x3B2E28, .9)
LINING = mat('CarLining', 0xCFC3A8, .9)
SEAT = mat('CarSeat', 0x7A4632, .8)
SEAT2 = mat('CarSeatPlaid', 0xA8513C, .85)
LOGEND = mat('LogEnd', 0xD9B27C, .8)
BARK = mat('LogBark', 0x5B4030, .95)
STRAP = mat('CarStrap', 0xB0332A, .8)
SKI = mat('SkiWood', 0x9A6A3E, .6)
SNOW = mat('Snow', 0xEEF2F8, .9)
PLATE = mat('CarPlate', 0xF2E9D0, .6)
HEAD = mat('Headlight', 0xFFF1C4, .15)
TAIL = mat('Taillight', 0xB0221E, .3)
AMBER = mat('Indicator', 0xE38B2C, .3)
GLASS = mat('CarGlass', 0x1E2A33, .05)
b = GLASS.node_tree.nodes.get('Principled BSDF')
b.inputs['Alpha'].default_value = .62
for k, v in (('surface_render_method', 'BLENDED'), ('blend_method', 'BLEND')):
    try: setattr(GLASS, k, v)
    except Exception: pass

# ---------------------------------------------------------------- shapes
def mesh(name, verts, faces, m):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    if m: o.data.materials.append(m)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    return o

def prism(name, pts, x0, x1, m):
    """A YZ polygon (Blender side view) extruded across X from x0 to x1."""
    n = len(pts)
    vs = [(x0, y, z) for (y, z) in pts] + [(x1, y, z) for (y, z) in pts]
    fs = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return mesh(name, vs, fs, m)

def rounded(pts, r, steps=3):
    """Round every corner of a closed 2D polygon (quadratic arcs of radius ~r)."""
    out = []
    P = [Vector(p) for p in pts]
    for i, p in enumerate(P):
        a, c = P[i - 1], P[(i + 1) % len(P)]
        u, w = (a - p), (c - p)
        rr = min(r, u.length * .45, w.length * .45)
        s, e = p + u.normalized() * rr, p + w.normalized() * rr
        for k in range(steps + 1):
            t = k / steps
            out.append(tuple((1 - t) ** 2 * s + 2 * (1 - t) * t * p + t * t * e))
    return out

def frustum(name, zb, zt, hb, ht, ybf, ybr, ytf, ytr, m):
    vs = [(-hb, ybr, zb), (hb, ybr, zb), (hb, ybf, zb), (-hb, ybf, zb), (-ht, ytr, zt), (ht, ytr, zt), (ht, ytf, zt), (-ht, ytf, zt)]
    return mesh(name, vs, [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], m)

def bevel(o, w, seg=3, angle=35):
    mod = o.modifiers.new('bev', 'BEVEL'); mod.width = w; mod.segments = seg
    mod.limit_method = 'ANGLE'; mod.angle_limit = math.radians(angle)
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def boolean(o, cutter, op='DIFFERENCE'):
    mod = o.modifiers.new('bool', 'BOOLEAN'); mod.operation = op; mod.object = cutter; mod.solver = SOLVER
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    for i, s in enumerate(o.data.materials):   # the cutter's empty slot: its faces keep the object's first material
        if s is None: o.data.materials[i] = o.data.materials[0]
    return o

def dup(o, name):
    c = o.copy(); c.data = o.data.copy(); c.name = name; coll().objects.link(c); return c

def kill(*obs):
    for o in obs: bpy.data.objects.remove(o, do_unlink=True)

def join(name, obs):
    obs = [o for o in obs if o and o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name; o.data.name = name
    return o

def smooth_by_angle(o, deg=40):
    select_only(o)
    try: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(deg))
    except Exception: bpy.ops.object.shade_flat()

# ---------------------------------------------------------------- the numbers everything hangs off
WX, WY, WZ, WR, WW = .80, 1.20, .38, .38, .28    # wheel centre (x, y, z), tyre radius and width
ARCH = .47                                         # wheel arch radius
HW = .86                                           # body half width
BELT = 1.0                                         # beltline: top of the lower body, bottom of the greenhouse
TOP = 1.50                                         # roof
# side view of the lower body (y, z), going round: short rounded overhangs, a sloping hood
BODY_PROFILE = [(-1.80, .32), (1.78, .32), (1.86, .42), (1.89, .64), (1.84, .82), (1.68, .91), (1.10, .97), (.50, BELT),
                (-1.70, BELT), (-1.83, .96), (-1.88, .80), (-1.86, .45)]
# greenhouse: bottom (half width, front y, rear y) at BELT, top at TOP
GB = (.78, .50, -1.70)
GT = (.66, -.02, -1.62)
def g_front(z): return GB[1] + (z - BELT) / (TOP - BELT) * (GT[1] - GB[1])
def g_rear(z): return GB[2] + (z - BELT) / (TOP - BELT) * (GT[2] - GB[2])
def g_side(z): return GB[0] + (z - BELT) / (TOP - BELT) * (GT[0] - GB[0])
DOOR = (.44, -.40, .40)          # front door: front edge y, rear edge y, bottom z (top is the beltline)

root = empty('Keeper_car', (0, 0, 0))
parts, glass, cabin, rack, snow = [], [], [], [], []

# ---------------------------------------------------------------- lower body
body = prism('BodyShell', BODY_PROFILE, -HW, HW, PAINT)
bevel(body, .11, seg=4, angle=30)
for sy in (1, -1):   # wheel wells: only as deep as the tyre, so there is no tunnel through the car
    for sx in (1, -1):
        c = cone('Well', ARCH, ARCH, .46, (sx * (HW - .2 + .23), sy * WY, WZ), None, verts=28, rot=(0, math.pi / 2, 0))
        boolean(body, c); kill(c)

# doors: a slab of the body's side becomes the door, and the body keeps a dark recess behind it
def door_slabs(side):
    x0, x1 = (-1.2, -.755) if side < 0 else (.755, 1.2)
    big = box('DoorCut', (x1 - x0, DOOR[0] - DOOR[1], 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + .6), None)
    gap = .009
    small = box('DoorKeep', (x1 - x0, DOOR[0] - DOOR[1] - 2 * gap, 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + gap + .6), None)
    return big, small

# trims that cross the doors are split with them
trims = []
for s in (-1, 1):
    x = s * (HW + .012)
    trims.append(box('RailTop', (.03, 1.78, .055), (x, -.02, .855), WOOD, bevel=.01))
    trims.append(box('RailLow', (.03, 1.40, .05), (x, -.02, .515), WOOD, bevel=.01))
    for y in (.70, .30, -.28, -.66):
        trims.append(box('Batten', (.026, .05, .30), (x, y, .685), WOOD, bevel=.008))
    for (y0, y1) in ((.70, .30), (-.28, -.66)):
        trims.append(box('Panel', (.012, abs(y0 - y1) - .05, .29), (s * (HW + .004), (y0 + y1) / 2, .685), WOODL))

doors = {}
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    big, small = door_slabs(side)
    hinge = empty(nm, (side * HW, DOOR[0], .70), root)
    pieces = []
    d = dup(body, nm + 'Skin'); boolean(d, small, 'INTERSECT'); pieces.append(d)
    for t in list(trims):
        if t.location.x * side > 0 and t.location.y - t.dimensions.y / 2 < DOOR[0] and t.location.y + t.dimensions.y / 2 > DOOR[1]:
            td = dup(t, t.name + 'D'); boolean(td, small, 'INTERSECT')
            boolean(t, big)
            if len(td.data.polygons): pieces.append(td)
            else: kill(td)
    boolean(body, big)
    kill(big, small)
    dd = join(nm + 'Panel', pieces)
    paint(dd, [(INT, lambda c, n, s=side: n.x * s < -.7)])
    # handle and the door's own window pane (it swings with the door)
    hd = box('Handle', (.03, .13, .028), (side * (HW + .03), DOOR[1] + .14, .84), CHROME, bevel=.008)
    parent_keep(dd, hinge); parent_keep(hd, hinge)
    doors[nm] = hinge

def paint_body(o):
    def well(c, n):
        return abs(n.x) < .7 and abs(c.x) < HW + .02 and min((Vector((0, c.y, c.z)) - Vector((0, sy * WY, WZ))).length for sy in (1, -1)) < ARCH + .03
    def recess(c, n):
        return abs(c.x) < HW - .06 and DOOR[1] - .02 < c.y < DOOR[0] + .02 and DOOR[2] - .02 < c.z < BELT - .005
    def floor(c, n):
        return n.z > .9 and c.z > BELT - .02 and GB[2] + .03 < c.y < GB[1] - .03
    paint(o, [(UNDER, lambda c, n: n.z < -.9 or well(c, n)), (INT, lambda c, n: recess(c, n) or floor(c, n))])
paint_body(body)
smooth_by_angle(body, 35)
parts += [body] + trims

# fender flares: chunky dark arcs round each wheel, standing proud of the side
def flare(sx, sy):
    vs, fs = [], []
    a0, a1, n = math.radians(-12), math.radians(192), 18
    x_in, x_out = sx * (HW - .03), sx * (HW + .10)
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        for (r, x) in ((ARCH - .005, x_in), (ARCH - .005, x_out), (ARCH + .075, x_out), (ARCH + .075, x_in)):
            vs.append((x, sy * WY + math.cos(a) * r, WZ + math.sin(a) * r))
    for i in range(n):
        for k in range(4):
            fs.append((i * 4 + k, i * 4 + (k + 1) % 4, (i + 1) * 4 + (k + 1) % 4, (i + 1) * 4 + k))
    fs.append((0, 1, 2, 3)); fs.append(tuple(n * 4 + k for k in (3, 2, 1, 0)))
    o = mesh('Flare', vs, fs, DARK)
    return bevel(o, .012, seg=1, angle=40)
for sx in (-1, 1):
    for sy in (-1, 1):
        parts.append(flare(sx, sy))
        # mud flap behind each wheel
        parts.append(box('MudFlap', (.24, .022, .26), (sx * WX, sy * WY - .52, .27), DARK, bevel=.01))
        parts.append(box('FlapPlate', (.12, .006, .05), (sx * WX, sy * WY - .535, .31), CHROME))
# running boards under the doors
for sx in (-1, 1):
    parts.append(box('Step', (.16, 1.25, .045), (sx * (HW - .02), 0, .33), DARK, bevel=.012))

# ---------------------------------------------------------------- greenhouse: a hollow shell with window openings
outer = frustum('Greenhouse', BELT - .01, TOP, GB[0], GT[0], GB[1], GB[2], GT[1], GT[2], CREAM)
bevel(outer, .06, seg=3, angle=30)
t = .045
inner = frustum('GHin', BELT - .3, TOP - t,
                g_side(BELT - .3) - t, GT[0] - t - .2 * t / .5 * 0, g_front(BELT - .3) - t * 1.3, g_rear(BELT - .3) + t,
                g_front(TOP - t) - t * 1.3, g_rear(TOP - t) + t, None)
boolean(outer, inner); kill(inner)
Z0, Z1 = 1.075, 1.425
side_windows = [
    [(g_front(Z0) - .13, Z0), (g_front(Z1) - .13, Z1), (DOOR[1] + .03, Z1), (DOOR[1] + .03, Z0)],          # front door
    [(DOOR[1] - .07, Z0), (DOOR[1] - .07, Z1), (-1.08, Z1), (-1.08, Z0)],                                # rear door window
    [(-1.17, Z0), (-1.17, Z1), (g_rear(Z1) + .11, Z1), (g_rear(Z0) + .11, Z0)],                         # rear quarter
]
for w in side_windows:
    c = prism('WinCut', rounded(w, .05), -1.2, 1.2, None)
    boolean(outer, c); kill(c)
ws = [(g_front(Z0) + .25, Z0 - .01), (g_front(Z0) - .25, Z0 - .01), (g_front(Z1 + .02) - .25, Z1 + .02), (g_front(Z1 + .02) + .25, Z1 + .02)]
c = prism('WsCut', ws, -.62, .62, None); boolean(outer, c); kill(c)
rw = [(g_rear(Z0) + .25, Z0), (g_rear(Z0) - .25, Z0), (g_rear(Z1) - .25, Z1), (g_rear(Z1) + .25, Z1)]
c = prism('RwCut', rw, -.58, .58, None); boolean(outer, c); kill(c)
CC = Vector((0, -.6, 1.2))
paint(outer, [(LINING, lambda c, n: n.dot(c - CC) < 0 and n.z > -.5), (INT, lambda c, n: n.z < -.9)])
smooth_by_angle(outer, 35)
parts.append(outer)

# glass panes sit in the middle of the shell wall
def side_pane(poly, sx, name):
    pts = rounded(poly, .05)
    vs = [(sx * (g_side(z) - t * .5), y, z) for (y, z) in pts]
    return mesh(name, vs, [tuple(range(len(vs)))], GLASS)
door_panes = {}
for sx in (-1, 1):
    for i, w in enumerate(side_windows):
        p = side_pane(w, sx, 'SidePane')
        if i == 0: door_panes[sx] = p
        else: glass.append(p)
def front_pane(x0, x1, z0, z1, f, inset, name):
    vs = [(x0, f(z0) + inset, z0), (x1, f(z0) + inset, z0), (x1, f(z1) + inset, z1), (x0, f(z1) + inset, z1)]
    return mesh(name, vs, [(0, 1, 2, 3)], GLASS)
glass.append(front_pane(-.64, .64, Z0 - .02, Z1 + .03, g_front, -.03, 'Windshield'))
glass.append(front_pane(-.6, .6, Z0, Z1, g_rear, .025, 'RearGlass'))
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    parent_keep(door_panes[sx], doors[nm])
# wipers resting at the windshield's foot, and a little mirror each side
for x in (-.32, .2):
    parts.append(box('Wiper', (.42, .016, .014), (x, g_front(Z0) + .03, Z0 - .03), DARK, rot=(0, 0, .12)))
for sx in (-1, 1):
    parts.append(turned('MirrorStalk', (sx * .78, .56, 1.0), (sx * .93, .52, 1.08), [(0, .014), (1, .012)], CHROME, seg=6))
    m = ico('Mirror', .07, (sx * .95, .52, 1.10), PAINT, scale=(1.0, .45, .75), sub=2); parts.append(m)
    parts.append(ico('MirrorGlass', .055, (sx * .95, .49, 1.10), CHROME, scale=(1, .2, .7), sub=1))
    # rain gutter along the roof edge
    parts.append(box('Gutter', (.025, 1.58, .022), (sx * (GT[0] + .025), (GT[1] + GT[2]) / 2, TOP - .055), CHROME))

# ---------------------------------------------------------------- nose and tail
FRONT_Y, REAR_Y = 1.89, -1.88
for sx in (-1, 1):
    # round headlights in little paint pods, with a chrome ring
    parts.append(turned('LampPod', (sx * .56, 1.74, .71), (sx * .56, 1.93, .71), [(0, .15), (.7, .15), (1, .14)], PAINT, seg=16))
    parts.append(torus('LampRing', .128, .016, (sx * .56, 1.93, .71), CHROME, rot=(math.pi / 2, 0, 0), seg=16, ring=5))
    lens = ico('HeadLens', .125, (sx * .56, 1.915, .71), HEAD, scale=(1, .35, 1), sub=2); parts.append(lens)
    empty('Head' + ('L' if sx < 0 else 'R'), (sx * .56, 1.96, .71), root)
    parts.append(ico('Indicator', .045, (sx * .66, 1.87, .5), AMBER, scale=(1, .5, 1), sub=1))
    # round tail lamps
    parts.append(turned('TailPod', (sx * .66, -1.80, .80), (sx * .66, -1.93, .80), [(0, .095), (1, .085)], PAINT, seg=14))
    parts.append(ico('TailLens', .075, (sx * .66, -1.93, .80), TAIL, scale=(1, .35, 1), sub=1))
    empty('Tail' + ('L' if sx < 0 else 'R'), (sx * .66, -1.97, .80), root)
# grille: an oval chrome frame with vertical slats
gr = [(-.34, .50), (.34, .50), (.34, .80), (-.34, .80)]
parts.append(prism('GrilleBack', [(1.80, .52), (1.91, .52), (1.91, .79), (1.80, .79)], -.33, .33, DARK))
gf = rounded([(x, z) for (x, z) in gr], .1, 3)
fr = []
for (x, z) in gf: fr.append(Vector((x, 1.915, z)))
for i in range(len(fr)):
    a, c = fr[i], fr[(i + 1) % len(fr)]
    parts.append(turned('GrilleRim', tuple(a), tuple(c), [(0, .018), (1, .018)], CHROME, seg=5, smooth=False))
for k in range(-4, 5):
    parts.append(box('Slat', (.018, .03, .26), (k * .07, 1.905, .65), CHROME))
# bumpers: a chrome bar on rubber-capped brackets, with overriders
for y, d in ((FRONT_Y + .06, 1), (REAR_Y - .06, -1)):
    parts.append(turned('Bumper', (-.84, y, .40), (.84, y, .40), [(0, .035), (.04, .052), (.96, .052), (1, .035)], CHROME, seg=10))
    for sx in (-1, 1):
        parts.append(box('BumperBracket', (.08, .14, .06), (sx * .55, y - d * .08, .40), DARK))
        parts.append(ico('Overrider', .06, (sx * .34, y + d * .045, .42), DARK, scale=(.8, .9, 1.25), sub=2))
parts.append(box('PlateF', (.42, .015, .12), (0, FRONT_Y + .135, .40), PLATE, bevel=.01))
parts.append(box('PlateR', (.42, .015, .12), (0, REAR_Y - .135, .40), PLATE, bevel=.01))

# spare wheel on the tailgate with a cream cover and a wooden star
SP = (0, REAR_Y - .13, .67)
parts.append(turned('SpareTyre', (0, REAR_Y + .02, SP[2]), (0, REAR_Y - .22, SP[2]),
                    [(0, .2), (.06, .3), (.18, .33), (.82, .33), (.94, .3), (1, .2)], TIRE, seg=20))
parts.append(turned('SpareCover', (0, REAR_Y - .21, SP[2]), (0, REAR_Y - .245, SP[2]), [(0, .31), (.6, .29), (1, .2)], CREAM, seg=20))
parts.append(turned('SpareHub', (0, REAR_Y - .24, SP[2]), (0, REAR_Y - .27, SP[2]), [(0, .07), (1, .05)], WOOD, seg=10))
parts.append(box('SpareMount', (.12, .14, .12), (0, REAR_Y - .03, SP[2]), DARK))
# tailgate seam and handle
parts.append(box('GateHandle', (.16, .03, .025), (0, REAR_Y - .02, .9), CHROME, bevel=.008))
parts.append(box('FuelCap', (.012, .09, .09), (HW + .006, -1.45, .80), CHROME))

# ---------------------------------------------------------------- inside: seats, wheel, dash (seen through the glass)
DRV = -.36
cabin.append(plump('Dash', (1.42, .26, .12), (0, g_front(BELT) - .12, BELT + .05), INT, crown=.01, bevel=.03, cuts=2))
cabin.append(turned('Gauge', (DRV, g_front(BELT) - .23, 1.07), (DRV, g_front(BELT) - .25, 1.08), [(0, .05), (1, .05)], CREAM, seg=12))
cabin.append(turned('Column', (DRV, g_front(BELT) - .18, 1.05), (DRV, .12, 1.14), [(0, .025), (1, .02)], DARK, seg=8))
cabin.append(torus('SteeringWheel', .15, .017, (DRV, .10, 1.16), DARK, rot=(math.radians(-62), 0, 0), seg=18, ring=6))
cabin.append(box('Spoke', (.28, .02, .015), (DRV, .10, 1.16), DARK, rot=(math.radians(-62), 0, 0)))
for x in (DRV, -DRV):
    cabin.append(plump('SeatBack', (.46, .12, .30), (x, -.42, 1.13), SEAT, crown=.025, bevel=.03, rot=(math.radians(-10), 0, 0), cuts=2))
    cabin.append(plump('Headrest', (.26, .09, .11), (x, -.46, 1.35), SEAT, crown=.015, bevel=.025, cuts=2))
    cabin.append(plump('SeatBase', (.46, .40, .06), (x, -.22, BELT + .025), SEAT, crown=.02, bevel=.025, cuts=2))
cabin.append(plump('RearBench', (1.30, .13, .27), (0, -1.22, 1.12), SEAT2, crown=.025, bevel=.03, rot=(math.radians(-8), 0, 0), cuts=2))
cabin.append(plump('RearBase', (1.30, .40, .06), (0, -1.0, BELT + .025), SEAT2, crown=.02, bevel=.025, cuts=2))
cabin.append(plump('Blanket', (.5, .36, .05), (.28, -1.0, BELT + .07), mat('CarBlanket', 0x3E6B55, .9), crown=.03, bevel=.02, rot=(0, 0, .25), cuts=2))
cabin.append(box('Mirror', (.2, .03, .05), (0, g_front(1.42) - .06, 1.40), DARK))

# ---------------------------------------------------------------- roof rack with a crate of firewood and two skis
RZ = TOP + .075
for sx in (-1, 1):
    parts.append(turned('RackRail', (sx * .58, .02, RZ), (sx * .58, -1.56, RZ), [(0, .018), (1, .018)], DARK, seg=6))
    for y in (-.02, -1.52):
        parts.append(turned('RackFoot', (sx * .6, y, TOP - .03), (sx * .58, y, RZ), [(0, .035), (1, .02)], DARK, seg=6))
for y in (-.18, -.80, -1.40):
    parts.append(turned('RackBar', (-.58, y, RZ), (.58, y, RZ), [(0, .016), (1, .016)], DARK, seg=6))
# the crate: slatted sides on corner posts, real logs inside
CX, CY, CW, CL, CH = -.12, -.52, .66, .58, .26
cz = RZ + .025
rack.append(box('CrateFloor', (CW, CL, .03), (CX, CY, cz), WOOD))
for sx in (-1, 1):
    for sy in (-1, 1):
        rack.append(box('CratePost', (.045, .045, CH), (CX + sx * (CW / 2 - .02), CY + sy * (CL / 2 - .02), cz + CH / 2), WOOD, bevel=.006))
for k in range(3):
    z = cz + .05 + k * .085
    for sx in (-1, 1):
        rack.append(box('CrateSlat', (.022, CL - .02, .06), (CX + sx * (CW / 2 - .005), CY, z), WOODL, bevel=.005))
    for sy in (-1, 1):
        rack.append(box('CrateSlat', (CW - .02, .022, .06), (CX, CY + sy * (CL / 2 - .005), z), WOODL, bevel=.005))
logs = [(-.18, .00, .06, .065), (.0, .02, .06, .07), (.17, -.01, .06, .062), (-.09, .0, .17, .062), (.09, .01, .17, .066),
        (.0, -.02, .27, .06)]
for (lx, ly, lz, r) in logs:
    a = (CX + lx, CY - CL / 2 + .04, cz + lz + .02)
    bb = (CX + lx, CY + CL / 2 - .04 + ly, cz + lz + .02)
    rack.append(turned('Log', a, bb, [(0, r), (.5, r * 1.04), (1, r)], BARK, seg=7, smooth=False))
    for e in (a, bb):
        rack.append(turned('LogEnd', (e[0], e[1] - .004, e[2]), (e[0], e[1] + .004, e[2]), [(0, r * .9), (1, r * .9)], LOGEND, seg=7, smooth=False))
# two straps over the crate, down to the rack rails
for y in (CY - .14, CY + .14):
    top = cz + CH + .02
    rack.append(box('Strap', (CW + .04, .05, .012), (CX, y, top), STRAP))
    for sx in (-1, 1):
        xx = CX + sx * (CW / 2 + .02)
        rack.append(box('Strap', (.012, .05, top - RZ), (xx, y, (top + RZ) / 2), STRAP))
    rack.append(box('Buckle', (.05, .06, .02), (CX + CW / 2 - .08, y, top + .008), CHROME))
# skis beside the crate with curled tips (bend)
for x in (.36, .47):
    s = box('Ski', (.075, 1.62, .025), (x, -.72, RZ + .045), SKI)
    select_only(s); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.subdivide(number_cuts=14); bpy.ops.object.mode_set(mode='OBJECT')
    def curl(co, y0=.81 - .22):   # local coords: the box's own centre is at its origin
        if co.y > y0:
            d = co.y - y0; co.z += d * d * 1.6
        return co
    bend(s, curl)
    rack.append(s)
    rack.append(box('SkiBinding', (.08, .14, .04), (x, -.80, RZ + .075), DARK))
    rack.append(box('SkiStrap', (.13, .035, .012), (x, -.40, RZ + .065), STRAP))

# ---------------------------------------------------------------- snow: roof (round the crate), hood, flares, bumper
snow.append(blob('RoofSnow', [{'co': (a, y, TOP - .01), 'r': r, 'size': sz} for (a, y, r, sz) in (
    (-.25, -1.20, .2, (2.0, 1.6, .45)), (.2, -1.28, .2, (1.8, 1.5, .4)), (-.1, -1.45, .14, (2.2, 1.0, .4)),
    (-.32, -.12, .13, (1.6, 1.1, .4)), (.05, -.08, .12, (1.8, 1.0, .4)), (.42, -.2, .1, (1.4, 1.8, .4)))], SNOW, res=.045, ratio=.35))
snow.append(blob('HoodSnow', [{'co': (a, y, z), 'r': r, 'size': sz} for (a, y, z, r, sz) in (
    (-.28, 1.30, .94, .19, (2.0, 2.0, .35)), (.26, 1.36, .93, .17, (2.0, 1.8, .35)), (0, 1.0, .965, .14, (2.6, 1.2, .3)))], SNOW, res=.045, ratio=.35))
snow.append(blob('CrateSnow', [{'co': (CX + a, CY + y, cz + .32), 'r': .1, 'size': (2.2, 1.6, .5)} for (a, y) in ((-.1, -.05), (.12, .08))], SNOW, res=.035, ratio=.4))
for sx in (-1, 1):
    for sy in (-1, 1):
        snow.append(blob('FlareSnow', [{'co': (sx * (HW + .04), sy * WY + k * .14, WZ + ARCH + .07 - abs(k) * .025), 'r': .05, 'size': (1.6, 1.8, .6)} for k in (-1, 0, 1)], SNOW, res=.018, ratio=.5))
snow.append(blob('BumperSnow', [{'co': (a, REAR_Y - .06, .47), 'r': .05, 'size': (2.6, 1.4, .6)} for a in (-.5, .55)], SNOW, res=.02, ratio=.5))

# ---------------------------------------------------------------- wheels: chunky snow tyres with tread blocks, cream steelies
def make_wheel(name, sx, sy):
    piv = empty(name, (sx * WX, sy * WY, WZ), root)
    cx, cy, cz_ = sx * WX, sy * WY, WZ
    ps = []
    a, bb = (cx - WW / 2, cy, cz_), (cx + WW / 2, cy, cz_)
    ps.append(turned(name + 'Tyre', a, bb, [(0, .24), (.04, .31), (.12, .355), (.88, .355), (.96, .31), (1, .24)], TIRE, seg=24))
    n = 18
    for k in range(n):
        for row in (-1, 1):
            ang = (k + (.5 if row > 0 else 0)) / n * 2 * math.pi
            r = .355 + .012
            blk = box('Tread', (.105, .085, .034), (cx + row * .065, cy + math.cos(ang) * r, cz_ + math.sin(ang) * r), TIRE, rot=(ang - math.pi / 2, 0, 0))
            ps.append(blk)
    # the steel wheel on the outer face, a little recessed, with a domed cap and five nuts
    o = sx * 1
    ps.append(turned(name + 'Rim', (cx + o * (WW / 2 - .02), cy, cz_), (cx + o * (WW / 2 + .012), cy, cz_), [(0, .225), (.6, .22), (1, .2)], STEEL, seg=20))
    ps.append(turned(name + 'Cap', (cx + o * (WW / 2 + .01), cy, cz_), (cx + o * (WW / 2 + .045), cy, cz_), [(0, .085), (.5, .075), (1, .035)], CHROME, seg=12))
    for k in range(5):
        ang = k / 5 * 2 * math.pi
        ps.append(cone('Nut', .016, .013, .03, (cx + o * (WW / 2 + .02), cy + math.cos(ang) * .12, cz_ + math.sin(ang) * .12), DARK, verts=6, rot=(0, math.pi / 2, 0)))
    for k in range(6):   # vent holes painted dark on the rim face
        ang = (k + .5) / 6 * 2 * math.pi
        ps.append(cone('Vent', .028, .028, .012, (cx + o * (WW / 2 + .01), cy + math.cos(ang) * .165, cz_ + math.sin(ang) * .165), DARK, verts=8, rot=(0, math.pi / 2, 0)))
    w = join(name + 'Mesh', ps)
    parent_keep(w, piv)
for nm, sx, sy in (('WheelFL', -1, 1), ('WheelFR', 1, 1), ('WheelBL', -1, -1), ('WheelBR', 1, -1)):
    make_wheel(nm, sx, sy)

# ---------------------------------------------------------------- join into a few meshes and export
B = join('Body', parts); smooth_by_angle(B, 35)
G = join('Glass', glass)
C = join('Cabin', cabin + rack)
S = join('Snow', snow); select_only(S); bpy.ops.object.shade_flat()
for o in (B, G, C, S): parent_keep(o, root)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True; shd.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 640, 480
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.55, 0.6, 0.68)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    cam.data.lens = 50
    ground = box('PreviewGround', (12, 12, .02), (0, 0, -.01), SNOW)
    views = {'front34': (4.6, 6.0, 2.4), 'side': (-7.4, 0, 1.3), 'rear34': (-4.6, -6.0, 2.6), 'top': (3.2, -2.4, 6.5),
             'wheel': (-2.4, 2.9, .8), 'door': (-3.2, .2, 2.0)}
    targets = {'wheel': (-.8, 1.2, .45), 'door': (-.4, -.2, 1.0)}
    for k, loc in views.items():
        cam.location = loc
        tg = Vector(targets.get(k, (0, 0, .85)))
        cam.rotation_euler = (tg - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        if k == 'door': doors['DoorL'].rotation_euler = (0, 0, -1.0)
        sc.render.filepath = os.path.join(PREVIEW, 'car_' + k + '.png'); bpy.ops.render.render(write_still=True)
        doors['DoorL'].rotation_euler = (0, 0, 0)
    kill(ground)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for c in root.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'keeper_car.glb'), export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_cameras=False, export_lights=False)
tris = sum(len(o.data.loop_triangles) if (o.data.calc_loop_triangles() or True) else 0 for o in root.children_recursive if o.type == 'MESH')
print('CAR_OK tris', tris, {o.name: len(o.data.loop_triangles) for o in root.children_recursive if o.type == 'MESH'})
