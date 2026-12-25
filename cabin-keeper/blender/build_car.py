"""
The keeper's own car for Godot 2.0: a little mustard 4x4 wagon with a cream roof, wood side rails, chunky snow tyres, a
spare on the back, a roof rack with a strapped crate of firewood and a pair of skis, and snow on the roof and hood.

  blender.exe -b --factory-startup --python build_car.py -- <out_dir> [--preview <preview_dir>]

<out_dir> is normally godot/assets/models; writes keeper_car.glb. Metres, Blender Z up, front toward Blender +Y (Godot -Z).
Guest cars keep Town_car (build_town.py).

Node contract (drive_car.gd):
  WheelFL/FR/BL/BR  pivots at the wheel centres (x +-.83, y +-1.20, z .35; tyre radius .38). The game copies each
                    VehicleWheel3D transform onto them, so they follow suspension, steering and spin.
  DoorL / DoorR     hinge pivots at each front door's front edge (swing outward: Godot rotation.y < 0 for DoorL).
  HeadL/HeadR, TailL/TailR  light markers at the lamp lenses. Lens materials are named Headlight and Taillight.
  Gate              the tail door's hinge pivot (right-hand shut line); opens with +Z rotation (Godot rotation.y > 0).
                    SnowBrush rides on it (clipped inside); TrunkSlot0..3 in the cargo bay; TurnStalk, TurnTellL/R, BeamTell,
                    IndicatorL/R lens materials (car_cabin.py and the nose and tail).
  Hood              hinge pivot at the cowl (rear edge of the hood); opens with +X rotation (Godot rotation.x > 0).
  WiperL/WiperR/WiperRear  wiper pivots: local Z (Godot Y) is the glass's normal, the blade lies along local +X.
  Windshield, RearGlass    their own meshes with UVs (u across, v up) for the snow on the glass.
  Cargo             the firewood crate's pivot (so it can rock); CargoSlot where loaded supply crates sit.
  PlateTextF/PlateTextR    the faces of the number plates, where the car's name goes.
  SteerWheel, NeedleSpeed, NeedleFuel, DriverEye, and the GaugeFace / RadioDial / DomeLens materials: car_cabin.py.
  AxleF/AxleR, Knuckle.., TieRod, Spring.., Shock.., Shaft..  the moving parts underneath: car_chassis.py.
  Body, Glass, Cabin, Chassis meshes; the outer skin is car_shell.py; the collider in drive_car.tscn follows it and the greenhouse below.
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
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_homefile(use_empty=True)   # not a factory reset: that would drop the MCP add-on when this runs in a live Blender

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
TIRE = mat('Tire', 0x232226, .92)
STEEL = mat('CarWheelCream', 0xEADFC4, .45)
INT = mat('CarInterior', 0x3B2E28, .9)
LINING = mat('CarLining', 0xCFC3A8, .9)
SEAT = mat('CarSeat', 0x9C5F3A, .8)
LOGEND = mat('LogEnd', 0xD9B27C, .8)
BARK = mat('LogBark', 0x5B4030, .95)
STRAP = mat('CarStrap', 0xB0332A, .8)
SKI = mat('SkiWood', 0x9A6A3E, .6)
SNOW = mat('Snow', 0xEEF2F8, .9)
PLATE = mat('CarPlate', 0xF2E9D0, .6)
HEAD = mat('Headlight', 0xFFF1C4, .15)
TAIL = mat('Taillight', 0xB0221E, .3)
AMBER = mat('Indicator', 0xE38B2C, .3)
# the indicators blink one side at a time, so each side has its own lens material (the game lights IndicatorL / IndicatorR)
AMBER_LR = {-1: mat('IndicatorL', 0xE38B2C, .3), 1: mat('IndicatorR', 0xE38B2C, .3)}
GLASS = mat('CarGlass', 0x34495A, .03)
b = GLASS.node_tree.nodes.get('Principled BSDF')
b.inputs['Alpha'].default_value = .42   # see the lining and seats through it: glass, not a black panel
for k, v in (('surface_render_method', 'BLENDED'), ('blend_method', 'BLEND')):
    try: setattr(GLASS, k, v)
    except Exception: pass
SEAL = mat('CarSeal', 0x1F1D1C, .7)          # window rubber
CRATEW = mat('CrateWood', 0x9C6B42, .8)      # the crate's third plank tone
IRON = mat('CarIron', 0x3A3633, .55)         # hinges, carrier, crate corners: dark painted steel
IRON.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .5
# a thin clear coat on the paint and a more mirror-like chrome (glTF exports the coat as KHR_materials_clearcoat)
_pb = PAINT.node_tree.nodes.get('Principled BSDF')
_pb.inputs['Roughness'].default_value = .38
for k, v in (('Coat Weight', .35), ('Coat Roughness', .12)):
    if k in _pb.inputs: _pb.inputs[k].default_value = v
_pb = CHROME.node_tree.nodes.get('Principled BSDF')
_pb.inputs['Metallic'].default_value = .85; _pb.inputs['Roughness'].default_value = .2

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

from mathutils import Matrix, noise
from mathutils.bvhtree import BVHTree

def lathe(name, c, axis, prof, m, seg=24):
    """Revolve a profile [(a, r)] round `axis` through c: a runs along the axis, r is the radius. Unlike turned(), a may
    run back on itself (dished wheels, recessed lenses). Start and end the profile at r 0 so the part is closed."""
    c, ax = Vector(c), Vector(axis).normalized()
    u = ax.orthogonal().normalized(); w = ax.cross(u)
    vs, fs, rows = [], [], []
    for (a, r) in prof:
        if r < 1e-6: rows.append([len(vs)]); vs.append(tuple(c + ax * a)); continue
        rows.append(list(range(len(vs), len(vs) + seg)))
        vs += [tuple(c + ax * a + (u * math.cos(k / seg * 2 * math.pi) + w * math.sin(k / seg * 2 * math.pi)) * r) for k in range(seg)]
    for A, B in zip(rows, rows[1:]):
        for k in range(seg):
            k1 = (k + 1) % seg
            if len(A) == 1: fs.append((A[0], B[k], B[k1]))
            elif len(B) == 1: fs.append((A[k], A[k1], B[0]))
            else: fs.append((A[k], A[k1], B[k1], B[k]))
    return mesh(name, vs, fs, m)

def offset_loop(pts, d):
    """Offset a closed 2D polygon outward by d (inward when d < 0), mitred at the corners."""
    P = [Vector(p) for p in pts]; n = len(P)
    s = 1 if sum(P[i].x * P[(i + 1) % n].y - P[(i + 1) % n].x * P[i].y for i in range(n)) > 0 else -1
    out = []
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        d1 = (b - a) if (b - a).length > 1e-7 else (c - b)
        d2 = (c - b) if (c - b).length > 1e-7 else (b - a)
        d1, d2 = d1.normalized(), d2.normalized()
        n1, n2 = Vector((d1.y, -d1.x)) * s, Vector((d2.y, -d2.x)) * s
        nb = n1 + n2; nb = nb.normalized() if nb.length > 1e-6 else n1
        out.append(b + nb * (d / max(.5, nb.dot(n1))))
    return out

def seal(name, pts, place, out=.018, lip=.004):
    """A rubber window gasket round an opening `pts` (2D, on the shell's face): a flat band on the face plus a lip that
    turns into the opening down to the glass. place(p2, depth) gives the 3D point: depth 0 on the face, 1 at the glass,
    -1 just under the face (closes the band's outer edge)."""
    A, B = offset_loop(pts, out), offset_loop(pts, -lip)
    rings = [[place(p, -1) for p in A], [place(p, 0) for p in A], [place(p, 0) for p in B], [place(p, 1) for p in B]]
    n = len(pts); vs = [v for r in rings for v in r]; fs = []
    for r in range(3):
        for k in range(n): fs.append((r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k))
    return mesh(name, vs, fs, SEAL)

def strap_loop(name, pts, y, w, t, m):
    """A strap round a closed (x, z) path at depth y: w wide, t thick, laid on the outside of the path."""
    P = [Vector(p) for p in pts]; out = offset_loop(P, t); n = len(P); vs = []
    for p, o in zip(P, out):
        vs += [(p.x, y - w / 2, p.y), (p.x, y + w / 2, p.y), (o.x, y + w / 2, o.y), (o.x, y - w / 2, o.y)]
    fs = [(i * 4 + k, i * 4 + (k + 1) % 4, ((i + 1) % n) * 4 + (k + 1) % 4, ((i + 1) % n) * 4 + k) for i in range(n) for k in range(4)]
    return mesh(name, vs, fs, m)

def hit_y(o, x, z, from_back=True):
    """Where the body's tail (or nose) surface is at (x, z)."""
    return surf(o, (x, -4 if from_back else 4, z), (0, 1 if from_back else -1, 0)).y

def world_bvh(objs):
    vs, fs = [], []
    for o in objs:
        mw = o.matrix_world; base = len(vs)
        vs += [mw @ v.co for v in o.data.vertices]
        fs += [tuple(base + i for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)

def snow_sheet(name, objs, x0, x1, y0, y1, res, depth, cover, seed, fade=None, nmin=.45, freq=2.4):
    """Snow that lies on the real surface below it: a grid is dropped onto `objs`, a noise field decides where snow
    settled (cover lifts it: more snow), and the patch is cut out along the field's zero line, so the edges are irregular
    and taper to nothing instead of ending in a white step. Thickness swells smoothly inside (at most `depth`) and thins
    on slopes. fade(x, y) takes snow away (eaves, wind, heat)."""
    bvh = world_bvh(objs)
    nx, ny = int(round((x1 - x0) / res)) + 1, int(round((y1 - y0) / res)) + 1
    G = {}
    for i in range(nx):
        for j in range(ny):
            x, y = x0 + (x1 - x0) * i / (nx - 1), y0 + (y1 - y0) * j / (ny - 1)
            p, nrm, _, _ = bvh.ray_cast(Vector((x, y, 4)), Vector((0, 0, -1)))
            if p is None: continue
            if nrm.z < 0: nrm = -nrm
            q = Vector((x * freq + seed, y * freq, seed * .37))
            v = .55 * noise.noise(q) + .3 * noise.noise(q * 2.6 + Vector((3.1, 0, 0))) + .15 * noise.noise(q * 6.3) + cover
            if fade: v -= fade(x, y)
            if nrm.z < nmin: v = min(v, -.05)
            G[i, j] = (p, nrm, v)
    def top(p, nrm, v):
        s = max(0., min(1., v / .14)); s = s * s * (3 - 2 * s)                 # a soft rounded lip at the edge
        th = depth * s * (.55 + .45 * max(0., min(1., v * 1.6))) * nrm.z
        return p + nrm * (.003 + th)
    vs, fs, key = [], [], {}
    def vid(co):
        k = (round(co.x, 4), round(co.y, 4), round(co.z, 4))
        if k not in key: key[k] = len(vs); vs.append(co)
        return key[k]
    for i in range(nx - 1):
        for j in range(ny - 1):
            cs = [G.get(c) for c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            if None in cs or max(c[2] for c in cs) <= 0: continue
            poly = []
            for a, bb in zip(cs, cs[1:] + cs[:1]):            # clip the cell to where the field is positive
                if a[2] > 0: poly.append(top(*a))
                if (a[2] > 0) != (bb[2] > 0):
                    lo, hi = (a, bb) if id(a) < id(bb) else (bb, a)
                    s = lo[2] / (lo[2] - hi[2])
                    poly.append(top(lo[0].lerp(hi[0], s), lo[1].lerp(hi[1], s).normalized(), 0))
            if len(poly) >= 3: fs.append(tuple(dict.fromkeys(vid(c) for c in poly)))
    fs = [f for f in fs if len(f) >= 3]
    o = mesh(name, [tuple(v) for v in vs], fs, SNOW)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()   # open patches: every face must face up
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.z < 0]); bm.to_mesh(o.data); bm.free()
    for p in o.data.polygons: p.use_smooth = True
    return o

# ---------------------------------------------------------------- the numbers everything hangs off
WX, WY, WZ, WR, WW = .83, 1.20, .38, .38, .26    # wheel arch centre (x, y, z), tyre radius and width
LIFT = .03                                         # she rides this high on her springs: the hubs rest that far below the arches' centres
HZ = WZ - LIFT                                     # ...so here, and the ground is at z -LIFT (the wheel mounts in drive_car.tscn)
ARCH = .47                                         # wheel arch radius
WELL = .635                                        # the wheel wells' inner walls, |x|: room for the coil-overs beside the tyres
HW = .86                                           # body half width
BELT = 1.0                                         # beltline: top of the lower body, bottom of the greenhouse
TOP = 1.50                                         # roof
# greenhouse: bottom (half width, front y, rear y) at BELT, top at TOP
GB = (.78, .50, -1.70)
GT = (.66, -.02, -1.62)
def g_front(z): return GB[1] + (z - BELT) / (TOP - BELT) * (GT[1] - GB[1])
def g_rear(z): return GB[2] + (z - BELT) / (TOP - BELT) * (GT[2] - GB[2])
def g_side(z): return GB[0] + (z - BELT) / (TOP - BELT) * (GT[0] - GB[0])
DOOR = (.44, -.40, .40)          # front door: front edge y, rear edge y, bottom z (top is the beltline)

root = empty('Keeper_car', (0, 0, 0))
parts, glass, cabin, rack, snow, crate = [], [], [], [], [], []

ASH, WALNUT_OUT = mat('CarAsh', 0xC08F58, .55), mat('CarWoodPanel', 0x7A4A2C, .5)   # the body's wood; grain once cabin_tex.py is in
exec(open(os.path.join(HERE, 'car_shell.py'), encoding='utf8').read())

# ---------------------------------------------------------------- lower body
body = body_shell('BodyShell', PAINT)
skin = make_skin(body)            # the uncut side surface: skin(side, y, z) -> |x|
for sy in (1, -1):   # wheel wells: only as deep as the tyre, so there is no tunnel through the car
    for sx in (1, -1):
        c = cone('Well', ARCH, ARCH, .485, (sx * (WELL + .2425), sy * WY, WZ), None, verts=48, rot=(0, math.pi / 2, 0))
        boolean(body, c); kill(c)

# doors: a slab of the body's side becomes the door, and the body keeps a dark recess behind it
def door_slabs(side):
    x0, x1 = (-1.2, -.755) if side < 0 else (.755, 1.2)
    big = box('DoorCut', (x1 - x0, DOOR[0] - DOOR[1], 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + .6), None)
    gap = .009
    small = box('DoorKeep', (x1 - x0, DOOR[0] - DOOR[1] - 2 * gap, 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + gap + .6), None)
    return big, small

# trims that cross the doors are split with them
trims = woodwork(-1) + woodwork(1)
def span(o): vs = [v.co for v in o.data.vertices]; return vs[0].x, min(v.y for v in vs), max(v.y for v in vs)

doors = {}
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    big, small = door_slabs(side)
    hinge = empty(nm, (side * HW, DOOR[0], .70), root)
    pieces = []
    d = dup(body, nm + 'Skin'); boolean(d, small, 'INTERSECT'); pieces.append(d)
    for t in list(trims):
        tx, ty0, ty1 = span(t)
        if tx * side > 0 and ty0 < DOOR[0] and ty1 > DOOR[1]:
            td = dup(t, t.name + 'D'); boolean(td, small, 'INTERSECT')
            boolean(t, big)
            if not len(t.data.polygons): trims.remove(t); kill(t)   # a batten that is all door
            if len(td.data.polygons): pieces.append(td)
            else: kill(td)
    boolean(body, big)
    kill(big, small)
    dd = join(nm + 'Panel', pieces)
    paint(dd, [(INT, lambda c, n, s=side: n.x * s < -.7)])
    # handle and the door's own window pane (it swings with the door)
    # a pull handle above the wood rail: a dark gasket plate, a chrome bar on two posts, a push button with a keyhole
    hy, hz = DOOR[1] + .15, .925
    hx = surf(dd, (side * 2, hy, hz), (-side, 0, 0)).x
    hp = [box('HandlePlate', (.01, .15, .036), (hx + side * .002, hy, hz), SEAL, bevel=.004),
          turned('HandleBar', (hx + side * .022, hy - .062, hz), (hx + side * .022, hy + .055, hz), [(0, .009), (.15, .011), (.85, .011), (1, .009)], CHROME, seg=8)]
    for dy in (-.05, .045):
        hp.append(box('HandlePost', (.024, .014, .014), (hx + side * .012, hy + dy, hz), CHROME, bevel=.003))
    hp.append(lathe('HandleButton', (hx, hy + .085, hz), (side, 0, 0), [(0, 0), (0, .016), (.012, .015), (.016, .011), (.017, 0)], CHROME, seg=12))
    hp.append(lathe('Keyhole', (hx, hy + .085, hz), (side, 0, 0), [(.0165, 0), (.0165, .004), (.0175, .004), (.0175, 0)], UNDER, seg=6))
    hd = join('Handle', hp)
    parent_keep(dd, hinge); parent_keep(hd, hinge)
    doors[nm] = hinge

def paint_body(o):
    def well(c, n):
        return abs(c.x) < 1 and (abs(n.x) < .7 or abs(c.x) < .67) and min((Vector((0, c.y, c.z)) - Vector((0, sy * WY, WZ))).length for sy in (1, -1)) < ARCH + .002
    def recess(c, n):
        return abs(c.x) < HW - .06 and DOOR[1] - .02 < c.y < DOOR[0] + .02 and DOOR[2] - .02 < c.z < BELT - .005
    def floor(c, n):
        return n.z > .9 and c.z > BELT - .02 and GB[2] + .06 < c.y < GB[1] - .06 and abs(c.x) < GB[0] - .03
    paint(o, [(UNDER, lambda c, n: n.z < -.9 or well(c, n)), (INT, lambda c, n: recess(c, n) or floor(c, n))])
paint_body(body)
# the tail door: a side-hinged panel between the tail lamps (the spare rides on it). Its shut lines are grooves cut into
# the tail, following the real surface (rays find it), with dark walls
GATE_X, GATE_Z0, GATE_Z1, SEAM = .52, .47, .93, .008   # the door's foot clears the bumper bar (top .452), so it can swing open over it
for gx in (-GATE_X, GATE_X):
    zs = [GATE_Z0 - .004 + (GATE_Z1 + .008 - GATE_Z0) * k / 14 for k in range(15)]
    prof = [(hit_y(body, gx, z) + SEAM, z) for z in zs] + [(-2.6, z) for z in reversed(zs)]
    c = prism('GateSeam', prof, gx - SEAM / 2, gx + SEAM / 2, UNDER); boolean(body, c); kill(c)
gy = hit_y(body, 0, GATE_Z1)
c = box('GateSeamTop', (2 * GATE_X + SEAM, 2.6 - abs(gy) + SEAM, SEAM), (0, (-2.6 + gy + SEAM) / 2, GATE_Z1), UNDER); boolean(body, c); kill(c)
gy0 = hit_y(body, 0, GATE_Z0)
c = box('GateSeamFoot', (2 * GATE_X + SEAM, 2.6 - abs(gy0) + SEAM, SEAM), (0, (-2.6 + gy0 + SEAM) / 2, GATE_Z0), UNDER); boolean(body, c); kill(c)
smooth_by_angle(body, 35)
# hinges on the right-hand shut line (barrel on the body, a strap leaf on the door) and a T-handle with a lock on the left
for hz in (.56, .84):
    yy = hit_y(body, GATE_X + .02, hz)
    parts.append(turned('GateHinge', (GATE_X + .012, yy - .016, hz - .045), (GATE_X + .012, yy - .016, hz + .045), [(0, .013), (.1, .015), (.9, .015), (1, .013)], IRON, seg=8))
    parts.append(box('GateHingeLeaf', (.13, .008, .038), (GATE_X - .06, hit_y(body, GATE_X - .06, hz) - .004, hz), IRON, bevel=.003))
    for bx in (GATE_X - .03, GATE_X - .1):
        parts.append(lathe('GateBolt', (bx, hit_y(body, bx, hz) - .008, hz), (0, -1, 0), [(0, 0), (0, .007), (.004, .006), (.006, 0)], IRON, seg=6))
hx, hz = -GATE_X + .07, .76
yy = hit_y(body, hx, hz)
parts.append(box('GateHandlePlate', (.04, .008, .1), (hx, yy - .003, hz), SEAL, bevel=.004))
parts.append(lathe('GateHandleBoss', (hx, yy - .006, hz + .025), (0, -1, 0), [(0, 0), (0, .014), (.02, .012), (.024, 0)], CHROME, seg=10))
parts.append(turned('GateHandleT', (hx - .045, yy - .034, hz + .025), (hx + .045, yy - .034, hz + .025), [(0, .008), (.2, .01), (.8, .01), (1, .008)], CHROME, seg=8))
parts.append(lathe('GateLock', (hx, yy - .006, hz - .025), (0, -1, 0), [(0, 0), (0, .011), (.008, .01), (.009, 0)], CHROME, seg=10))
parts.append(box('GateKeyhole', (.003, .003, .011), (hx, yy - .0155, hz - .025), UNDER))

# hood: the top of the nose lifts on a hinge at the cowl (Hood pivot, opens with +X rotation). Under it a dark engine bay
# with a little inline four (car_engine.py), so lifting it to check on things has something to look at.
HOOD = (VALLEY, .58, 1.76, .87)    # half width, rear (hinge) y, front y, cut height
gap = .008
hood_big = box('HoodCut', (2 * HOOD[0], HOOD[2] - HOOD[1], .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + .25), None)
hood_small = box('HoodKeep', (2 * (HOOD[0] - gap), HOOD[2] - HOOD[1] - 2 * gap, .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + gap + .25), None)
hood_skin = dup(body, 'HoodPanel'); boolean(hood_skin, hood_small, 'INTERSECT')
boolean(body, hood_big); kill(hood_big, hood_small)
hz_ = lambda y: surf(hood_skin, (0, y, 3), (0, 0, -1)).z     # a chrome spear down the hood's ridge
spear = [turned('HoodSpear', (0, 1.16, hz_(1.16) + .002), (0, 1.735, hz_(1.735) + .012), [(0, .002), (.3, .006), (.75, .010), (.88, .014), (.95, .013), (1, .004)], CHROME, seg=12)]
BAY = (.62, .70, 1.66, .56)      # the engine bay well: half width, rear y, front y, floor z
well = box('BayCut', (2 * BAY[0], BAY[2] - BAY[1], HOOD[3] - BAY[3] + .02), (0, (BAY[1] + BAY[2]) / 2, (HOOD[3] + BAY[3]) / 2 + .01), None)
boolean(body, well); kill(well)
def bay_paint(): paint(body, [(BAYM, lambda c, n: abs(c.x) < HOOD[0] + .01 and HOOD[1] - .01 < c.y < HOOD[2] + .01 and c.z < HOOD[3] + .01 and c.z > BAY[3] - .01)])
bay_paint()
paint(hood_skin, [(BAYM, lambda c, n: n.z < -.5)])
hood = empty('Hood', (0, HOOD[1], 1.0), root)
smooth_by_angle(hood_skin, 35); hood_skin = join('HoodPanel', [hood_skin] + spear); parent_keep(hood_skin, hood)
exec(open(os.path.join(HERE, 'car_engine.py'), encoding='utf8').read())   # eng: the engine bay's parts
parts += [body] + trims + eng

# rubber arch lips on the wings (car_shell.py)
flares = []
for sx in (-1, 1):
    for sy in (-1, 1):
        flares.append(flare(sx, sy)); parts.append(flares[-1])
        # mud flap behind each wheel
        parts.append(box('MudFlap', (.24, .022, .21), (sx * WX, sy * WY - .515, .30), DARK, bevel=.01))
        parts.append(box('FlapPlate', (.12, .006, .05), (sx * WX, sy * WY - .529, .33), CHROME))
# a whip aerial for the radio on the passenger's front wing
AE = surf(body, (.755, .74, 3), (0, 0, -1))
parts.append(lathe('AerialFoot', AE, (0, 0, 1), [(-.004, 0), (-.004, .017), (.008, .014), (.022, .008), (.03, .005), (.03, 0)], CHROME, seg=14))
parts.append(turned('Aerial', tuple(AE + Vector((0, 0, .025))), tuple(AE + Vector((.03, -.16, .72))), [(0, .0035), (1, .0016)], CHROME, seg=6))
parts.append(ico('AerialTip', .006, tuple(AE + Vector((.03, -.16, .72))), CHROME, sub=1))
# running boards under the doors: rubber treads on top, two brackets under the sill
for sx in (-1, 1):
    parts.append(box('Step', (.16, 1.25, .045), (sx * (HW - .02), 0, .33), DARK, bevel=.012))
    for k in range(-2, 3):
        parts.append(box('StepRib', (.012, 1.12, .007), (sx * (HW - .02) + k * .027, 0, .3555), UNDER, bevel=.002))
    for y in (-.42, .42):
        parts.append(box('StepBracket', (.1, .05, .05), (sx * (HW - .07), y, .29), UNDER))

# ---------------------------------------------------------------- greenhouse: a hollow shell with window openings
outer = frustum('Greenhouse', BELT - .01, TOP, GB[0], GT[0], GB[1], GB[2], GT[1], GT[2], CREAM)
bevel(outer, .06, seg=6, angle=30)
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
def shell_paint(o): paint(o, [(LINING, lambda c, n: n.dot(c - CC) < 0 and (n.z > -.5 or c.z > TOP - .1)), (INT, lambda c, n: n.z < -.9)])
shell_paint(outer)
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
    shell_paint(fr); shell_paint(outer)   # again: the cuts mix up the slots, and the headliner came out dark
    kill(big, small)
    smooth_by_angle(fr, 35)
    parent_keep(fr, doors[nm])
roof = roof_cap()
parts.append(box('RearSill', (1.44, .040, .060), (0, GB[2] + .022, BELT + .008), CREAM))   # closes the gap under the rear glass, where the cabin's tub reaches the wall
for sx in (-1, 1): parts.append(box('SideSill', (.040, 1.255, .026), (sx * .768, GB[2] + .6275 + .012, BELT + .001), CREAM, bevel=.005))   # and down the sides behind the doors
parts += [outer, roof]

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
# rubber gaskets round every window: a band on the shell and a lip turning in to the glass (the front doors' ride with them)
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    for i, w in enumerate(side_windows):
        def side_at(p, dep, sx=sx):
            off = {-1: -.002, 0: .003, 1: -t * .5 + .002}[dep]
            return (sx * (g_side(p.y) + off), p.x, p.y)
        s = seal('WinSeal', rounded(w, .05), side_at, out=.016)
        if i == 0: parent_keep(s, doors[nm])
        else: parts.append(s)
WS_OPEN = [(-.62, Z0 - .01), (.62, Z0 - .01), (.62, Z1 + .02), (-.62, Z1 + .02)]
RW_OPEN = [(-.58, Z0), (.58, Z0), (.58, Z1), (-.58, Z1)]
parts.append(seal('WsSeal', rounded(WS_OPEN, .03), lambda p, dep: (p.x, g_front(p.y) + {-1: -.003, 0: .004, 1: -.026}[dep], p.y), out=.02))
parts.append(seal('RwSeal', rounded(RW_OPEN, .03), lambda p, dep: (p.x, g_rear(p.y) - {-1: -.003, 0: .004, 1: -.022}[dep], p.y), out=.02))
# a slim bright bead round every gasket
BEAD = [(.013, -.004), (.013, .006), (.016, .008), (.020, .006), (.021, -.004)]
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    for i, w in enumerate(side_windows):
        s = ring_loft('WinBead', rounded(w, .05), BEAD, lambda p, h, sx=sx: (sx * (g_side(p.y) + h), p.x, p.y), CHROME)
        if i == 0: parent_keep(s, doors[nm])
        else: parts.append(s)
for op, gf_, sg in ((WS_OPEN, g_front, 1), (RW_OPEN, g_rear, -1)):
    parts.append(ring_loft('GlassBead', rounded(op, .03), [(d + .004, h) for d, h in BEAD], lambda p, h: (p.x, gf_(p.y) + sg * h, p.y), CHROME))
# wipers: WiperL/WiperR at the windscreen's foot and WiperRear on the rear glass. Each pivot's local Z is the glass's
# outward normal and the blade lies along local +X, so the game sweeps a wiper by turning its pivot about local Z
# (Godot local Y): the front ones go negative (up the glass), the rear one positive.
WIPER_BLACK = mat('WiperMetal', 0x1C1C1E, .38)
WIPER_BLACK.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .45
def wiper(name, at, tilt, length, d, r0=.012, off=0.):
    """A wiper on its pivot, built in the pivot's own frame (local Z out of the glass, the blade along +X), so turning the
    pivot about local Z sweeps it flat over the pane and nothing ever dips into the glass. `d` is how far the pivot stands
    off the glass: the rubber rests on it. Hub with a nut cap, a hinged spring head, a thin arm sloping down to a hook,
    and a claw-yoke blade (main bridge, two secondary yokes, a steel backing strip, the rubber squeegee). The rubber runs
    from `r0` out from the pivot to `r0 + length` (car_parts.gd's reach for that glass), `off` to the side of the pivot (along
    local Y): the arm is cranked over to it, so a hub on the cowl parks its blade level along the foot of the glass."""
    piv = empty(name, at, root)
    piv.rotation_euler = (tilt, 0, 0)
    L = length
    g = -d                                     # the glass, in the pivot's frame
    xc = r0 + L * .5                           # the blade's middle, where the arm hooks on
    ps = [turned('WiperHub', (0, 0, g + .004), (0, 0, .014), [(0, .019), (.6, .016), (1, .013)], WIPER_BLACK, seg=14),
          turned('WiperNut', (0, 0, .013), (0, 0, .021), [(0, .008), (1, .006)], CHROME, seg=6, smooth=False),
          box('WiperHead', (L * .2, .017, .011), (L * .1, 0, .011), WIPER_BLACK, bevel=.003),
          turned('WiperHinge', (L * .2 - .006, -.011, .011), (L * .2 - .006, .011, .011), [(0, .0055), (1, .0055)], WIPER_BLACK, seg=8)]
    a0, a1 = Vector((L * .2 - .004, 0, .01)), Vector((math.hypot(xc, off), 0, g + .027))
    ps.append(turned('WiperArm', tuple(a0), tuple(a1), [(0, .0055), (.5, .0048), (1, .0042)], WIPER_BLACK, seg=6))
    for o in ps: o.matrix_basis = Matrix.Rotation(math.atan2(off, xc), 4, 'Z') @ o.matrix_basis   # the crank
    n_arm = len(ps)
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
    for o in ps[n_arm:]: o.matrix_basis = Matrix.Translation((0, off, 0)) @ o.matrix_basis
    for o in ps:
        o.parent = piv
    j = join(name + 'Mesh', ps)
    return piv
FT = -math.atan2(TOP - BELT, GB[1] - GT[1])       # tilt about X that puts local Z on the windscreen's outward normal
RT = math.atan2(TOP - BELT, GT[2] - GB[2])        # ...and on the rear glass's
def off_glass(dy, slope):   # how far a point dy (along Y) off a pane that leans `slope` (dy/dz) stands from it
    return abs(dy) / math.sqrt(1 + slope * slope)
FS = (GT[1] - GB[1]) / (TOP - BELT)
# tandem pair on the cowl, 3 cm below the pane's foot (Kevin, 2026-12-21: hubs standing on the glass looked wrong), both
# parked pointing to the passenger side, level along the foot of the glass, the driver's blade above the other. Metres on
# the pane (x from its left edge, up from its foot; car_parts.gd has the same numbers):
#   WiperL  pivot (.235, -.03), rubber .07-.575 out and .085 over, sweeps 100 degrees: straight ahead of the wheel to the pillar
#   WiperR  pivot (.66, -.03),  rubber .12-.575 out and .055 over, sweeps 133: the middle and the passenger's side
# Nothing touches on the way (at least 3 cm apart), no rubber leaves the glass, and the tips stay 2 cm under its top
for nm, x, r0, off in (('WiperL', -.64 + .235, .07, .085), ('WiperR', -.64 + .66, .12, .055)):
    zf = Z0 - .02 - .03 / math.sqrt(1 + FS * FS)
    wiper(nm, (x, g_front(zf) + .022, zf), FT, .575 - r0, off_glass(.022 + .03, FS), r0=r0, off=-off)   # up the glass is local -Y; the pane is .03 in from the frame
zr = Z0 + .02
wiper('WiperRear', (0, g_rear(zr) - .012, zr), RT, .36, off_glass(.012 + .025, (GT[2] - GB[2]) / (TOP - BELT)))
for sx in (-1, 1):
    # round mirrors: a gasketed foot on the body, a chrome arm, a painted domed back with a chrome rim round the glass
    mz = surf(body, (sx * .79, .575, 3), (0, 0, -1)).z
    parts.append(box('MirrorFoot', (.06, .085, .022), (sx * .79, .575, mz + .004), SEAL, bevel=.007))
    parts.append(turned('MirrorStalk', (sx * .79, .575, mz + .012), (sx * .94, .53, 1.085), [(0, .013), (.2, .011), (1, .009)], CHROME, seg=8))
    MH = (sx * .95, .525, 1.10)
    parts.append(lathe('Mirror', MH, (0, 1, 0), [(.028, 0), (.028, .026), (.02, .05), (.009, .062), (-.003, .064), (-.003, 0)], PAINT, seg=16))
    parts.append(torus('MirrorRim', .061, .0065, (MH[0], MH[1] - .004, MH[2]), CHROME, rot=(math.pi / 2, 0, 0), seg=18, ring=6))
    parts.append(lathe('MirrorGlass', MH, (0, -1, 0), [(.002, 0), (.002, .056), (.006, .056), (.007, 0)], CHROME, seg=16))
    # rain gutter along the roof edge
    parts.append(box('Gutter', (.025, 1.58, .022), (sx * (GT[0] + .025), (GT[1] + GT[2]) / 2, TOP - .055), CHROME))

# ---------------------------------------------------------------- nose and tail
FRONT_Y, REAR_Y = 1.89, -1.88
LX = .615                          # the headlights, out on the wings
for sx in (-1, 1):
    # round headlights set into the wings' noses: a paint nacelle, a deep stepped chrome bezel, a silver bowl, a fluted lens
    lx = sx * LX
    parts.append(turned('LampPod', (lx, 1.60, .71), (lx, 1.925, .71), [(0, .120), (.35, .145), (.75, .156), (.95, .157), (1, .150)], PAINT, seg=32))
    parts.append(lathe('LampRing', (lx, 1.90, .71), (0, 1, 0), [(-.02, 0), (-.02, .149), (.026, .151), (.036, .148), (.046, .140), (.050, .133), (.047, .127), (.034, .124), (.018, .122), (.012, .10), (.010, 0)], CHROME, seg=36))
    dome = [(0, 0), (0, .120)] + [(.012 + .034 * math.cos(a), .120 * math.sin(a)) for a in (math.radians(d) for d in (84, 74, 64, 54, 44, 34, 24, 14, 6))] + [(.046, 0)]
    lens = lathe('HeadLens', (lx, 1.915, .71), (0, 1, 0), dome, HEAD, seg=64)   # its own mesh: a smashed lamp hides it
    for v in lens.data.vertices:
        if v.co.y > 1.92: v.co.y += .0022 * math.cos((v.co.x - lx) / .020 * math.tau) * (1 - ((v.co.x - lx) ** 2 + (v.co.z - .71) ** 2) / .0145)   # vertical flutes
    lens.name = 'HeadLens' + ('L' if sx < 0 else 'R'); smooth_by_angle(lens, 50); parent_keep(lens, root)
    empty('Head' + ('L' if sx < 0 else 'R'), (lx, 1.96, .71), root)
    parts.append(lathe('IndicatorCup', (lx, 1.875, .505), (0, 1, 0), [(0, 0), (0, .040), (.022, .040), (.028, .036), (.028, .032), (.018, .030), (.018, 0)], CHROME, seg=20))
    parts.append(lathe('Indicator', (lx, 1.89, .505), (0, 1, 0), [(0, 0), (0, .030), (.014, .028), (.022, .020), (.026, .010), (.027, 0)], AMBER_LR[sx], seg=20))
    # round tail lamps: a paint pod, a chrome bezel, a silver reflector cup and a domed red lens set into it
    parts.append(turned('TailPod', (sx * .66, -1.80, .80), (sx * .66, -1.93, .80), [(0, .095), (1, .085)], PAINT, seg=16))
    parts.append(torus('TailBezel', .074, .012, (sx * .66, -1.932, .80), CHROME, rot=(math.pi / 2, 0, 0), seg=18, ring=6))
    parts.append(lathe('TailReflector', (sx * .66, -1.93, .80), (0, -1, 0), [(-.002, 0), (-.002, .07), (.004, .07), (-.004, .03), (-.006, 0)], CHROME, seg=16))
    parts.append(lathe('TailLens', (sx * .66, -1.93, .80), (0, -1, 0), [(-.001, 0), (-.001, .066), (.006, .063), (.013, .05), (.018, .03), (.02, 0)], TAIL, seg=16))
    empty('Tail' + ('L' if sx < 0 else 'R'), (sx * .66, -1.97, .80), root)
    # a small amber indicator under each tail lamp, in its own chrome cup
    iy = hit_y(body, sx * .66, .62)
    parts.append(turned('TailIndPod', (sx * .66, iy + .02, .62), (sx * .66, iy - .035, .62), [(0, .05), (1, .046)], PAINT, seg=14))
    parts.append(torus('TailIndBezel', .036, .007, (sx * .66, iy - .036, .62), CHROME, rot=(math.pi / 2, 0, 0), seg=14, ring=5))
    parts.append(lathe('TailIndLens', (sx * .66, iy - .035, .62), (0, -1, 0), [(-.001, 0), (-.001, .032), (.005, .029), (.009, .018), (.011, 0)], AMBER_LR[sx], seg=14))
# grille: a recess in the nose behind a heavy chrome moulding, tall rounded slats, a cross bar with a red enamel badge
GRW, GRZ, GRR = .385, (.500, .795), .085
gr = rounded([(-GRW, GRZ[0]), (GRW, GRZ[0]), (GRW, GRZ[1]), (-GRW, GRZ[1])], GRR, 6)
c = prism_xz('GrilleCut', gr, 1.835, 2.1, UNDER); boolean(body, c); kill(c)
parts.append(prism_xz('GrilleBack', [tuple(p) for p in offset_loop(gr, .004)], 1.832, 1.842, UNDER))
parts.append(ring_loft('GrilleRim', gr, [(-.004, 1.845), (-.010, 1.895), (-.006, 1.912), (.004, 1.922), (.014, 1.920), (.022, 1.908), (.025, 1.885)], lambda p, h: (p.x, h, p.y), CHROME))
gz = sum(GRZ) / 2
GRILLE, SLATS = [], []   # its own mesh: a crash swaps in the broken ones (dent zones, below)
for k in range(-7, 8):
    x = k * .048; over = max(0., abs(x) - (GRW - GRR)); hh = (GRZ[1] - GRZ[0]) / 2 - GRR + math.sqrt(GRR ** 2 - over ** 2)
    SLATS.append((x, hh)); GRILLE.append(turned('Slat', (x, 1.888, gz - hh), (x, 1.888, gz + hh), [(0, .0115), (1, .0115)], CHROME, seg=10))
GRILLE.append(clad_bar('GrilleBar', GRW, 1.905, gz, CHROME))
GRILLE.append(lathe('BadgeRim', (0, 1.900, gz), (0, 1, 0), [(0, 0), (0, .056), (.020, .056), (.028, .051), (.028, .046), (.020, .045), (.020, 0)], CHROME, seg=32))
GRILLE.append(lathe('BadgeEnamel', (0, 1.915, gz), (0, 1, 0), [(0, 0), (0, .046), (.007, .045), (.010, .03), (.011, 0)], STRAP, seg=32))
GRILLE.append(lathe('BadgeDot', (0, 1.922, gz), (0, 1, 0), [(0, 0), (0, .018), (.006, .017), (.010, .010), (.011, 0)], CHROME, seg=24))
# bumpers: a pressed chrome bar wrapped round the corners (car_shell.py), on brackets, with rubber-faced overriders
for y, d in ((FRONT_Y + .06, 1), (REAR_Y - .06, -1)):
    parts.append(bumper_bar(d))
    for sx in (-1, 1):
        parts.append(box('BumperBracket', (.08, .14, .06), (sx * .55, y - d * .08, .40), DARK))
        parts.append(turned('Overrider', (sx * .34, y + d * .040, .325), (sx * .34, y + d * .040, .488), [(0, .012), (.05, .024), (.16, .031), (.84, .031), (.95, .024), (1, .012)], CHROME, seg=16))
        parts.append(box('OverriderPad', (.024, .014, .115), (sx * .34, y + d * .070, .406), DARK, bevel=.005))
parts.append(box('PlateF', (.42, .015, .12), (0, FRONT_Y + .135, .40), PLATE, bevel=.01))
parts.append(box('PlateBracketF', (.30, .03, .07), (0, FRONT_Y + .118, .40), DARK))
# the rear plate hangs under the bumper on a little bracket: at bumper height the spare wheel hid it
parts.append(box('PlateR', (.42, .015, .12), (0, REAR_Y - .105, .27), PLATE, bevel=.01))
parts.append(box('PlateBracket', (.06, .03, .05), (0, REAR_Y - .095, .345), DARK))
empty('PlateTextF', (0, FRONT_Y + .145, .40), root)   # the game writes the car's name on the plates here
empty('PlateTextR', (0, REAR_Y - .115, .27), root)

# wheels are built at the origin with their outer face toward +X, then moved into place (the road wheels and the spare)
exec(open(os.path.join(HERE, 'car_wheels.py'), encoding='utf8').read())   # tyre_parts, rim_parts

def place_wheel(o, at, rotz, k=1.0):
    o.data.transform(Matrix.Translation(Vector(at)) @ Matrix.Rotation(rotz, 4, 'Z') @ Matrix.Scale(k, 4))
    return o

# spare wheel on the tail door with a cream cover, on a steel carrier bolted to the door. It sits just
# clear of the bumper and under the rear glass
SP_Z, SP_K = .765, .81
sy_ = hit_y(body, 0, SP_Z)
SP = (0, sy_ - .03 - WW / 2 * SP_K, SP_Z)
sp = tyre_parts('Spare', letters=False)
sp.append(lathe('SpareCover', (0, 0, 0), (1, 0, 0), [(.098, 0), (.098, .382), (.112, .378), (.13, .362), (.146, .336), (.152, .30), (.152, 0)], CREAM, seg=32))
sp.append(torus('SpareBand', .335, .008, (.146, 0, 0), CHROME, rot=(0, math.pi / 2, 0), seg=32, ring=5))
sp.append(torus('SparePin', .235, .0035, (.152, 0, 0), PAINT, rot=(0, math.pi / 2, 0), seg=40, ring=4))
sp.append(lathe('SpareBack', (0, 0, 0), (1, 0, 0), [(-.100, 0), (-.100, .235), (-.09, .235), (-.09, 0)], IRON, seg=32))
parts.append(place_wheel(join('SpareWheel', sp), SP, -math.pi / 2, SP_K))
for sx in (-1, 1):
    parts.append(box('SpareArm', (.045, .036, .44), (sx * .17, sy_ - .016, SP_Z - .02), IRON, bevel=.005))
    for bz in (SP_Z - .19, SP_Z + .15):
        parts.append(lathe('SpareBolt', (sx * .17, sy_ - .034, bz), (0, -1, 0), [(0, 0), (0, .009), (.006, .008), (.008, 0)], IRON, seg=6))
parts.append(box('SpareCross', (.39, .03, .05), (0, sy_ - .02, SP_Z), IRON, bevel=.005))
# tailpipe under the rear right corner, a little down-turned, with a sooty open end; Exhaust is where the game's puffs leave
TP = (.48, -1.66, .285)
parts.append(turned('Tailpipe', TP, (TP[0], REAR_Y - .06, TP[2] - .015), [(0, .026), (1, .026)], DARK, seg=10))
parts.append(turned('TailpipeTip', (TP[0], REAR_Y - .04, TP[2] - .014), (TP[0], REAR_Y - .10, TP[2] - .018), [(0, .03), (1, .033)], CHROME, seg=12))
parts.append(turned('TailpipeSoot', (TP[0], REAR_Y - .095, TP[2] - .018), (TP[0], REAR_Y - .1015, TP[2] - .018), [(0, .025), (1, .025)], UNDER, seg=12))
parts.append(box('TailpipeHanger', (.02, .02, .07), (TP[0], -1.74, TP[2] + .055), DARK))
empty('Exhaust', (TP[0], REAR_Y - .11, TP[2] - .018), root)
# fuel filler on the right rear quarter, clear of the wheel-arch flare: a rubber collar and a domed chrome cap with a grip
FC = surf(body, (2, -1.56, .875), (-1, 0, 0))
parts.append(lathe('FuelCollar', FC, (1, 0, 0), [(-.004, 0), (-.004, .05), (.004, .049), (.006, .044), (.006, 0)], SEAL, seg=16))
parts.append(lathe('FuelCap', FC, (1, 0, 0), [(.004, 0), (.004, .038), (.01, .037), (.016, .03), (.018, 0)], CHROME, seg=16))
parts.append(box('FuelCapGrip', (.008, .052, .011), (FC.x + .019, FC.y, FC.z), CHROME, bevel=.003))

# ---------------------------------------------------------------- inside: a cabin to sit in (car_cabin.py)
DRV = -.36                        # the driver's seat centre (left-hand drive)
exec(open(os.path.join(HERE, 'car_cabin.py'), encoding='utf8').read())
textured(ASH, 'walnut', .6, .3, col=0xCFA06A, dark=0xA0703E); textured(WALNUT_OUT, 'walnut', .5, .3, col=0x8A5432, dark=0x4E2E1A)
for nm in doors: cabin_uv(bpy.data.objects[nm + 'Panel'])
exec(open(os.path.join(HERE, 'car_chassis.py'), encoding='utf8').read())   # everything underneath
tub_paint(); bay_paint(); belly_paint()   # again: the cuts lose the slots added after the body's first ones

# ---------------------------------------------------------------- roof rack with a crate of firewood and two skis
RZ = TOP + .075
BARS = (-.32, -.74, -1.40)        # cross bars: the crate's skids rest on the first two, loaded supply crates on the last two
for sx in (-1, 1):
    parts.append(turned('RackRail', (sx * .58, .02, RZ), (sx * .58, -1.56, RZ), [(0, .018), (1, .018)], DARK, seg=8))
    for y in (.02, -1.56):
        parts.append(lathe('RackRailCap', (sx * .58, y, RZ), (0, 1 if y > 0 else -1, 0), [(-.002, 0), (-.002, .021), (.008, .018), (.014, 0)], DARK, seg=8))
    for y in (-.02, -1.52):
        # feet: a rubber pad on the roof, a tapered leg up to the rail and a clamp hooked under the rain gutter
        pz = surf(roof, (sx * .60, y, 3), (0, 0, -1)).z
        parts.append(box('RackPad', (.075, .07, .016), (sx * .60, y, pz + .004), SEAL, bevel=.004))
        parts.append(turned('RackFoot', (sx * .595, y, pz + .01), (sx * .58, y, RZ), [(0, .03), (.6, .022), (1, .02)], DARK, seg=8))
        gx = GT[0] + .025
        parts.append(box('RackClamp', (gx - .6 + .03, .04, .01), (sx * (.6 + gx + .03) / 2, y, pz + .012), IRON, bevel=.002))
        parts.append(box('RackClamp', (.01, .04, pz + .015 - (TOP - .085)), (sx * (gx + .03), y, (pz + .015 + TOP - .085) / 2), IRON, bevel=.002))
        parts.append(box('RackClamp', (.04, .04, .01), (sx * (gx + .015), y, TOP - .08), IRON, bevel=.002))
for y in BARS:
    parts.append(turned('RackBar', (-.58, y, RZ), (.58, y, RZ), [(0, .016), (1, .016)], DARK, seg=8))
    for sx in (-1, 1):   # each bar is clamped to the rails
        parts.append(box('RackBarClamp', (.045, .05, .045), (sx * .58, y, RZ), IRON, bevel=.006))
# the crate: two skids on the cross bars, a plank floor, corner posts, slatted sides of mixed planks with nail heads and
# iron corner plates, and real logs inside
CX, CY, CW, CL, CH = -.12, -.53, .66, .58, .26
SKID = .03
cz = RZ + .016 + SKID + .015      # the floor's middle: skids sit on the bars, the floor on the skids
for sx in (-1, 1):
    crate.append(box('CrateSkid', (.05, CL - .01, SKID), (CX + sx * .22, CY, RZ + .016 + SKID / 2), WOOD, bevel=.005))
crate.append(box('CrateFloor', (CW, CL, .03), (CX, CY, cz), WOOD, bevel=.004))
for sx in (-1, 1):
    for sy in (-1, 1):
        px, py = CX + sx * (CW / 2 - .02), CY + sy * (CL / 2 - .02)
        crate.append(box('CratePost', (.045, .045, CH), (px, py, cz + CH / 2), WOOD, bevel=.006))
        for zz, hh in ((cz + CH - .04, .06), (cz + .03, .06)):   # iron angle plates on the post's two outer faces
            crate.append(box('CrateCorner', (.008, .06, hh), (CX + sx * (CW / 2 + .007), py - sy * .012, zz), IRON, bevel=.002))
            crate.append(box('CrateCorner', (.06, .008, hh), (px - sx * .012, CY + sy * (CL / 2 + .007), zz), IRON, bevel=.002))
TONES = (WOODL, CRATEW, WOODL, WOOD)
for k in range(3):
    z = cz + .05 + k * .085
    for i, (sx, sy) in enumerate(((-1, 0), (1, 0), (0, -1), (0, 1))):
        m = TONES[(k * 2 + i) % len(TONES)]
        jz = ((k * 7 + i * 3) % 5 - 2) * .002          # planks never sit perfectly in line
        if sx:
            crate.append(box('CrateSlat', (.022, CL - .02, .06), (CX + sx * (CW / 2 - .005), CY, z + jz), m, bevel=.005))
            for sy2 in (-1, 1):
                crate.append(box('Nail', (.006, .009, .009), (CX + sx * (CW / 2 + .007), CY + sy2 * (CL / 2 - .02), z + jz + .012), IRON))
        else:
            crate.append(box('CrateSlat', (CW - .02, .022, .06), (CX, CY + sy * (CL / 2 - .005), z + jz), m, bevel=.005))
            for sx2 in (-1, 1):
                crate.append(box('Nail', (.009, .006, .009), (CX + sx2 * (CW / 2 - .02), CY + sy * (CL / 2 + .007), z + jz + .012), IRON))
logs = [(-.18, .00, .06, .065), (.0, .02, .06, .07), (.17, -.01, .06, .062), (-.09, .0, .17, .062), (.09, .01, .17, .066),
        (.0, -.02, .27, .06)]
log_obs = []
for (lx, ly, lz, r) in logs:
    a = (CX + lx, CY - CL / 2 + .04, cz + lz + .02)
    bb = (CX + lx, CY + CL / 2 - .04 + ly, cz + lz + .02)
    log_obs.append(turned('Log', a, bb, [(0, r), (.5, r * 1.04), (1, r)], BARK, seg=7, smooth=False)); crate.append(log_obs[-1])
    for e in (a, bb):
        crate.append(turned('LogEnd', (e[0], e[1] - .004, e[2]), (e[0], e[1] + .004, e[2]), [(0, r * .9), (1, r * .9)], LOGEND, seg=7, smooth=False))
# two straps, one over each cross bar: over the top log, down the crate's sides and round under the bar, so they tie the
# crate to the rack; a cam buckle on each
TL = (CX, cz + .27 + .02, .06 + .008)                         # the top log's centre (x, z) and the strap's radius round it
x0, x1 = CX - CW / 2 - .009, CX + CW / 2 + .009
ctop = cz + CH + .004
for y in BARS[:2]:
    under = RZ - .018
    path = [(x0, ctop), (x0, cz - .015), (CX - .2, under), (CX + .2, under), (x1, cz - .015), (x1, ctop)]
    path += [(TL[0] + math.cos(a) * TL[2], TL[1] + math.sin(a) * TL[2]) for a in (math.radians(d) for d in (25, 60, 90, 120, 155))]
    crate.append(strap_loop('Strap', path, y, .042, .006, STRAP))
    bxz = Vector((x1, cz + .17))
    crate.append(box('Buckle', (.012, .052, .045), (bxz.x + .009, y, bxz.y), CHROME, bevel=.003))
    crate.append(box('BuckleCam', (.008, .03, .02), (bxz.x + .017, y, bxz.y + .012), CHROME, bevel=.002))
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

# ---------------------------------------------------------------- the tail door opens: its own panel on a hinge pivot (Gate)
# The panel is the body's tail inside the shut lines, cut off at IN_Y (its inner face, lined with a vinyl card); the body
# keeps a frame round an opening into the cargo bay (car_cabin.py). It swings out to the right on the hinge barrels:
# Gate's +Z rotation (Godot rotation.y > 0) opens it. The spare, its carrier, the handle, the hinge leaves and the snow
# brush (clipped to the card) go with it.
IN_Y = -1.80
hy_ = hit_y(body, GATE_X + .02, .70) - .016
gk = box('GateKeep', (2 * GATE_X - SEAM, 1.0, GATE_Z1 - GATE_Z0 - SEAM), (0, IN_Y - .5, (GATE_Z0 + GATE_Z1) / 2), None)
gate_panel = dup(body, 'GatePanel'); boolean(gate_panel, gk, 'INTERSECT')
gc = box('GateOut', (2 * GATE_X + SEAM, 1.0, GATE_Z1 - GATE_Z0 + SEAM), (0, IN_Y - .5, (GATE_Z0 + GATE_Z1) / 2), None)
boolean(body, gc); kill(gk, gc)
OPEN_Z = (GATE_Z0 + .035, GATE_Z1 - .03)
gc = box('GateHole', (2 * (GATE_X - .03), .2, OPEN_Z[1] - OPEN_Z[0]), (0, IN_Y + .03, sum(OPEN_Z) / 2), None)
boolean(body, gc); kill(gc)
tub_paint(); bay_paint(); belly_paint()   # the cuts mix up the slots again: the cabin's floor came out in the body's mustard
paint(gate_panel, [(INT, lambda c, n: n.y > .7)])
smooth_by_angle(gate_panel, 35)
gp = [gate_panel]
gp.append(plump('GateCard', (2 * GATE_X - .07, .014, GATE_Z1 - GATE_Z0 - .07), (0, IN_Y + .007, (GATE_Z0 + GATE_Z1) / 2), VINYL, crown=.003, bevel=.008, cuts=1))
gp.append(stitch('GateCardStitch', [(-GATE_X + .06, IN_Y + .0145, GATE_Z0 + .06), (GATE_X - .06, IN_Y + .0145, GATE_Z0 + .06), (GATE_X - .06, IN_Y + .0145, GATE_Z1 - .06),
                                    (-GATE_X + .06, IN_Y + .0145, GATE_Z1 - .06), (-GATE_X + .06, IN_Y + .0145, GATE_Z0 + .06)], (0, 1, 0), lift=.001))
gp.append(turned('GatePull', (-GATE_X + .1, IN_Y + .03, .62), (-GATE_X + .1, IN_Y + .03, .78), [(0, .01), (.15, .012), (.85, .012), (1, .01)], DASH_PAD, seg=8))
for pz in (.62, .78):
    gp.append(turned('GatePullPost', (-GATE_X + .1, IN_Y + .014, pz), (-GATE_X + .1, IN_Y + .03, pz), [(0, .008), (1, .006)], CHROME, seg=8))
gp.append(box('GateLatch', (.05, .02, .03), (-GATE_X + .035, IN_Y + .02, .70), CHROME, bevel=.004))
for bx in (-.2, .2):   # two spring clips that hold the brush's handle to the card
    gp.append(box('BrushClip', (.022, .05, .036), (bx + .02, IN_Y + .04, .69), CHROME, bevel=.004))
moving = ('Spare', 'GateHingeLeaf', 'GateBolt', 'GateHandle', 'GateLock', 'GateKeyhole')
gp += [o for o in parts if o.name.split('.')[0].startswith(moving)]
parts[:] = [o for o in parts if o not in gp]
gate = empty('Gate', (GATE_X + .012, hy_, (GATE_Z0 + GATE_Z1) / 2), root)
GM = join('GateMesh', gp); smooth_by_angle(GM, 35); cabin_uv(GM); parent_keep(GM, gate)
brush = bpy.data.objects['SnowBrush']
brush.matrix_world = Matrix.Translation((.27, IN_Y + .07, .69)) @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X')   # bristles toward the card
parent_keep(brush, gate)

# ---------------------------------------------------------------- snow: roof (round the crate), hood, flares, bumper
# Every patch lies on the real surface under it (snow_sheet): thin, with ragged edges that taper off, never a white puck.
# roof: thicker toward the back where the crate breaks the wind, swept thin at the windscreen header and at the eaves,
# and thinner in the crate's shadow
def roof_fade(x, y):
    eave = max(0., abs(x) - (GT[0] - .14)) / .1
    front = max(0., y - (GT[1] - .32)) / .25
    shade = .35 if (abs(x - CX) < CW / 2 and abs(y - CY) < CL / 2) else 0
    return eave * .9 + front * .7 + shade
snow.append(snow_sheet('RoofSnow', [roof], -GT[0], GT[0], GT[2] + .02, GT[1] - .02, .03, .04, .3, 1.7, roof_fade, freq=2))
# hood: the engine's warmth has melted the middle; snow hangs on along the cowl and the outer edges
def hood_fade(x, y):
    warm = max(0., 1 - (x / .45) ** 2 - ((y - 1.25) / .4) ** 2) * .4
    return warm + max(0., y - 1.60) / .12 * .6 + .7 * sstep((abs(x) - .57) / .09) + .5 * sstep((HOOD[1] + .07 - y) / .06)   # thin at the shut lines, or it ends in a step
hood_snow = snow_sheet('HoodSnow', [hood_skin], -HOOD[0], HOOD[0], HOOD[1] + .02, HOOD[2] - .01, .024, .026, .3, 4.2, hood_fade, freq=1.8)
# a cap of snow on the logs, settled between them
crate.append(snow_sheet('CrateSnow', log_obs, CX - CW / 2 + .03, CX + CW / 2 - .03, CY - CL / 2 + .05, CY + CL / 2 - .05, .02, .032, .2, 7.3, nmin=.35, freq=2.5))
# drifts along the crests of the wings and the arch lips
for i, f in enumerate(flares):
    sx, sy = (-1, 1)[i // 2], (-1, 1)[i % 2]
    snow.append(snow_sheet('FlareSnow', [f, body], *sorted((sx * .70, sx * .985)), sy * WY - .42, sy * WY + .42, .014, .018, .10, 11.3 + i * 5.1,
                           lambda x, y: .9 * sstep((abs(y - sy * WY) - .22) / .2) + (.9 * sstep(((.80 if sy > 0 else .90) - abs(x)) / .09)), nmin=.72, freq=3))
rb = [o for o in parts if o.name.startswith('Bumper') and min((o.matrix_world @ Vector(c)).y for c in o.bound_box) < -1.8]
snow.append(snow_sheet('BumperSnow', rb, -.84, .84, REAR_Y - .13, REAR_Y + .02, .014, .016, -.12, 9.1, nmin=.6, freq=3))

# ---------------------------------------------------------------- wheels: chunky snow tyres with tread blocks, cream steelies
def make_wheel(name, sx, sy):
    at = (sx * WX, sy * WY, HZ)
    piv = empty(name, at, root)
    w = place_wheel(join(name + 'Mesh', tyre_parts(name) + rim_parts(name)), at, 0 if sx > 0 else math.pi)
    smooth_by_angle(w, 40)
    parent_keep(w, piv)
for nm, sx, sy in (('WheelFL', -1, 1), ('WheelFR', 1, 1), ('WheelBL', -1, -1), ('WheelBR', 1, -1)):
    make_wheel(nm, sx, sy)

# the bumpers stay their own meshes so a dent can fold them further than the body (dent zones, below)
def mid(o): return sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8
bpy.context.view_layer.update()
bumps = {}
for nm, front in (('BumperF', True), ('BumperR', False)):
    obs = [o for o in parts if o.name.startswith(('Bumper', 'Overrider', 'PlateF', 'PlateR', 'PlateBracket')) and (mid(o).y > 0) == front]
    for o in obs: parts.remove(o)
    if not front:
        for o in [o for o in snow if o.name.startswith('BumperSnow')]: snow.remove(o); obs.append(o)
    bumps[nm] = join(nm, obs); smooth_by_angle(bumps[nm], 35); parent_keep(bumps[nm], root)

def split_off(src, name, want, parent):
    """Every loose piece of `src` with a face that want(material name, centre) picks, as a mesh of its own."""
    out = dup(src, name); picked = []
    bm = bmesh.new(); bm.from_mesh(src.data); bm.faces.ensure_lookup_table(); ms = [m.name.split('.')[0] if m else '' for m in src.data.materials]; mw = src.matrix_world; seen = set(); take = set()
    for f in bm.faces:
        if f.index in seen: continue
        isle, todo = [], [f]; seen.add(f.index)
        while todo:
            g_ = todo.pop(); isle.append(g_)
            for v in g_.verts:
                for h in v.link_faces:
                    if h.index not in seen: seen.add(h.index); todo.append(h)
        if any(want(ms[g_.material_index], mw @ g_.calc_center_median()) for g_ in isle): take |= {g_.index for g_ in isle}
    bm.free()
    for o, keep in ((src, False), (out, True)):
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.index in take) != keep], context='FACES'); bm.to_mesh(o.data); bm.free()
        select_only(o); bpy.ops.object.material_slot_remove_unused()
    assert take, name; out.data.name = name; return out

# the lamps are stiff: their own meshes, which a dent moves whole
for nm, sx in (('LampL', -1), ('LampR', 1)):
    for part, names in ((nm, ('LampPod', 'IndicatorCup', 'Indicator')), ('HeadRing' + nm[-1], ('LampRing',)), ('TailLamp' + nm[-1], ('TailPod', 'TailBezel', 'TailReflector', 'TailInd')), ('TailLens' + nm[-1], ('TailLens',))):
        obs = [o for o in parts if o.name.startswith(names) and mid(o).x * sx > 0]
        for o in obs: parts.remove(o)
        lamp_ = join(part, obs); smooth_by_angle(lamp_, 35); cabin_uv(lamp_); parent_keep(lamp_, root)

# ---------------------------------------------------------------- join into a few meshes and export
B = join('Body', parts); smooth_by_angle(B, 35); cabin_uv(B)
for nm in doors: cabin_uv(bpy.data.objects[nm + 'Frame'])
GR = join('Grille', GRILLE); smooth_by_angle(GR, 35); cabin_uv(GR); parent_keep(GR, root)
G = join('Glass', glass)
C = finish_cabin(join('Cabin', cabin + rack))
S = join('Snow', snow)   # smooth: snow_sheet set it per face
for o in (B, G, C, S, WSH, RGL): parent_keep(o, root)
bpy.context.view_layer.update(); split_off(C, 'Lining', lambda m, c: c.y < -1.6 or (abs(c.x) > .74 and abs(c.y) < .6 and .4 < c.z < .9), root)   # what lies close behind the metal goes in with it
parent_keep(hood_snow, hood)
# the firewood crate rides on its own pivot (Cargo, at its floor) so the game can let it rock with the springs;
# CargoSlot is where a supply crate the keeper loads goes (a second stacks on the first)
cargo = empty('Cargo', (CX, CY, cz), root)
K = join('CargoCrate', crate); parent_keep(K, cargo)
empty('CargoSlot', (-.12, -1.14, RZ + .02), root)

# ---------------------------------------------------------------- dent zones (godot/scripts/car_dents.gd): every mesh a zone
# reaches gets a shape key of the zone's name (so lamps, grille, snow, trim and the smashed lamps crumple with the panel they
# sit on), one for each level of damage. The scratches are car_dents.gd's decals.
# A blunt knock along one axis: points near the struck face slide back, deeper ones less and less (a monotone ramp, so the
# layers of skin, lamp, snow and engine never cross). zone: outward axis, struck face's centre, half width, half height,
# how deep it reaches, over how long it fades in
NOSE, FLANK = (.62, .56), (.26, .05)
ZONES = {'front': ((0, 1, 0), (.18, 1.95, .66), .78, .46, *NOSE), 'rear': ((0, -1, 0), (-.3, -1.96, .66), .76, .46, *NOSE),
         'left': ((-.45, .89, 0), (-.74, 1.86, .68), .58, .46, *NOSE), 'right': ((.45, .89, 0), (.74, 1.86, .68), .58, .46, *NOSE),
         'rear_left': ((-.45, -.89, 0), (-.74, -1.86, .68), .58, .46, *NOSE), 'rear_right': ((.45, -.89, 0), (.74, -1.86, .68), .58, .46, *NOSE),
         'side_left': ((-1, 0, 0), (-.88, .02, .62), .78, .3, *FLANK), 'side_right': ((1, 0, 0), (.88, -.1, .62), .78, .3, *FLANK)}

# Each zone has a shape for each level (keys front_1, front_2, front_3): creased sheet metal. The face is broken into flat
# facets between scattered corners pushed in by uneven amounts; the panels are cut along the facets' edges (crease_cuts), so
# the folds are sharp and what lies between them stays flat. The levels share the corners: the same folds go deeper.
# level: how deep the middle goes, how uneven the corners are, how far the hood's own folds stand up
CORNER, FLANKS = [(.05, .032), (.115, .072), (.20, .105)], [(.026, .020), (.060, .042), (.105, .062)]
CREASED = {'front': [(.05, .030, .012), (.12, .075, .055), (.215, .115, .125)], 'rear': [(.045, .030), (.10, .068), (.175, .105)],
           'left': CORNER, 'right': CORNER, 'rear_left': CORNER, 'rear_right': CORNER, 'side_left': FLANKS, 'side_right': FLANKS}
GAP = {**{z: .17 for z in CREASED}, 'front': .19, 'hood': .23}      # m between corners
# what is stiff goes in whole, and the metal round it with it: the headlights, the tail lamps with their indicators, the spare, the tail door's hinges
LAMPS_ = [Vector((sx * LX, 1.93, .71)) for sx in (-1, 1)]; TAILS_ = [Vector((sx * .66, -1.93, .74)) for sx in (-1, 1)]
STIFF = {**{z: LAMPS_ for z in ('front', 'left', 'right')}, **{z: TAILS_ + [Vector((0, -1.88, .765))] + [Vector((GATE_X - .055, -1.89, z_)) for z_ in (.56, .84)] for z in ('rear', 'rear_left', 'rear_right')}, 'side_left': [], 'side_right': []}
# the wing tears up from the wheel arch at 3: a line on the side (y, z), its way, its length
TEARS = {}
for z_, sx, sy in (('left', -1, 1), ('right', 1, 1), ('rear_left', -1, -1), ('rear_right', 1, -1)):
    a_ = math.radians(47); d_ = Vector((0, sy * math.cos(a_), math.sin(a_)))
    TEARS[z_] = (sx, Vector((0, sy * WY, WZ)) + d_ * (ARCH + .046), d_, .20)

def torn(zone, p, side=0):
    """How the metal beside the tear gapes and curls out, on p's own side of it (or `side`, for a point on the line)."""
    sx, a, d, ln = TEARS[zone]; q = p - a; q.x = 0; t = q.dot(d); n = Vector((0, -d.z, d.y)); off = q.dot(n); side = side or (1 if off > 0 else -1)
    if p.x * sx < .66 or t > ln or t < .002: return Vector()
    k = (1 - max(0., t) / ln) * smooth(1 - abs(off) / .11) * smooth((t - .002) / .02)   # not the rubber lip, which the tear starts under
    return n * side * .026 * k + Vector((sx * (.055 if side > 0 else -.018) * k, 0, 0))

def facets(zone):
    """The scattered corners across a zone's face, [(u, v, unevenness -1..1)], and the triangles between them. 'hood' lies flat (x, y)."""
    from mathutils.geometry import delaunay_2d_cdt
    rng = random.Random(zone + '3'); g_ = GAP[zone]; pts = []; k = 0
    lo, hi = ((-1.3, -.8), (1.3, .8)) if zone != 'hood' else ((-1.0, .5), (1.0, 2.1))
    for i in range(int((hi[0] - lo[0]) / g_) + 1):
        for j in range(int((hi[1] - lo[1]) / g_) + 1):
            k += 1   # neighbours mostly go opposite ways, so every edge between them is a fold
            pts.append((lo[0] + (i + rng.uniform(-.34, .34)) * g_, lo[1] + (j + rng.uniform(-.34, .34)) * g_, (1 if (i + j) % 2 else -1) * rng.uniform(.35, 1.)))
    _, _, tris, *_ = delaunay_2d_cdt([Vector(p[:2]) for p in pts], [], [], 0, 1e-6)
    return pts, [tuple(t) for t in tris]
FACETS = {z: facets(z) for z in GAP}
NEAR_ = {}

def crease(zone, u, v, push):
    """push(corner) read off the flat facet that (u, v) lies in."""
    pts, tris = FACETS[zone]; cell = (zone, round(u / .05), round(v / .05))
    if cell not in NEAR_:   # the few facets over this 5 cm square
        cu, cv = cell[1] * .05, cell[2] * .05
        NEAR_[cell] = [t for t in tris if min(pts[i][0] for i in t) < cu + .03 and max(pts[i][0] for i in t) > cu - .03 and min(pts[i][1] for i in t) < cv + .03 and max(pts[i][1] for i in t) > cv - .03]
    for t in NEAR_[cell]:
        a, b, c = (pts[i] for i in t)
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9: continue
        x = ((b[1] - c[1]) * (u - c[0]) + (c[0] - b[0]) * (v - c[1])) / d; y = ((c[1] - a[1]) * (u - c[0]) + (a[0] - c[0]) * (v - c[1])) / d
        if x >= -1e-6 and y >= -1e-6 and x + y <= 1 + 1e-6: return x * push(a) + y * push(b) + (1 - x - y) * push(c)
    return 0.

def creased(zone, lvl, p, bumper=False):
    w, o, side = reach(zone, p); q = p.copy(); deep, rough = CREASED[zone][lvl - 1][:2]
    if w > 0:
        def push(u, v): return crease(zone, u, v, lambda c: deep * smooth(1.25 - math.hypot(c[0], c[1]) / .62) + rough * c[2])
        c0 = Vector(ZONES[zone][1]); ramp = smooth(((p - c0).dot(o) + ZONES[zone][4]) / ZONES[zone][5])   # the ramp alone keeps the layers from crossing
        by = min(1., w / max(ramp, 1e-6) * 1.5) * push(side.x * o.y - side.y * o.x, side.z); drop = 1.
        for hub in STIFF[zone]:
            out_, soft_ = (.27, .09) if zone in ('front', 'rear') and abs(hub.x) > .55 or hub.x == 0 else (.165, .05) if abs(hub.x) < .55 else (.21, .05) if hub.y > 0 else (.23, .06)
            near_ = smooth((out_ - math.hypot(p.x - hub.x, p.z - hub.z)) / soft_) if abs(p.y - hub.y) < .45 else 0
            if near_ > 0:
                hw, _, hs = reach(zone, hub); by += (min(1., hw * 1.5) * push(hs.x * o.y - hs.y * o.x, hs.z) - by) * near_; drop = min(drop, 1 - near_)
        q -= o * ramp * by; q.z -= .010 * lvl * w * drop
    if zone == 'front' and p.z > .78:   # the hood folds: hardest behind the grille, nothing at the cowl and the wings
        m = smooth((p.y - .85) / .45) * smooth((.80 - abs(p.x)) / .22) * smooth((1.90 - p.y) / .16)
        if m > 0: q.z += m * crease('hood', p.x, p.y, lambda c: CREASED['front'][lvl - 1][2] * (.45 + .75 * c[2]) * max(0., 1 - abs(c[1] - 1.42) / .5))
    if bumper:   # the bar kinks at the punch and its near end sags
        c = Vector(ZONES[zone][1])
        if abs(p.y - c.y) < .45:
            q -= o * .035 * lvl * max(0., 1 - abs(p.x - c.x) / .3); q.z -= .04 * lvl * smooth(p.x * (1 if c.x > 0 else -1) / .85)
    return q

def crease_cuts(bm, mw, inv, zone, back=-9.):
    """Cut a panel along the edges of the zone's facets, where the knock reaches it (not behind y `back`: the spare wheel)."""
    c0 = Vector(ZONES[zone][1]); o = Vector(ZONES[zone][0]).normalized(); ax = Vector((o.y, -o.x, 0)); R3 = inv.to_3x3()
    for z, axes, org, along, on in ((zone, (ax, Vector((0, 0, 1))), c0, o, lambda c, n: c.y > back and (abs(n.dot(o)) if zone == 'front' else n.dot(o)) > .3 and reach(zone, c)[0] > 0),
                                    ('hood', (Vector((1, 0, 0)), Vector((0, 1, 0))), Vector(), Vector((0, 0, 1)), lambda c, n: c.z > .78 and .85 < c.y < 1.9 and abs(c.x) < .8 and n.z > .3))[:2 if zone == 'front' else 1]:
        pts, tris = FACETS[z]; m3 = mw.to_3x3(); flat_ = {}
        def seen(f):
            if f not in flat_:
                qs = [mw @ v.co - org for v in f.verts]; flat_[f] = [Vector((q.dot(axes[0]), q.dot(axes[1]))) for q in qs]
            return flat_[f]
        pool = {f for f in bm.faces if on(mw @ f.calc_center_median(), m3 @ f.normal)}
        for i, j in {tuple(sorted((t[k], t[(k + 1) % 3]))) for t in tris for k in range(3)}:
            a, b = Vector(pts[i][:2]), Vector(pts[j][:2]); d = (b - a).normalized(); ln = (b - a).length; fs = []
            for f in pool:
                hits = [h - a for h in seen(f)]
                s_ = [h.x * -d.y + h.y * d.x for h in hits]
                if min(s_) > -1e-4 or max(s_) < 1e-4: continue
                t = [h.dot(d) for h in hits]
                if max(t) > 0 and min(t) < ln: fs.append(f)
            if not fs: continue
            w0 = org + axes[0] * a.x + axes[1] * a.y; no = axes[0] * -d.y + axes[1] * d.x
            for f in fs: pool.discard(f); flat_.pop(f, None)
            cut = bmesh.ops.bisect_plane(bm, geom=fs + list({e for f in fs for e in f.edges}) + list({v for f in fs for v in f.verts}), dist=1e-5, plane_co=inv @ w0, plane_no=(R3 @ no).normalized())
            new = {g_ for g_ in cut['geom'] if isinstance(g_, bmesh.types.BMFace)} | {f for v in cut['geom_cut'] if isinstance(v, bmesh.types.BMVert) for f in v.link_faces}
            for f in new: flat_.pop(f, None)
            pool |= {f for f in new if on(mw @ f.calc_center_median(), m3 @ f.normal)}

def tear_cut(bm, zone):
    """Cut the wing's skin along its tear and part it there. Closed until the metal bends (torn). -> {vertex: its side}"""
    sx, a, d, ln = TEARS[zone]; n = Vector((0, -d.z, d.y))
    def at(c): q = c - a; return q.y * d.y + q.z * d.z, q.y * n.y + q.z * n.z
    skin_ = lambda f: f.normal.x * sx > .3 and f.calc_center_median().x * sx > .68
    fs = [f for f in bm.faces if skin_(f) and max(at(v.co)[0] for v in f.verts) > 0 and min(at(v.co)[0] for v in f.verts) < ln]
    bmesh.ops.bisect_plane(bm, geom=fs + list({e for f in fs for e in f.edges}) + list({v for f in fs for v in f.verts}), dist=1e-5, plane_co=a, plane_no=n)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    es = [e for e in bm.edges if len(e.link_faces) == 2 and all(skin_(f) for f in e.link_faces) and all(abs(at(v.co)[1]) < 2e-4 and -.03 < at(v.co)[0] < ln for v in e.verts)]
    assert es, zone + ': no tear'
    keep = {v for e in bmesh.ops.split_edges(bm, edges=es)['edges'] for v in e.verts}
    return {v: 1 if sum(at(f.calc_center_median())[1] for f in v.link_faces) > 0 else -1 for v in keep}

def key_names(zone): return ['%s_%d' % (zone, l) for l in (1, 2, 3)]
def moved_by(key, p, bumper=False): return creased(key[:-2], int(key[-1]), p, bumper)

def smooth(t): t = max(0., min(1., t)); return t * t * (3 - 2 * t)

def reach(zone, p):
    """How hard the knock lands on p (0..1 across the face, times 0..1 in depth)."""
    o, c, rw, rh, deep0, fade = ZONES[zone]; o = Vector(o).normalized(); d = p - Vector(c)
    deep = d.dot(o); side = d - o * deep
    w = smooth(1.15 * (1 - math.sqrt((Vector((side.x, side.y)).length / rw) ** 2 + (side.z / rh) ** 2)))
    return w * smooth((deep + deep0) / fade), o, side

# where the number plates' lettering goes
for t, y0, z0, zs in (('F', FRONT_Y + .145, .40, ('front', 'left', 'right')), ('R', REAR_Y - .115, .27, ('rear', 'rear_left', 'rear_right'))):
    for z in zs:
        for k in key_names(z): empty('PlateDent_%s_%s' % (t, k), tuple(moved_by(k, Vector((0, y0, z0)), True)), root)

REFLECT = mat('LampBowl', 0x8C939B, .25); SHARD = mat('LampShard', 0xF3F1DE, .08); EDGE = mat('ShardEdge', 0xBFE3E0, .1)

def lens_cracks(zone, lvl, c, R, dome, seed, d, n=5):
    """A chipped lens: a bruise near the rim and a few cracks running from it over the glass, which stays in."""
    rng = random.Random(seed); ps = []; a0 = math.radians(rng.uniform(20, 70)); hub = Vector((math.cos(a0), math.sin(a0))) * R * .62
    def at(p): return c + Vector((p.x, d * (dome(min(1., p.length / R)) + .0008), p.y))
    for k in range(n):
        an = a0 + math.pi + (k - (n - 1) / 2) * (1.05 if n > 3 else .8) + rng.uniform(-.35, .35); reach_ = R * rng.uniform(.6, 1.7); p0 = hub; p = hub.copy(); w = .0024 * (R / .12) ** 1.6
        for i in range(12):
            q = p + Vector((math.cos(an), math.sin(an))) * R * .13; an += rng.uniform(-.32, .32)
            if q.length > R * .97 or (q - p0).length > reach_: break
            ps.append(turned('LensCrack', tuple(at(p)), tuple(at(q)), [(0, w), (1, w * .86)], EDGE, seg=4)); p = q; w *= .86
    for _ in range(9):
        p = hub + Vector((rng.gauss(0, .07), rng.gauss(0, .07))) * R
        ps.append(turned('Chip', tuple(at(p)), tuple(at(p + Vector((rng.uniform(-.06, .06), rng.uniform(-.06, .06))) * R)), [(0, .0032 * R / .12), (1, .001)], SHARD, seg=4))
    b = join('Broken_%s_%d' % (zone, lvl), ps); cabin_uv(b); parent_keep(b, root)

def broken_lamp(zone, sx, lvl):
    """The smashed headlight: an open silver reflector, a bare bulb (the Headlight material, so it still lights), the jagged
    teeth of the lens left in the rim with green-white broken edges, and one big piece hanging on. At 3 it is out of the wing,
    ring and all, and hangs on its wire."""
    rng = random.Random(7 + sx); c = Vector((sx * LX, 1.915, .71)); R = .124; ps = []
    def at(r, an, lift=0.):
        return c + Vector((math.cos(an) * r, .047 + .03 * math.sqrt(max(0., 1 - (r / .127) ** 2)) + lift, math.sin(an) * r))
    ps.append(lathe('Bowl', c, (0, 1, 0), [(.021, 0), (.022, .04), (.027, .075), (.034, .1), (.043, .122), (.036, .126)], REFLECT, seg=28))
    for r in (.052, .088):
        ps.append(torus('BowlStep', r, .0022, (c.x, c.y + .021 + .013 * (r / .09) ** 2 * 1.3, c.z), CHROME, rot=(math.pi / 2, 0, 0), seg=28, ring=4))
    ps.append(lathe('Socket', c, (0, 1, 0), [(.02, 0), (.02, .022), (.036, .018), (.04, 0)], CHROME, seg=12))
    ps.append(lathe('Bulb', c, (0, 1, 0), [(.036, 0), (.038, .012), (.05, .019), (.062, .015), (.07, 0)], HEAD, seg=14))
    def shard(pts):
        """A thick piece of lens: its face on the dome, its broken sides in the green-white of cut glass."""
        n = len(pts)
        vs = [tuple(at(r, an)) for r, an in pts] + [tuple(at(r, an, -.009)) for r, an in pts]
        o = mesh('Shard', vs, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], SHARD)
        o.data.materials.append(EDGE)   # closed, so the faces point out; the sides are the cut glass
        for f in o.data.polygons: f.material_index = 0 if f.loop_total == n and n > 4 else 1
        ps.append(o)
    # (start, end, how far in the tip reaches) round the rim, degrees from 3 o'clock: uneven teeth, gaps where the glass fell
    # out, and one big piece left across the bottom
    teeth = [(2, 34, .082), (34, 47, .108), (58, 101, .066), (101, 112, .103), (122, 168, .092), (168, 186, .112), (196, 222, .088)]
    for k, (a0, a1, tip) in enumerate(teeth):
        a0, a1 = math.radians(a0), math.radians(a1); am = a0 + (a1 - a0) * rng.uniform(.15, .85)
        shard([(R, a0), (R, (a0 + a1) / 2), (R, a1), (tip + .006 + rng.uniform(0, .014), a1 - (a1 - am) * .6), (tip, am)])
    big = [(R, math.radians(a)) for a in (226, 250, 275, 300, 325, 352)]
    big += [(.085, math.radians(345)), (.05, math.radians(318)), (.07, math.radians(300)), (.012, math.radians(282)), (.066, math.radians(252)), (.05, math.radians(238))]
    shard(big)
    for a, r in ((262, .048), (290, .075), (325, .085)):   # cracks running out to the rim
        ps.append(turned('LensCrack', tuple(at(.03, math.radians(285), .002)), tuple(at(R, math.radians(a), .002)), [(0, .0026), (1, .0007)], EDGE, seg=4))
    for o in ps: o.location.y += .006
    if lvl == 3:
        ps.append(dup(bpy.data.objects['HeadRing' + ('L' if sx < 0 else 'R')], 'Ring')); hub = Vector((sx * LX, 1.915, .71))
        ps.append(turned('Can', tuple(hub + Vector((0, -.045, 0))), tuple(hub + Vector((0, .01, 0))), [(0, .05), (.35, .095), (1, .128)], REFLECT, seg=28))
        hung = Matrix.Translation(hub + Vector((sx * .075, .085, -.115))) @ Matrix.Rotation(math.radians(-38), 4, 'X') @ Matrix.Rotation(math.radians(sx * 14), 4, 'Z') @ Matrix.Translation(-hub)
        bpy.context.view_layer.update()
        for o in ps: o.data.transform(hung @ o.matrix_world); o.parent = None; o.matrix_world = Matrix()
        ps.append(lathe('Socket', (hub.x, 1.926, hub.z), (0, 1, 0), [(0, 0), (0, .143), (.004, .146), (.007, .143), (.003, .136), (.0015, 0)], UNDER, seg=32))
        tail = hung @ (hub + Vector((0, -.045, 0)))
        for k, (x0, z0, m) in enumerate(((-.03, .055, DARK), (.02, .07, STRAP))):   # its two wires, from the socket over to its back
            a = Vector((hub.x + x0, 1.928, hub.z + z0)); pts = [a.lerp(tail, t) + Vector((0, .05, .035)) * math.sin(math.pi * t) for t in (i / 9 for i in range(10))]
            for u, v in zip(pts, pts[1:]): ps.append(turned('Wire', tuple(u), tuple(v), [(0, .0045), (1, .0045)], m, seg=6))
    b = join('Broken_%s_%d' % (zone, lvl), ps); smooth_by_angle(b, 30); cabin_uv(b); parent_keep(b, root)

def broken_tail(zone, sx):
    """The smashed tail lamp: its silver cup open, the bulb bare (the Taillight material, so it still lights), red teeth in the rim."""
    rng = random.Random(31 + sx); c = Vector((sx * .66, -1.93, .80)); ps = []
    ps.append(lathe('Bowl', c, (0, -1, 0), [(.0045, 0), (.0045, .030), (.006, .052), (.0085, .069), (.004, .071), (.004, 0)], REFLECT, seg=24))
    ps.append(lathe('Bulb', c, (0, -1, 0), [(.004, 0), (.004, .010), (.012, .016), (.022, .013), (.028, 0)], TAIL, seg=14))
    def at(r, an, lift=0.): return c + Vector((math.cos(an) * r, -.008 - .014 * math.sqrt(max(0., 1 - (r / .068) ** 2)) + lift, math.sin(an) * r))
    for a0, a1, tip in ((8, 30, .052), (47, 58, .060), (96, 128, .045), (196, 236, .022), (236, 262, .009), (262, 300, .030), (303, 322, .055)):
        a0, a1 = math.radians(a0), math.radians(a1); am = a0 + (a1 - a0) * rng.uniform(.2, .8)
        pts = [(.067, a0), (.067, (a0 + a1) / 2), (.067, a1), (tip + .005, a1 - (a1 - am) * .6), (tip, am)]; n = len(pts)
        o = mesh('Shard', [tuple(at(r_, an)) for r_, an in pts] + [tuple(at(r_, an, .006)) for r_, an in pts],
                 [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], RED)
        ps.append(o)
    b = join('Broken_%s_3' % zone, ps); smooth_by_angle(b, 30); cabin_uv(b); parent_keep(b, root)

RED = mat('TailShard', 0x8E1A16, .12)
for z_, sx in (('left', -1), ('right', 1)):
    lens_cracks(z_, 1, Vector((sx * LX, 1.915, .71)), .120, lambda t: .012 + .034 * math.sqrt(1 - t * t), 5 + sx, 1)
    broken_lamp(z_, sx, 2); broken_lamp(z_, sx, 3)
    lens_cracks('rear_' + z_, 2, Vector((sx * .66, -1.93, .80)), .066, lambda t: .001 + .019 * math.sqrt(1 - t * t), 15 + sx, -1, n=3)
    broken_tail('rear_' + z_, sx)

# the doors' wood comes off the skin as its own mesh, with a cracked one (2) and a splintered one (3) to swap in
RAW = mat('CarWoodRaw', 0xD8B27C, .8)
def break_out(o, pts, sx):
    """Cut a (y, z) outline out of a board; the broken edge is pale raw wood."""
    c = prism('Break', pts, *sorted((sx * .70, sx * 1.05)), RAW); mod = o.modifiers.new('b', 'BOOLEAN'); mod.operation = 'DIFFERENCE'; mod.object = c; mod.solver = SOLVER; mod.material_mode = 'TRANSFER'
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); kill(c)

def crack_line(rng, y0, y1, z0, w, n=16):
    """A thin crack along the grain, opening in the middle."""
    z = z0; mids = []
    for i in range(n + 1):
        t = i / n; z += rng.uniform(-.006, .006) + (.016 * rng.choice((-1, 1)) if rng.random() < .18 else 0); mids.append((y0 + (y1 - y0) * t, z, .0008 + w * math.sin(math.pi * t) ** .6 * rng.uniform(.6, 1.2)))
    return [(y, z + h) for y, z, h in mids] + [(y, z - h) for y, z, h in reversed(mids)]

def splinter_hole(rng, y0, y1, z0, z1):
    """A hole whose two ends run out in long uneven splinters along the grain."""
    n = 9; right_, left_ = [], []
    for i in range(n + 1):
        z = z0 + (z1 - z0) * i / n; e = 1 if i in (0, n) else 0   # the corners always run outward, or the outline would cross itself
        right_.append((y1 + rng.uniform(.02, .10) * (1 if e or i % 2 else -1), z)); left_.append((y0 - rng.uniform(.02, .10) * (1 if e or i % 2 else -1), z))
    top = [(y1 + (y0 - y1) * t, z1 + rng.uniform(-.007, .007)) for t in (.2, .4, .6, .8)]; low = [(y0 + (y1 - y0) * t, z0 + rng.uniform(-.007, .007)) for t in (.2, .4, .6, .8)]
    return right_ + top + left_[::-1] + low

def broken_wood(nm, sx, src, lvl):
    rng = random.Random(90 + lvl * 2 + sx); select_only(dup(src, 'Boards'))
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
    ps = list(bpy.context.selected_objects); mid_y = ZONES['side_left' if sx < 0 else 'side_right'][1][1]; out = []
    X = lambda y, z, t: sx * (skin(sx, y, z) + t)
    cuts = [crack_line(rng, mid_y - .33, mid_y + .30, .70, .0050), crack_line(rng, mid_y - .12, mid_y + .36, .60, .0038)]
    if lvl == 3: cuts = [splinter_hole(rng, mid_y - .13, mid_y + .15, .565, .745), crack_line(rng, mid_y - .40, mid_y - .12, .66, .0055), crack_line(rng, mid_y + .10, mid_y + .42, .775, .005)]
    y = mid_y + .06; cuts.append([(y - .012, .80), (y + .004, .825), (y - .010, .845), (y + .010, .872), (y + .010 + .008 * lvl, .872), (y + .002 + .008 * lvl, .842), (y + .012 + .008 * lvl, .826), (y + .008 * lvl, .80)])   # the top rail snaps
    for o in ps:
        me = o.data; zs = [v.co.z + o.matrix_world.translation.z for v in me.vertices]
        if min(zs) > .86: kill(o); continue   # the chrome strip: sprung, below
        for c in cuts: break_out(o, c, sx)
        if len(o.data.polygons): out.append(o)
        else: kill(o)
    ends = (DOOR[1] + .012, DOOR[0] - .012); held = (.45, .22)[lvl - 2]   # the strip still clipped at the front, its free end sprung out
    prev = None
    for i in range(29):
        t = i / 28; y = ends[1] + (ends[0] - ends[1]) * t; f = max(0., t - held) / (1 - held)
        p = Vector((X(y, .873, .006 + (.075, .19)[lvl - 2] * f ** 1.7), y + (.0, .10)[lvl - 2] * f ** 2, .873 - .035 * (lvl - 1) * f ** 1.5))
        if prev: out.append(turned('Bead', tuple(prev), tuple(p), [(0, .0062), (1, .0062)], CHROME, seg=8))
        prev = p
    if lvl == 3:   # splinters standing out of the broken ends
        for k in range(26):
            e = rng.choice((-1, 1)); y = mid_y + .01 + e * rng.uniform(.13, .20); z = rng.uniform(.57, .74); ln = rng.uniform(.04, .12)
            a = Vector((X(y, z, .006), y, z)); b = a + Vector((sx * rng.uniform(.004, .04), -e * ln, rng.uniform(-.014, .014)))
            out.append(turned('Splinter', tuple(a), tuple(b), [(0, rng.uniform(.0035, .0065)), (.5, .0035), (1, .0004)], rng.choice((RAW, RAW, WALNUT_OUT)), seg=4, smooth=False))
    b = join('%sWood_%d' % (nm, lvl), out); smooth_by_angle(b, 30); cabin_uv(b); parent_keep(b, doors[nm])

for nm, sx in (('DoorL', -1), ('DoorR', 1)):
    w_ = split_off(bpy.data.objects[nm + 'Panel'], nm + 'Wood', lambda m, c: m in ('CarAsh', 'CarWoodPanel', 'CarChrome'), doors[nm])
    for lvl in (2, 3): broken_wood(nm, sx, w_, lvl)

def mount(a, b, c): return [turned('Mount', tuple(a), tuple(b), [(0, .026), (1, .024)], DARK, seg=6), turned('Mount', tuple(b), tuple(c), [(0, .024), (.7, .021), (1, .006)], DARK, seg=6)]
ps = []   # and the rear bumper's
for sx in (-1, 1):
    a = creased('rear', 3, Vector((sx * .44, -1.68, .357))); b = creased('rear', 3, Vector((sx * .44, -1.80, .362))) + Vector((sx * .03, -.03, 0)); ps += mount(a, b, b + Vector((-sx * .025, -.05, -.04)))
m_ = join('Mount_rear_3', ps); smooth_by_angle(m_, 35); cabin_uv(m_); parent_keep(m_, root)

def broken_grille(lvl):
    """The grille after a knock, built where the nose now is: slats bend as stiff rods, snap with bare ends, or are gone."""
    rng = random.Random(60 + lvl); ps = []; put = lambda x, z, y=1.888: creased('front', lvl, Vector((x, y, z)))
    for i, (x, hh) in enumerate(SLATS):
        hurt = 1 - min(1., abs(x - .10) / (.10, .26, .42)[lvl - 1]); a, b = put(x, gz - hh), put(x, gz + hh); r = [(0, .0115), (1, .0115)]
        if hurt <= .05 or (lvl == 1 and hurt < .8):
            ps.append(turned('Slat', tuple(a), tuple(b), r, CHROME, seg=10)); continue
        if lvl == 3 and rng.random() < .35: continue                              # knocked right out
        at_ = rng.uniform(.35, .65); m = a.lerp(b, at_); kick = Vector((rng.uniform(-.045, .045), -.05 - .03 * lvl * hurt, rng.uniform(-.01, .01)))
        if lvl == 1:                                                                  # one bent bar, still whole
            k = m + Vector((.03, -.035, 0)); ps += [turned('Slat', tuple(a), tuple(k), r, CHROME, seg=10), turned('Slat', tuple(k), tuple(b), r, CHROME, seg=10)]; continue
        torn = [(0, .0115), (.93, .0115), (1, .003)]                                 # snapped: two stubs, pushed in, pulled thin at the break
        for end, frac in ((a, .42), (b, .42)):
            if rng.random() < .85: ps.append(turned('Slat', tuple(end), tuple(end.lerp(m, frac * 2 * rng.uniform(.6, 1.)) + kick * rng.uniform(.5, 1.)), torn, CHROME, seg=10))
    # the cross bar in stiff lengths, broken through at the punch on 2 and 3
    xs = [-GRW, -.2, -.02, .12, .26, GRW]
    for k, (x0, x1) in enumerate(zip(xs, xs[1:])):
        a, b = put(x0, gz, 1.905), put(x1, gz, 1.905)
        if lvl >= 2 and k == 2: b = a.lerp(b, .6) + Vector((0, -.03, -.05))
        if lvl == 3 and k == 3: a = b.lerp(a, .5) + Vector((0, .03, .035))
        ps.append(turned('GrilleBar', tuple(a), tuple(b), [(0, .014), (1, .014)], CHROME, seg=10))
    if lvl < 3:   # the badge hangs on, tilted; at 3 it is gone
        c = put(0, gz, 1.905); tilt = Vector((-.10 * lvl, 1, -.12 * lvl)).normalized()
        for nm, off, prof_, m in (('BadgeRim', -.005, [(0, 0), (0, .056), (.020, .056), (.028, .051), (.028, .046), (.020, .045), (.020, 0)], CHROME),
                                  ('BadgeEnamel', .010, [(0, 0), (0, .046), (.007, .045), (.010, .03), (.011, 0)], STRAP), ('BadgeDot', .017, [(0, 0), (0, .018), (.006, .017), (.010, .010), (.011, 0)], CHROME)):
            ps.append(lathe(nm, tuple(c + tilt * off), tuple(tilt), prof_, m, seg=32))
    if lvl == 3:   # what is left of the bumper's mounts: bent straps with torn ends
        for sx in (-1, 1):
            a = put(sx * .44, .415, 1.72); b = put(sx * .44, .415, 1.80) + Vector((sx * .05, .07, -.01)); c = b + Vector((-sx * .02, .05, -.045))   # off the ends of the frame rails
            ps += mount(a, b, c)
    g = join('Grille_front_%d' % lvl, ps); smooth_by_angle(g, 35); cabin_uv(g); parent_keep(g, root)
for l_ in (1, 2, 3): broken_grille(l_)

SKIP = ('Grille_', 'Mount_', 'Wheel', 'Spare', 'Cabin', 'Steer', 'Turn', 'Wiper', 'Brush', 'Cargo', 'Glass', 'Windshield', 'RearGlass', 'SidePane', 'WinSeal',
        'Axle', 'Knuckle', 'TieRod', 'Spring', 'Shock', 'Shaft')   # what moves under the car keeps its shape
bpy.context.view_layer.update()
skins = [o for o in root.children_recursive if o.type == 'MESH' and not o.name.startswith(SKIP)]
for o in skins:
    mw = o.matrix_world.copy(); inv = mw.inverted()
    mid_ = sum((mw @ Vector(b) for b in o.bound_box), Vector()) / 8
    rad = max((mw @ Vector(b) - mid_).length for b in o.bound_box)
    hit = [z for z in ZONES if (mid_ - Vector(ZONES[z][1])).length < rad + .9]
    if not hit: continue
    def near(co): return any(reach(z, co)[0] > 0 or (co - Vector(ZONES[z][1])).length < .7 or (z == 'front' and co.z > .78 and 1.0 < co.y < 1.75) for z in hit)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4 and any(near(mw @ v.co) for v in f.verts)])
    fine = .04 if o.name.startswith('Door') else .075   # the doors' thin wood panels must fold with the skin under them, not sink in it
    for _ in range(8):
        es = [e for e in bm.edges if (mw @ e.verts[0].co - mw @ e.verts[1].co).length > fine
              and (near(mw @ e.verts[0].co) or near(mw @ e.verts[1].co) or near(mw @ (e.verts[0].co + e.verts[1].co) / 2))]
        if not es: break
        bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True)
    sheet = o.name in ('Body', 'HoodPanel', 'GateMesh') or o.name.startswith(('DoorLPanel', 'DoorRPanel', 'DoorLWood', 'DoorRWood')); sides = {}
    if sheet:
        for z in hit: bm.faces.ensure_lookup_table(); crease_cuts(bm, mw, inv, z, REAR_Y - .02 if o.name == 'GateMesh' else -9.)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    if o.name == 'Body':
        rips = {z: tear_cut(bm, z) for z in TEARS}; bm.verts.index_update()
        sides = {v.index: k for rip in rips.values() for v, k in rip.items()}
    bm.to_mesh(o.data); bm.free()
    if o.name.startswith('Door'): smooth_by_angle(o, 30)   # flat faces cut small would shade as a checkerboard once bent
    wood = {i for f in o.data.polygons if o.material_slots and o.material_slots[f.material_index].material in (ASH, WALNUT_OUT, RAW) for i in f.vertices}
    leaves = {i for f in o.data.polygons if o.name == 'GateMesh' and o.material_slots[f.material_index].material == IRON for i in f.vertices if (mw @ o.data.vertices[i].co).x > .36}
    lamp = o.name.startswith(('Lamp', 'Head', 'TailLamp', 'TailLens', 'Broken_'))
    def pushed(z, i, p):
        if o.name == 'GateMesh' and p.y < REAR_Y - .02:   # the spare on the tail door rides in whole
            return p + moved_by(z, STIFF['rear'][2]) - STIFF['rear'][2]
        if o.name == 'GateMesh' and i in leaves:   # so do its hinge leaves
            hub = min(STIFF['rear'][3:], key=lambda h: abs(h.z - p.z)); return p + moved_by(z, hub) - hub
        if lamp:
            hub = (LAMPS_ if mid_.y > 0 else TAILS_)[mid_.x > 0]; return p + moved_by(z, hub) - hub
        q = moved_by(z, p, o.name.startswith('Bumper'))
        if z.startswith('side') and ('Wood' in o.name or i in wood): q += Vector(ZONES[z[:-2]][0]) * .01 * min(1., (q - p).length / .03)
        if o.name == 'GateMesh' and p.y > IN_Y - .012: q -= Vector(ZONES[z[:-2]][0]).normalized() * .085 * min(1., (q - p).length / .1)   # its flat lining keeps clear of the folds
        if o.name == 'Body' and z[-1] == '3' and z[:-2] in TEARS: q += torn(z[:-2], p, sides.get(i, 0))
        return q
    moved = {}; rest = [v.co.copy() for v in o.data.vertices]
    for z in hit:
        on = [i for i, co in enumerate(rest) if lamp or o.name.startswith(('Gate', 'Bumper')) or (z == 'front' and (mw @ co).z > .78) or reach(z, mw @ co)[0] > 0]
        for k in key_names(z):
            cos = list(rest)
            for i in on: cos[i] = inv @ pushed(k, i, mw @ rest[i])
            if any((cos[i] - rest[i]).length > .004 for i in on): moved[k] = cos
    if not moved: continue
    o.shape_key_add(name='Basis', from_mix=False)
    for z, cos in moved.items():
        k = o.shape_key_add(name=z, from_mix=False)
        for i, co in enumerate(cos): k.data[i].co = co
        k.value = 0
    hard = list(moved.items())
    if sheet:   # the folds shade sharp when bent, while the whole panel keeps its smooth normals
        me = o.data; kept = [n.vector.copy() for n in me.corner_normals]
        seam = {}   # a closed tear must not show: both sides keep the one normal they had
        for l in me.loops:
            if l.vertex_index in sides: seam.setdefault(tuple(round(c, 4) for c in me.vertices[l.vertex_index].co), []).append(l.index)
        for ls in seam.values():
            n = sum((kept[i] for i in ls), Vector()).normalized()
            for i in ls: kept[i] = n
        faces_of = {}
        for f in me.polygons:
            for e in f.edge_keys: faces_of.setdefault(e, []).append(f)
        def flat(f, cos):
            vs = [cos[i] for i in f.vertices]; n = Vector()
            for a, b in zip(vs, vs[1:] + vs[:1]): n += a.cross(b)
            return n.normalized() if n.length > 1e-12 else None
        for e in me.edges:
            fs = faces_of.get(e.key, [])
            if len(fs) != 2 or e.use_edge_sharp: continue
            c = mw @ ((me.vertices[e.vertices[0]].co + me.vertices[e.vertices[1]].co) / 2)
            lamp_d = min((math.hypot(c.x - h.x, c.z - h.z) for h in LAMPS_ + TAILS_ if abs(c.y - h.y) < .43), default=9.)
            if lamp_d < .19: continue   # the metal drawn in round a lamp is a smooth dish
            for key, cos in hard:
                if lamp_d < .30 and key.startswith(('front', 'rear_1', 'rear_2', 'rear_3')): continue
                a, b = flat(fs[0], cos), flat(fs[1], cos)
                if a and b and a.angle(b) > math.radians(13) and a.angle(b) > fs[0].normal.angle(fs[1].normal, 0) + math.radians(8): e.use_edge_sharp = True; break
        me.normals_split_custom_set([tuple(n) for n in kept])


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
             'cockpit': (-.36, -.36, 1.27), 'cockpit_wide': (.3, -1.3, 1.4), 'dash': (.1, -.25, 1.15), 'cabin_top': (0, -.5, 1.44), 'dials': (-.35, .08, 1.02), 'wipers_up': (.6, 2.6, 2.1), 'wipers_side': (-1.4, .9, 1.35), 'wipers_in': (-.36, -.36, 1.27),
             'rear': (0, -6.8, 1.2), 'crate': (-1.9, .3, 2.5), 'mirror': (-1.5, 1.5, 1.35), 'fuel': (2.3, -2.4, 1.1), 'spare': (-1.7, -3.7, 1.2),
             'gate': (1.6, -4.0, 1.5), 'bay': (-.2, -3.0, 1.35), 'tells': (-.36, -.2, 1.1), 'visor': (-.2, -.5, 1.05), 'bench': (0, .2, 1.1),
             'handle': (-1.6, .5, 1.1), 'hoodsnow': (-1.2, 3.0, 2.0), 'roofsnow': (-2.2, -2.8, 2.9)}
    targets = {'wheel': (-.8, 1.2, .45), 'door': (-.4, -.2, 1.0), 'hood': (0, 1.1, .7), 'wipers': (-.2, .3, 1.2), 'rearwiper': (0, -1.7, 1.2), 'engine': (0, 1.12, .72), 'engine2': (0, 1.15, .7), 'engine3': (0, 1.42, .72),
               'cockpit': (-.36, 1.0, 1.08), 'cockpit_wide': (-.3, .4, .95), 'dash': (-.2, .3, .9), 'cabin_top': (0, -.45, .4), 'dials': (-.35, .27, .905), 'wipers_up': (-.2, .3, 1.2), 'wipers_side': (-.4, .3, 1.15), 'wipers_in': (-.2, .6, 1.2),
               'rear': (0, 0, .8), 'crate': (-.12, -.53, 1.75), 'mirror': (-.95, .52, 1.08), 'fuel': (.87, -1.56, .88), 'spare': (0, -1.95, .75),
               'gate': (0, -1.7, .7), 'bay': (0, -1.65, .5), 'tells': (-.36, .27, .9), 'visor': (-.2, -.1, 1.45), 'bench': (0, -1.3, .7),
               'handle': (-.86, -.25, .92), 'hoodsnow': (0, 1.15, .9), 'roofsnow': (0, -.8, 1.5)}
    WIPER_REST = {wn: tuple(bpy.data.objects[wn].rotation_euler) for wn in ('WiperL', 'WiperR', 'WiperRear')}
    for k, loc in views.items():
        cam.location = loc
        tg = Vector(targets.get(k, (0, 0, .85)))
        cam.rotation_euler = (tg - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        if k == 'door': doors['DoorL'].rotation_euler = (0, 0, -1.0)
        if k in ('gate', 'bay'): gate.rotation_euler = (0, 0, 1.75)
        if k.startswith('wipers_'):
            for wn, sg in (('WiperL', -1), ('WiperR', -1), ('WiperRear', 1)):
                w = bpy.data.objects[wn]; w.rotation_euler = (w.rotation_euler.x, 0, 0)
                bpy.context.view_layer.update()
                w.matrix_world = w.matrix_world @ Matrix.Rotation(sg * (1.5 if k != 'wipers_side' else .7), 4, 'Z')
        cam.data.lens = 24 if k in ('wipers_in', 'bench', 'visor') else 18 if k.startswith('cockpit') or k in ('dash', 'cabin_top') else 50
        if k.startswith('engine') or k == 'hood': hood.rotation_euler = (1.0, 0, 0)
        sc.render.filepath = os.path.join(PREVIEW, 'car_' + k + '.png'); bpy.ops.render.render(write_still=True)
        for wn in ('WiperL', 'WiperR', 'WiperRear'):
            w = bpy.data.objects[wn]; w.rotation_euler = WIPER_REST[wn]
        doors['DoorL'].rotation_euler = (0, 0, 0); hood.rotation_euler = (0, 0, 0); gate.rotation_euler = (0, 0, 0)
    kill(ground)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for c in root.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'keeper_car.glb'), export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_cameras=False, export_lights=False)
tris = sum(len(o.data.loop_triangles) if (o.data.calc_loop_triangles() or True) else 0 for o in root.children_recursive if o.type == 'MESH')
print('CAR_OK tris', tris, {o.name: len(o.data.loop_triangles) for o in root.children_recursive if o.type == 'MESH'})
