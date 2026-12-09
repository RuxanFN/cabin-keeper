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
  Hood              hinge pivot at the cowl (rear edge of the hood); opens with +X rotation (Godot rotation.x > 0).
  WiperL/WiperR/WiperRear  wiper pivots: local Z (Godot Y) is the glass's normal, the blade lies along local +X.
  Windshield, RearGlass    their own meshes with UVs (u across, v up) for the snow on the glass.
  Cargo             the firewood crate's pivot (so it can rock); CargoSlot where loaded supply crates sit.
  PlateTextF/PlateTextR    the faces of the number plates, where the car's name goes.
  SteerWheel, NeedleSpeed, NeedleFuel, DriverEye, and the GaugeFace / RadioDial / DomeLens materials: car_cabin.py.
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
BAYM = mat('CarBay', 0x4A4541, .8)     # engine bay and hood underside: dark grey paint, not a black hole when the hood is up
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
parts, glass, cabin, rack, snow, crate = [], [], [], [], [], []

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

# hood: the top of the nose lifts on a hinge at the cowl (Hood pivot, opens with +X rotation). Under it a dark engine bay
# with a little inline four (car_engine.py), so lifting it to check on things has something to look at.
HOOD = (.775, .58, 1.80, .87)    # half width, rear (hinge) y, front y, cut height
gap = .008
hood_big = box('HoodCut', (2 * HOOD[0], HOOD[2] - HOOD[1], .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + .25), None)
hood_small = box('HoodKeep', (2 * (HOOD[0] - gap), HOOD[2] - HOOD[1] - 2 * gap, .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + gap + .25), None)
hood_skin = dup(body, 'HoodPanel'); boolean(hood_skin, hood_small, 'INTERSECT')
boolean(body, hood_big); kill(hood_big, hood_small)
BAY = (.62, .70, 1.66, .56)      # the engine bay well: half width, rear y, front y, floor z
well = box('BayCut', (2 * BAY[0], BAY[2] - BAY[1], HOOD[3] - BAY[3] + .02), (0, (BAY[1] + BAY[2]) / 2, (HOOD[3] + BAY[3]) / 2 + .01), None)
boolean(body, well); kill(well)
def bay_paint(): paint(body, [(BAYM, lambda c, n: abs(c.x) < HOOD[0] + .01 and HOOD[1] - .01 < c.y < HOOD[2] + .01 and c.z < HOOD[3] + .01 and c.z > BAY[3] - .01)])
bay_paint()
paint(hood_skin, [(BAYM, lambda c, n: n.z < -.5)])
hood = empty('Hood', (0, HOOD[1], 1.0), root)
parent_keep(hood_skin, hood)
exec(open(os.path.join(HERE, 'car_engine.py'), encoding='utf8').read())   # eng: the engine bay's parts
parts += [body] + trims + eng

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
    [(g_front(Z0) - .13, Z0), (g_front(Z1) - .13, Z1), (DOOR[1] + .06, Z1), (DOOR[1] + .06, Z0)],          # front door (its frame swings with it)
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
# the front doors' window frames: the slice of the shell over each door (front edge along the A-pillar, top just under
# the rain gutter) is cut off and hinged with the door, the same way door_slabs cuts the lower door from the body
GH_ZT = TOP - .065
def gh_front(z): return g_front(z) - .07
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    x0, x1 = (-1.2, -.56) if side < 0 else (.56, 1.2)
    zb, gap = BELT - .03, .009
    big = prism('FrameCut', [(DOOR[1], zb), (gh_front(zb), zb), (gh_front(GH_ZT), GH_ZT), (DOOR[1], GH_ZT)], x0, x1, None)
    small = prism('FrameKeep', [(DOOR[1] + gap, zb), (gh_front(zb) - gap * 1.4, zb), (gh_front(GH_ZT - gap) - gap * 1.4, GH_ZT - gap),
                                (DOOR[1] + gap, GH_ZT - gap)], x0, x1, None)
    fr = dup(outer, nm + 'Frame'); boolean(fr, small, 'INTERSECT')
    boolean(outer, big)
    kill(big, small)
    smooth_by_angle(fr, 35)
    parent_keep(fr, doors[nm])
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
# the windscreen and the rear glass stay their own meshes with a UV (u across, v up), so the game can let snow
# settle on them and the wipers clear it
def pane_uv(o, x0, x1, z0, z1):
    me = o.data; uv = me.uv_layers.new(name='UVMap')
    for p in me.polygons:
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = ((co.x - x0) / (x1 - x0), (co.z - z0) / (z1 - z0))
    return o
WSH = pane_uv(front_pane(-.64, .64, Z0 - .02, Z1 + .03, g_front, -.03, 'Windshield'), -.64, .64, Z0 - .02, Z1 + .03)
RGL = pane_uv(front_pane(-.6, .6, Z0, Z1, g_rear, .025, 'RearGlass'), -.6, .6, Z0, Z1)
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    parent_keep(door_panes[sx], doors[nm])
# wipers: WiperL/WiperR at the windscreen's foot and WiperRear on the rear glass. Each pivot's local Z is the glass's
# outward normal and the blade lies along local +X, so the game sweeps a wiper by turning its pivot about local Z
# (Godot local Y): the front ones go negative (up the glass), the rear one positive.
WIPER_BLACK = mat('WiperMetal', 0x1C1C1E, .38)
WIPER_BLACK.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .45
def wiper(name, at, tilt, length, d, r0=.012):
    """A wiper on its pivot, built in the pivot's own frame (local Z out of the glass, the blade along +X), so turning the
    pivot about local Z sweeps it flat over the pane and nothing ever dips into the glass. `d` is how far the pivot stands
    off the glass: the rubber rests on it. Hub with a nut cap, a hinged spring head, a thin arm sloping down to a hook,
    and a claw-yoke blade (main bridge, two secondary yokes, a steel backing strip, the rubber squeegee). The rubber runs
    from `r0` out from the pivot to `r0 + length` (car_parts.gd's reach for that glass)."""
    piv = empty(name, at, root)
    piv.rotation_euler = (tilt, 0, 0)
    L = length
    g = -d                                     # the glass, in the pivot's frame
    xc = r0 + L * .5                           # the blade's middle, where the arm hooks on
    ps = [turned('WiperHub', (0, 0, g + .004), (0, 0, .014), [(0, .019), (.6, .016), (1, .013)], WIPER_BLACK, seg=14),
          turned('WiperNut', (0, 0, .013), (0, 0, .021), [(0, .008), (1, .006)], CHROME, seg=6, smooth=False),
          box('WiperHead', (L * .2, .017, .011), (L * .1, 0, .011), WIPER_BLACK, bevel=.003),
          turned('WiperHinge', (L * .2 - .006, -.011, .011), (L * .2 - .006, .011, .011), [(0, .0055), (1, .0055)], WIPER_BLACK, seg=8)]
    a0, a1 = Vector((L * .2 - .004, 0, .01)), Vector((xc, 0, g + .027))
    ps.append(turned('WiperArm', tuple(a0), tuple(a1), [(0, .0055), (.5, .0048), (1, .0042)], WIPER_BLACK, seg=6))
    ps.append(box('WiperHook', (.022, .008, .01), (xc, 0, g + .023), WIPER_BLACK, bevel=.002))
    z_back, z_main, z_sec = g + .0065, g + .019, g + .013
    ps.append(box('WiperRubber', (L, .0035, .006), (xc, 0, g + .003), DARK))             # its lip touches the glass
    ps.append(box('WiperSpine', (L - .006, .008, .0025), (xc, 0, z_back), WIPER_BLACK))
    ps.append(box('WiperBridge', (L * .5, .009, .004), (xc, 0, z_main), WIPER_BLACK, bevel=.0012))
    for sx in (-1, 1):
        ps.append(box('WiperLeg', (.006, .009, z_main - z_sec), (xc + sx * L * .25, 0, (z_main + z_sec) / 2), WIPER_BLACK))
        yc = xc + sx * L * .25
        ps.append(box('WiperYoke', (L * .25, .008, .0035), (yc, 0, z_sec), WIPER_BLACK, bevel=.001))
        for k in (-1, 1):   # each yoke's claws grip the spine at its ends
            ps.append(box('WiperClaw', (.007, .010, z_sec - z_back), (yc + k * L * .12, 0, (z_sec + z_back) / 2), WIPER_BLACK))
    for o in ps:
        o.parent = piv
    j = join(name + 'Mesh', ps)
    return piv
FT = -math.atan2(TOP - BELT, GB[1] - GT[1])       # tilt about X that puts local Z on the windscreen's outward normal
RT = math.atan2(TOP - BELT, GT[2] - GB[2])        # ...and on the rear glass's
def off_glass(dy, slope):   # how far a point dy (along Y) off a pane that leans `slope` (dy/dz) stands from it
    return abs(dy) / math.sqrt(1 + slope * slope)
FS = (GT[1] - GB[1]) / (TOP - BELT)
# tandem pair, both parked pointing to the passenger side and sweeping 105 degrees (car_parts.gd FRONT_SPAN): the
# driver's blade (pivot .17 m in from the pane's left edge, left of the wheel) clears straight ahead of the wheel and ends leaning over to
# the pillar, the other (.598 m on) clears the middle and the passenger side; the first blade parks just short of the
# second hub. Reach .08-.48: upright, the tip stays 1.8 cm under the top of the glass; parked, the other tip stops 1.2 cm
# short of the right pillar's inner wall (x .62), and at the top of the stroke the driver's tip 2.6 cm short of the left one
for nm, x in (('WiperL', -.47), ('WiperR', .128)):
    zf = Z0 + .035
    wiper(nm, (x, g_front(zf) + .012, zf), FT, .40, off_glass(.012 + .03, FS), r0=.08)   # the pane is .03 in from the frame
zr = Z0 + .02
wiper('WiperRear', (0, g_rear(zr) - .012, zr), RT, .36, off_glass(.012 + .025, (GT[2] - GB[2]) / (TOP - BELT)))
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
# the rear plate hangs under the bumper on a little bracket: at bumper height the spare wheel hid it
parts.append(box('PlateR', (.42, .015, .12), (0, REAR_Y - .105, .27), PLATE, bevel=.01))
parts.append(box('PlateBracket', (.06, .03, .05), (0, REAR_Y - .095, .345), DARK))
empty('PlateTextF', (0, FRONT_Y + .145, .40), root)   # the game writes the car's name on the plates here
empty('PlateTextR', (0, REAR_Y - .115, .27), root)

# spare wheel on the tailgate with a cream cover and a wooden star
SP = (0, REAR_Y - .13, .67)
parts.append(turned('SpareTyre', (0, REAR_Y + .02, SP[2]), (0, REAR_Y - .22, SP[2]),
                    [(0, .2), (.06, .3), (.18, .33), (.82, .33), (.94, .3), (1, .2)], TIRE, seg=20))
parts.append(turned('SpareCover', (0, REAR_Y - .21, SP[2]), (0, REAR_Y - .245, SP[2]), [(0, .31), (.6, .29), (1, .2)], CREAM, seg=20))
parts.append(turned('SpareHub', (0, REAR_Y - .24, SP[2]), (0, REAR_Y - .27, SP[2]), [(0, .07), (1, .05)], WOOD, seg=10))
parts.append(box('SpareMount', (.12, .14, .12), (0, REAR_Y - .03, SP[2]), DARK))
# tailgate seam and handle
parts.append(box('GateHandle', (.16, .03, .025), (0, REAR_Y - .02, .9), CHROME, bevel=.008))
# tailpipe under the rear right corner, a little down-turned, with a sooty open end; Exhaust is where the game's puffs leave
TP = (.48, -1.58, .255)
parts.append(turned('Tailpipe', TP, (TP[0], REAR_Y - .06, TP[2] - .015), [(0, .026), (1, .026)], DARK, seg=10))
parts.append(turned('TailpipeTip', (TP[0], REAR_Y - .04, TP[2] - .014), (TP[0], REAR_Y - .10, TP[2] - .018), [(0, .03), (1, .033)], CHROME, seg=12))
parts.append(turned('TailpipeSoot', (TP[0], REAR_Y - .095, TP[2] - .018), (TP[0], REAR_Y - .1015, TP[2] - .018), [(0, .025), (1, .025)], UNDER, seg=12))
parts.append(box('TailpipeHanger', (.02, .02, .07), (TP[0], -1.70, TP[2] + .045), DARK))
empty('Exhaust', (TP[0], REAR_Y - .11, TP[2] - .018), root)
parts.append(box('FuelCap', (.012, .09, .09), (HW + .006, -1.45, .80), CHROME))

# ---------------------------------------------------------------- inside: a cabin to sit in (car_cabin.py)
DRV = -.36                        # the driver's seat centre (left-hand drive)
exec(open(os.path.join(HERE, 'car_cabin.py'), encoding='utf8').read())
bay_paint()   # again: car_cabin.py's tub cuts lose the slot added after the body's first ones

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
crate.append(box('CrateFloor', (CW, CL, .03), (CX, CY, cz), WOOD))
for sx in (-1, 1):
    for sy in (-1, 1):
        crate.append(box('CratePost', (.045, .045, CH), (CX + sx * (CW / 2 - .02), CY + sy * (CL / 2 - .02), cz + CH / 2), WOOD, bevel=.006))
for k in range(3):
    z = cz + .05 + k * .085
    for sx in (-1, 1):
        crate.append(box('CrateSlat', (.022, CL - .02, .06), (CX + sx * (CW / 2 - .005), CY, z), WOODL, bevel=.005))
    for sy in (-1, 1):
        crate.append(box('CrateSlat', (CW - .02, .022, .06), (CX, CY + sy * (CL / 2 - .005), z), WOODL, bevel=.005))
logs = [(-.18, .00, .06, .065), (.0, .02, .06, .07), (.17, -.01, .06, .062), (-.09, .0, .17, .062), (.09, .01, .17, .066),
        (.0, -.02, .27, .06)]
for (lx, ly, lz, r) in logs:
    a = (CX + lx, CY - CL / 2 + .04, cz + lz + .02)
    bb = (CX + lx, CY + CL / 2 - .04 + ly, cz + lz + .02)
    crate.append(turned('Log', a, bb, [(0, r), (.5, r * 1.04), (1, r)], BARK, seg=7, smooth=False))
    for e in (a, bb):
        crate.append(turned('LogEnd', (e[0], e[1] - .004, e[2]), (e[0], e[1] + .004, e[2]), [(0, r * .9), (1, r * .9)], LOGEND, seg=7, smooth=False))
# two straps over the crate, down to the rack rails
for y in (CY - .14, CY + .14):
    top = cz + CH + .02
    crate.append(box('Strap', (CW + .04, .05, .012), (CX, y, top), STRAP))
    for sx in (-1, 1):
        xx = CX + sx * (CW / 2 + .02)
        crate.append(box('Strap', (.012, .05, top - RZ), (xx, y, (top + RZ) / 2), STRAP))
    crate.append(box('Buckle', (.05, .06, .02), (CX + CW / 2 - .08, y, top + .008), CHROME))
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
hood_snow = (blob('HoodSnow', [{'co': (a, y, z), 'r': r, 'size': sz} for (a, y, z, r, sz) in (
    (-.28, 1.30, .962, .19, (2.0, 2.0, .35)), (.26, 1.36, .955, .17, (2.0, 1.8, .35)), (0, 1.0, .985, .14, (2.6, 1.2, .3)))], SNOW, res=.045, ratio=.35))
crate.append(blob('CrateSnow', [{'co': (CX + a, CY + y, cz + .32), 'r': .1, 'size': (2.2, 1.6, .5)} for (a, y) in ((-.1, -.05), (.12, .08))], SNOW, res=.035, ratio=.4))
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
for o in (B, G, C, S, WSH, RGL): parent_keep(o, root)
select_only(hood_snow); bpy.ops.object.shade_flat(); parent_keep(hood_snow, hood)
# the firewood crate rides on its own pivot (Cargo, at its floor) so the game can let it rock with the springs;
# CargoSlot is where a supply crate the keeper loads goes (a second stacks on the first)
cargo = empty('Cargo', (CX, CY, cz), root)
K = join('CargoCrate', crate); parent_keep(K, cargo)
empty('CargoSlot', (-.12, -1.14, RZ + .02), root)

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
             'wheel': (-2.4, 2.9, .8), 'door': (-3.2, .2, 2.0), 'hood': (1.8, 4.2, 2.4), 'wipers': (.6, 2.6, 2.1),
             'rearwiper': (.9, -3.4, 1.6), 'engine': (.75, 2.25, 1.75), 'engine2': (-1.1, 1.6, 1.35), 'engine3': (.2, 1.95, 1.35),
             'cockpit': (-.36, -.36, 1.27), 'cockpit_wide': (.3, -1.3, 1.4), 'dash': (.1, -.25, 1.15), 'cabin_top': (0, -.5, 1.44), 'dials': (-.35, .08, 1.02), 'wipers_up': (.6, 2.6, 2.1), 'wipers_side': (-1.4, .9, 1.35), 'wipers_in': (-.36, -.36, 1.27)}
    targets = {'wheel': (-.8, 1.2, .45), 'door': (-.4, -.2, 1.0), 'hood': (0, 1.1, .7), 'wipers': (-.2, .3, 1.2), 'rearwiper': (0, -1.7, 1.2), 'engine': (0, 1.12, .72), 'engine2': (0, 1.15, .7), 'engine3': (0, 1.42, .72),
               'cockpit': (-.36, 1.0, 1.08), 'cockpit_wide': (-.3, .4, .95), 'dash': (-.2, .3, .9), 'cabin_top': (0, -.45, .4), 'dials': (-.35, .27, .905), 'wipers_up': (-.2, .3, 1.2), 'wipers_side': (-.4, .3, 1.15), 'wipers_in': (-.2, .6, 1.2)}
    WIPER_REST = {wn: tuple(bpy.data.objects[wn].rotation_euler) for wn in ('WiperL', 'WiperR', 'WiperRear')}
    for k, loc in views.items():
        cam.location = loc
        tg = Vector(targets.get(k, (0, 0, .85)))
        cam.rotation_euler = (tg - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        if k == 'door': doors['DoorL'].rotation_euler = (0, 0, -1.0)
        if k.startswith('wipers_'):
            for wn, sg in (('WiperL', -1), ('WiperR', -1), ('WiperRear', 1)):
                w = bpy.data.objects[wn]; w.rotation_euler = (w.rotation_euler.x, 0, 0)
                bpy.context.view_layer.update()
                w.matrix_world = w.matrix_world @ Matrix.Rotation(sg * (1.5 if k != 'wipers_side' else .7), 4, 'Z')
        cam.data.lens = 24 if k == 'wipers_in' else 18 if k.startswith('cockpit') or k in ('dash', 'cabin_top') else 50
        if k.startswith('engine') or k == 'hood': hood.rotation_euler = (1.0, 0, 0)
        sc.render.filepath = os.path.join(PREVIEW, 'car_' + k + '.png'); bpy.ops.render.render(write_still=True)
        for wn in ('WiperL', 'WiperR', 'WiperRear'):
            w = bpy.data.objects[wn]; w.rotation_euler = WIPER_REST[wn]
        doors['DoorL'].rotation_euler = (0, 0, 0); hood.rotation_euler = (0, 0, 0)
    kill(ground)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for c in root.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'keeper_car.glb'), export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_cameras=False, export_lights=False)
tris = sum(len(o.data.loop_triangles) if (o.data.calc_loop_triangles() or True) else 0 for o in root.children_recursive if o.type == 'MESH')
print('CAR_OK tris', tris, {o.name: len(o.data.loop_triangles) for o in root.children_recursive if o.type == 'MESH'})
