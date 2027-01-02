"""
The keeper's own car for Godot 2.0: an early-eighties pickup, blue over cream, with a chrome pinstripe, a satin egg-crate nose
and square lamps, tow mirrors, a ribbed bed with tube rails, cream steel wheels, and snow on the roof, the hood and in the bed.

  blender.exe -b --factory-startup --python build_car.py -- <out_dir> [--draft <file.blend> [--dents]]

<out_dir> is normally godot/assets/models; writes keeper_car.glb. Metres, Blender Z up, front toward Blender +Y (Godot -Z).
--draft saves a .blend to look at instead (about 40 s; with --dents the crash shapes too, about 2 min).
Guest cars keep Town_car (build_town.py).

Node contract (drive_car.gd):
  WheelFL/FR/BL/BR  pivots at the wheel centres (x +-.81, y 1.20 and -1.70, z .35; tyre radius .38). The game copies each
                    VehicleWheel3D transform onto them, so they follow suspension, steering and spin.
  DoorL / DoorR     hinge pivots at each door's front edge (swing outward: Godot rotation.y < 0 for DoorL).
  DoorLTrim(_2/_3)  the door's mouldings, whole, sprung and snapped (car_dents.gd swaps them).
  HeadL/HeadR, TailL/TailR  light markers at the lamp lenses. Lens materials are named Headlight and Taillight.
  Gate              the tailgate's hinge along its foot; drops with +X rotation (Godot rotation.x > 0). SnowBrush rides on it
                    (clipped inside). TrunkSlot0..3 on the bed's floor; CargoSlot where loaded supply crates sit.
  EngineBlock/Breath/Tray/Front/Round, and AirLid, Fan, LeadOn, LeadBoot, BattClamp, Wrench, Ice0..4, which move: build_clay_engine.py.
  TurnStalk, TurnTellL/R, BeamTell, IndicatorL/R lens materials: car_cabin.py and car_fittings.py.
  Hood              hinge pivot at the cowl (rear edge of the hood); opens with +X rotation (Godot rotation.x > 0).
  WiperL/WiperR     wiper pivots: local Z (Godot Y) is the glass's normal, the blade lies along local +X.
  Windshield, RearGlass    their own meshes with UVs (u across, v up) for the snow on the glass.
  SpareWheel        slung under the bed behind the rear axle.
  PlateTextF/PlateTextR    the faces of the number plates, where the car's name goes.
  SteerWheel, NeedleSpeed, NeedleFuel, DriverEye, and the GaugeFace / RadioDial / DomeLens materials: car_cabin.py.
  AxleF/AxleR, Knuckle.., TieRod, Spring.., Shock.., Shaft..  the moving parts underneath: car_chassis.py.
  Body, Cabin, Chassis meshes. The outer skin is car_shell.py, the bed car_bed.py, everything bolted on car_fittings.py; the
  collider in drive_car.tscn follows them and the greenhouse below.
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
DRAFT = ARGS[ARGS.index('--draft') + 1] if '--draft' in ARGS else None   # save a .blend to look at instead of the game's model, before the crash shapes unless --dents
bpy.ops.wm.read_homefile(use_empty=True)   # not a factory reset: that would drop the MCP add-on when this runs in a live Blender

SOLVERS = [i.identifier for i in bpy.types.BooleanModifier.bl_rna.properties['solver'].enum_items]
SOLVER = 'EXACT' if 'EXACT' in SOLVERS else SOLVERS[0]

# ---------------------------------------------------------------- materials
PAINT = mat('CarPaintBlue', 0x5B8CAA, .5)
CREAM = mat('CarBandCream', 0xEFE4CE, .55)
DARK = mat('CarRubber', 0x2A2826, .85)
UNDER = mat('CarUnder', 0x1C1B1C, .95)
RECESS = mat('CarRecess', 0x2B2C2F, .8)   # the dark pockets round the lamps
CHROME = mat('CarChrome', 0xCDCAC4, .3)
SATIN = mat('CarSatin', 0xB9B4AA, .42)   # bumpers, grille, mirrors, rails: brushed, not mirror bright
MIRROR = mat('CarMirrorGlass', 0x9FB4C2, .12)
TIRE = mat('Tire', 0x232226, .92)
STEEL = mat('CarWheelCream', 0xEDE0C8, .5)
INT = mat('CarInterior', 0x3B2E28, .9)
LINING = mat('CarLining', 0xCFC3A8, .9)
SEAT = mat('CarSeat', 0x8B7461, .8)
STRAP = mat('CarStrap', 0xB0332A, .8)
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
SEAMC = mat('CarSeam', 0xA89F8E, .8)         # a pressed shut line in the cream
IRON = mat('CarIron', 0x3A3633, .55)         # dark painted steel
# a thin clear coat on the paint (glTF exports the coat as KHR_materials_clearcoat)
_pb = PAINT.node_tree.nodes.get('Principled BSDF')
for k, v in (('Coat Weight', .2), ('Coat Roughness', .2)):
    if k in _pb.inputs: _pb.inputs[k].default_value = v
for m_, v_ in ((IRON, .5), (CHROME, .7), (SATIN, .55), (MIRROR, .7)): m_.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = v_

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
    if cutter.data.materials and cutter.data.materials[0]: mod.material_mode = 'TRANSFER'   # the cut faces take the cutter's own material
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
CAB = .21                                          # the cab, the bed and the engine ride this much higher than the frame: car_cabin.py and car_engine.py are written in the cab's own heights
AY = {1: 1.20, -1: -1.70}                          # the axles
WX, WZ, WR, WW = .81, .38, .38, .22               # wheel centre (x, z), tyre radius and width
LIFT = .03                                         # she rides this high on her springs: the hubs rest that far below the arches' centres
HZ = WZ - LIFT                                     # ...so here, and the ground is at z -LIFT (the wheel mounts in drive_car.tscn)
WELL = .635                                        # the wheel wells' inner walls, |x|: room for the coil-overs beside the tyres
HW = .94                                           # body half width
BELT = 1.0 + CAB                                   # beltline: top of the body and the bed, bottom of the greenhouse
TOP = 1.54 + CAB                                   # roof
GAP_Y = -.835                                      # the cab ends and the bed begins
# greenhouse: bottom (half width, front y, rear y) at BELT, top at TOP
GB = (.80, .50, -.822)
GT = (.68, -.02, -.778)
def g_front(z): return GB[1] + (z - BELT) / (TOP - BELT) * (GT[1] - GB[1])
def g_rear(z): return GB[2] + (z - BELT) / (TOP - BELT) * (GT[2] - GB[2])
def g_side(z): return GB[0] + (z - BELT) / (TOP - BELT) * (GT[0] - GB[0])
DOOR = (.44, -.66, .425)         # door: front edge y, rear edge y, bottom z (top is the beltline)
DRV = -.36                       # the driver's seat centre (left-hand drive)

root = empty('Keeper_car', (0, 0, 0))
parts, glass, cabin, snow = [], [], [], []

exec(open(os.path.join(HERE, 'car_shell.py'), encoding='utf8').read())

# ---------------------------------------------------------------- lower body
body = body_shell('BodyShell', PAINT, CREAM)
skin = make_skin(body)            # the uncut side surface: skin(side, y, z) -> |x|
for sy in (1, -1):
    for sx in (1, -1): c = well_cut(sx, sy); boolean(body, c); kill(c)
exec(open(os.path.join(HERE, 'car_bed.py'), encoding='utf8').read())

# doors: a slab of the body's side becomes the door, and the body keeps a dark recess behind it
def door_slabs(side):
    x0, x1 = (-1.2, -.755) if side < 0 else (.755, 1.2)
    big = box('DoorCut', (x1 - x0, DOOR[0] - DOOR[1], 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + .6), INT)
    gap = .0035
    small = box('DoorKeep', (x1 - x0, DOOR[0] - DOOR[1] - 2 * gap, 1.2), ((x0 + x1) / 2, (DOOR[0] + DOOR[1]) / 2, DOOR[2] + gap + .6), INT)
    return big, small

# trims that cross the doors are split with them
trims = mouldings(-1) + mouldings(1)
def span(o): vs = [v.co for v in o.data.vertices]; return vs[0].x, min(v.y for v in vs), max(v.y for v in vs)

doors = {}
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    big, small = door_slabs(side)
    hinge = empty(nm, (side * .925, DOOR[0], .80), root)
    d = dup(body, nm + 'Skin'); boolean(d, small, 'INTERSECT'); pieces = [d]
    for t in list(trims):
        tx, ty0, ty1 = span(t)
        if tx * side > 0 and ty0 < DOOR[0] and ty1 > DOOR[1]:
            td = dup(t, t.name + 'D'); boolean(td, small, 'INTERSECT'); boolean(t, big); pieces.append(td)
    boolean(body, big)
    kill(big, small)
    dd = join(nm + 'Panel', pieces); smooth_by_angle(dd, 35); parent_keep(dd, hinge)
    doors[nm] = hinge
smooth_by_angle(body, 35)

# hood: the top of the nose lifts on a hinge at the cowl (Hood pivot, opens with +X rotation), its underside pressed into a cross of
# ribs. Under it the bay, in the body's paint as they all were, open between the frame rails for the clay straight six (car_engine.py).
HOOD = (VALLEY, .585, 1.90, 1.092)    # half width, rear (hinge) y, front y (over the nose's edge), cut height
gap = .0035
hood_big = box('HoodCut', (2 * HOOD[0], HOOD[2] - HOOD[1], .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + .25), PAINT)
hood_small = box('HoodKeep', (2 * (HOOD[0] - gap), HOOD[2] - HOOD[1] - 2 * gap, .5), (0, (HOOD[1] + HOOD[2]) / 2, HOOD[3] + gap + .25), PAINT)
hood_skin = dup(body, 'HoodPanel'); boolean(hood_skin, hood_small, 'INTERSECT')
boolean(body, hood_big); kill(hood_big, hood_small)
BAY = (.62, .70, 1.66, .56 + CAB)     # the engine bay well: half width, rear y, front y, floor z
well = box('BayCut', (2 * BAY[0], BAY[2] - BAY[1], HOOD[3] - BAY[3] + .02), (0, (BAY[1] + BAY[2]) / 2, (HOOD[3] + BAY[3]) / 2 + .01), PAINT)
boolean(body, well); kill(well)
well = box('BayOpen', (.77, .905, .10), (0, 1.1925, BAY[3] - .01), UNDER); boolean(body, well); kill(well)
c = box('HoodHollow', (1.30, 1.02, .034), (0, 1.190, HOOD[3] + gap + .001), UNDER, bevel=.010); boolean(hood_skin, c); kill(c)
ribs = [hood_skin]
for (x0, y0), (x1, y1), w in (((-.63, .70), (.63, 1.68), .085), ((.63, .70), (-.63, 1.68), .085), ((0, .69), (0, 1.69), .070), ((-.64, 1.19), (.64, 1.19), .060)):
    d = Vector((x1 - x0, y1 - y0)); mid = ((x0 + x1) / 2, (y0 + y1) / 2); a = math.atan2(d.y, d.x)
    ribs.append(box('HoodRib', (d.length, w, .018), (*mid, HOOD[3] + gap + .0105), PAINT, rot=(0, 0, a), bevel=.006))
    for t in (-.40, -.31, -.22, .22, .31, .40):   # the slots pressed through them
        p = Vector(mid) + d * t; ribs.append(box('HoodSlot', (.045, .016, .002), (p.x, p.y, HOOD[3] + gap + .0012), UNDER, rot=(0, 0, a)))
ribs.append(turned('HoodBoss', (0, 1.19, HOOD[3] + gap + .018), (0, 1.19, HOOD[3] + gap), [(0, .105), (.6, .100), (1, .088)], PAINT, seg=28))
hood_skin = join('HoodPanel', ribs)
hood = empty('Hood', (0, HOOD[1], BELT), root)
smooth_by_angle(hood_skin, 35); parent_keep(hood_skin, hood)
parts += [body] + trims

# the blue lips round the wheel openings, each with its chrome moulding (car_shell.py)
flares = []
for sx in (-1, 1):
    for sy in (-1, 1):
        lip_, bead_ = arch_lip(sx, sy, PAINT); flares.append(lip_); parts += [lip_, bead_]

# ---------------------------------------------------------------- greenhouse: a hollow shell with window openings
outer = frustum('Greenhouse', BELT - .01, TOP, GB[0], GT[0], GB[1], GB[2], GT[1], GT[2], PAINT)
bevel(outer, .06, seg=6, angle=30)
t = .045
inner = frustum('GHin', BELT - .3, TOP - t, g_side(BELT - .3) - t, GT[0] - t, g_front(BELT - .3) - t * 1.3, g_rear(BELT - .3) + t,
                g_front(TOP - t) - t * 1.3, g_rear(TOP - t) + t, None)
boolean(outer, inner); kill(inner)
Z0, Z1 = BELT + .055, TOP - .085          # the windscreen's opening, bottom and top
D0, D1 = BELT + .042, TOP - .108          # the doors'
R0, R1 = BELT + .060, TOP - .100          # the rear window's
DWIN = [(g_front(D0) - .135, D0), (g_front(D1) - .135, D1), (DOOR[1] + .075, D1), (DOOR[1] + .075, D0)]
c = prism('WinCut', rounded(DWIN, .045), -1.2, 1.2, None); boolean(outer, c); kill(c)
ws = [(g_front(Z0) + .25, Z0 - .01), (g_front(Z0) - .25, Z0 - .01), (g_front(Z1 + .02) - .25, Z1 + .02), (g_front(Z1 + .02) + .25, Z1 + .02)]
c = prism('WsCut', ws, -.62, .62, None); boolean(outer, c); kill(c)
rw = [(g_rear(R0) + .25, R0), (g_rear(R0) - .25, R0), (g_rear(R1) - .25, R1), (g_rear(R1) + .25, R1)]
c = prism('RwCut', rw, -.60, .60, None); boolean(outer, c); kill(c)
def shell_paint(o):
    CC = Vector((0, -.2, BELT + .27))
    paint(o, [(LINING, lambda c, n: n.dot(c - CC) < 0 and (n.z > -.9 or c.z > TOP - .1)), (INT, lambda c, n: n.z < -.9)])
shell_paint(outer)
smooth_by_angle(outer, 35)
# the doors' window frames: the slice of the shell over each door (front edge along the A-pillar, top just under
# the rain gutter) is cut off and hinged with the door, the same way door_slabs cuts the lower door from the body
GH_ZT = TOP - .060
def gh_front(z): return g_front(z) - .07
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    x0, x1 = (-1.2, -.56) if side < 0 else (.56, 1.2)
    zb, gap = BELT - .03, .0035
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
parts.append(box('RearSill', (1.46, .040, .060), (0, GB[2] + .022, BELT + .008), PAINT))   # closes the gap under the rear glass, where the cabin's tub reaches the wall
parts.append(box('CowlSill', (1.590, .072, .100), (0, .480, BELT - .046), PAINT, bevel=.010))   # and under the windscreen, down to the cowl
for sx in (-1, 1): parts.append(box('SideSill', (.040, DOOR[1] - GB[2] - .006, .026), (sx * .776, (DOOR[1] + GB[2]) / 2, BELT + .001), PAINT, bevel=.005))   # and down the sides behind the doors
parts += [outer, roof]

# glass panes sit in the middle of the shell wall
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    pts = rounded(DWIN, .045); vs = [(sx * (g_side(z) - t * .5), y, z) for (y, z) in pts]
    parent_keep(mesh('SidePane', vs, [tuple(range(len(vs)))], GLASS), doors[nm])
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
RGL = pane_uv(front_pane(-.62, .62, R0 - .01, R1 + .01, g_rear, .025, 'RearGlass'), -.62, .62, R0 - .01, R1 + .01)
print('PANES', [round(v, 4) for v in (1.28, math.hypot(Z1 - Z0 + .05, g_front(Z1 + .03) - g_front(Z0 - .02)), 1.24, math.hypot(R1 - R0 + .02, g_rear(R1 + .01) - g_rear(R0 - .01)))])   # car_parts.gd _glass
# rubber gaskets round every window: a band on the shell and a lip turning in to the glass (the doors' ride with them)
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    def side_at(p, dep, sx=sx):
        off = {-1: -.002, 0: .0045, 1: -t * .5 + .002}[dep]
        return (sx * (g_side(p.y) + off), p.x, p.y)
    parent_keep(seal('WinSeal', rounded(DWIN, .045), side_at, out=.017), doors[nm])
    # the quarter light's post, and its thin frame down the slanted side
    yq = g_front(D1) - .140
    q = box('QuarterPost', (.026, .024, D1 - D0 + .01), (0, 0, 0), SEAL, bevel=.004)
    zm = (D0 + D1) / 2; q.matrix_world = Matrix.Translation((sx * (g_side(zm) - t * .5 + .006), yq, zm)) @ Matrix.Rotation(-sx * math.atan((GB[0] - GT[0]) / (TOP - BELT)), 4, 'Y')
    parent_keep(q, doors[nm])
WS_OPEN = [(-.62, Z0 - .01), (.62, Z0 - .01), (.62, Z1 + .02), (-.62, Z1 + .02)]
RW_OPEN = [(-.60, R0), (.60, R0), (.60, R1), (-.60, R1)]
parts.append(seal('WsSeal', rounded(WS_OPEN, .045, 6), lambda p, dep: (p.x, g_front(p.y) + {-1: -.003, 0: .004, 1: -.026}[dep], p.y), out=.016))
parts.append(seal('RwSeal', rounded(RW_OPEN, .045, 6), lambda p, dep: (p.x, g_rear(p.y) - {-1: -.003, 0: .005, 1: -.022}[dep], p.y), out=.020))
# the windscreen's wide bright surround; a slim bead round the rear window
parts.append(ring_loft('GlassBead', rounded(WS_OPEN, .045, 6), [(.012, -.006), (.012, .006), (.016, .011), (.024, .012), (.031, .009), (.034, .002), (.034, -.008)], lambda p, h: (p.x, g_front(p.y) + h, p.y), CHROME))
parts.append(ring_loft('GlassBead', rounded(RW_OPEN, .045, 6), [(.019, -.004), (.019, .006), (.022, .008), (.026, .006), (.027, -.004)], lambda p, h: (p.x, g_rear(p.y) - h, p.y), CHROME))
# the rear window slides: two upright frames
for x in (-.012, .012): parts.append(prism_xz('RearDivider', rect(x - .009, x + .009, R0 - .004, R1 + .004, .002), -.012, .012, SEAL))
for o in parts[-2:]:
    for v in o.data.vertices: v.co.y += g_rear(v.co.z) + .024 + (.008 if v.co.x > 0 else 0)
# wipers: WiperL/WiperR at the windscreen's foot. Each pivot's local Z is the glass's
# outward normal and the blade lies along local +X, so the game sweeps a wiper by turning its pivot about local Z
# (Godot local Y), the negative way (up the glass).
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

# ---------------------------------------------------------------- inside: a cabin to sit in (car_cabin.py), and the engine
def raise_all(dz):
    """Move everything, and the heights the cabin and the engine are built from, between the truck's place and the cab's own."""
    global BELT, TOP, GH_ZT, HOOD, BAY
    for o in bpy.data.objects:
        if o.parent is None: o.location.z += dz
    BELT += dz; TOP += dz; GH_ZT += dz; HOOD = (*HOOD[:3], HOOD[3] + dz); BAY = (*BAY[:3], BAY[3] + dz); bpy.context.view_layer.update()
raise_all(-CAB)
exec(open(os.path.join(HERE, 'car_engine.py'), encoding='utf8').read())
exec(open(os.path.join(HERE, 'car_cabin.py'), encoding='utf8').read())
raise_all(CAB)
put_engine()
exec(open(os.path.join(HERE, 'car_wheels.py'), encoding='utf8').read())   # tyre_parts, rim_parts
exec(open(os.path.join(HERE, 'car_fittings.py'), encoding='utf8').read())  # nose, lamps, bumpers, mirrors, rails

def place_wheel(o, at, rotz, k=1.0):   # wheels are built at the origin with their outer face toward +X
    o.data.transform(Matrix.Translation(Vector(at)) @ Matrix.Rotation(rotz, 4, 'Z') @ Matrix.Scale(k, 4))
    return o

# tailpipe under the rear right corner, a little down-turned, with a sooty open end; Exhaust is where the game's puffs leave
REAR_Y = TAIL_Y[1]
TP = (.52, -2.16, .285)
parts.append(turned('Tailpipe', TP, (TP[0], REAR_Y - .02, TP[2] - .012), [(0, .026), (1, .026)], DARK, seg=16))
parts.append(turned('TailpipeTip', (TP[0], REAR_Y - .01, TP[2] - .012), (TP[0], REAR_Y - .08, TP[2] - .016), [(0, .030), (1, .033)], CHROME, seg=20))
parts.append(turned('TailpipeSoot', (TP[0], REAR_Y - .075, TP[2] - .016), (TP[0], REAR_Y - .0815, TP[2] - .016), [(0, .025), (1, .025)], UNDER, seg=20))
parts.append(box('TailpipeHanger', (.02, .02, .13), (TP[0], -2.30, TP[2] + .085), DARK))
empty('Exhaust', (TP[0], REAR_Y - .09, TP[2] - .016), root)
exec(open(os.path.join(HERE, 'car_chassis.py'), encoding='utf8').read())   # everything underneath
# the spare hangs under the bed behind the rear axle, on a chain
SP, SP_K = (0, -2.075, .545), .74
sp = tyre_parts('Spare') + rim_parts('Spare')
sp = join('SpareWheel', sp); sp.data.transform(Matrix.Translation(SP) @ Matrix.Rotation(math.pi / 2, 4, 'Y') @ Matrix.Scale(SP_K, 4)); smooth_by_angle(sp, 40); cabin_uv(sp); parent_keep(sp, root)   # its own mesh: a knock leaves it whole
parts.append(box('SpareBar', (.30, .035, .012), (SP[0], SP[1], SP[2] - .078), IRON, bevel=.003))

# the snow brush, clipped to the inside of the tailgate
brush = bpy.data.objects['SnowBrush']
brush.matrix_world = Matrix.Translation((.27, BED_R + .070, 1.02)) @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X')   # bristles toward the gate
for bx in (-.2, .2): cl = box('GateClip', (.022, .078, .036), (bx + .02, BED_R + .034, 1.02), SATIN, bevel=.004); parent_keep(cl, gate)
parent_keep(brush, gate)

# ---------------------------------------------------------------- snow: roof, hood, the bed's corners, bumper
# Every patch lies on the real surface under it (snow_sheet): thin, with ragged edges that taper off, never a white puck.
def roof_fade(x, y): return .9 * max(0., abs(x) - (GT[0] - .12)) / .1 + .7 * max(0., y - (GT[1] - .24)) / .2
snow.append(snow_sheet('RoofSnow', [roof], -GT[0], GT[0], GT[2] + .01, GT[1] - .02, .03, .04, .3, 1.7, roof_fade, freq=2))
# hood: the engine's warmth has melted the middle; snow hangs on along the cowl and the outer edges
def hood_fade(x, y):
    warm = max(0., 1 - (x / .50) ** 2 - ((y - 1.25) / .45) ** 2) * .4
    return warm + max(0., y - 1.64) / .12 * .6 + .7 * sstep((abs(x) - .67) / .09) + .5 * sstep((HOOD[1] + .07 - y) / .06)   # thin at the shut lines, or it ends in a step
hood_snow = snow_sheet('HoodSnow', [hood_skin], -HOOD[0], HOOD[0], HOOD[1] + .02, 1.84, .024, .026, .3, 4.2, hood_fade, freq=1.8)
floor_ = [o for o in parts if o.name.startswith('BedFloor')]
snow.append(snow_sheet('BedSnow', floor_, -BEDX, BEDX, BED_R + .01, BED_F - .01, .024, .030, .25, 11.3,
                       lambda x, y: 1.1 * sstep((min(BEDX - abs(x), BED_F - y, y - BED_R) - .05) / .22) + .9 * sstep((.56 - abs(y - AY[-1])) / .10) * sstep((abs(x) - .48) / .10), freq=2.6))   # drifted along the walls, clear of the humps

# ---------------------------------------------------------------- wheels: chunky snow tyres with tread blocks, cream steelies
def make_wheel(name, sx, sy):
    at = (sx * WX, AY[sy], HZ)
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
    for part, names in ((nm, ('LampPod', 'LampPocket', 'Indicator')), ('HeadRing' + nm[-1], ('LampRing',)), ('TailLamp' + nm[-1], ('TailBezel', 'TailReverse', 'TailInd')), ('TailLens' + nm[-1], ('TailLens',))):
        obs = [o for o in parts if o.name.startswith(names) and mid(o).x * sx > 0]
        for o in obs: parts.remove(o)
        lamp_ = join(part, obs); smooth_by_angle(lamp_, 35); cabin_uv(lamp_); parent_keep(lamp_, root)

# ---------------------------------------------------------------- join into a few meshes and export
B = join('Body', parts); smooth_by_angle(B, 35); cabin_uv(B)
for nm in doors: cabin_uv(bpy.data.objects[nm + 'Frame'])
GR = join('Grille', GRILLE); smooth_by_angle(GR, 35); cabin_uv(GR); parent_keep(GR, root)
C = finish_cabin(join('Cabin', cabin))
S = join('Snow', snow)   # smooth: snow_sheet set it per face
for o in (B, C, S, WSH, RGL): parent_keep(o, root)
bpy.context.view_layer.update(); split_off(C, 'Lining', lambda m, c: abs(c.x) > .74 and abs(c.y) < .75 and .6 < c.z < 1.1, root)   # what lies close behind the metal goes in with it
parent_keep(hood_snow, hood)

def save_draft():
    bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(DRAFT)); print('DRAFT_OK', DRAFT); sys.stdout.flush(); os._exit(0)
if DRAFT and '--dents' not in ARGS:   # look at the model without the crash shapes, which take most of the time
    save_draft()

# ---------------------------------------------------------------- dent zones (godot/scripts/car_dents.gd): every mesh a zone
# reaches gets a shape key of the zone's name (so lamps, grille, snow, trim and the smashed lamps crumple with the panel they
# sit on), one for each level of damage. The scratches are car_dents.gd's decals.
# A blunt knock along one axis: points near the struck face slide back, deeper ones less and less (a monotone ramp, so the
# layers of skin, lamp, snow and engine never cross). zone: outward axis, struck face's centre, half width, half height,
# how deep it reaches, over how long it fades in
NOSE, FLANK = (.62, .56), (.26, .05)
ZONES = {'front': ((0, 1, 0), (.18, 1.97, .78), .86, .50, *NOSE), 'rear': ((0, -1, 0), (-.3, -2.50, .78), .84, .50, *NOSE),
         'left': ((-.45, .89, 0), (-.80, 1.89, .80), .60, .48, *NOSE), 'right': ((.45, .89, 0), (.80, 1.89, .80), .60, .48, *NOSE),
         'rear_left': ((-.45, -.89, 0), (-.80, -2.43, .80), .60, .48, *NOSE), 'rear_right': ((.45, -.89, 0), (.80, -2.43, .80), .60, .48, *NOSE),
         'side_left': ((-1, 0, 0), (-.94, -.08, .80), .80, .34, *FLANK), 'side_right': ((1, 0, 0), (.94, -.18, .80), .80, .34, *FLANK)}

# Each zone has a shape for each level (keys front_1, front_2, front_3): creased sheet metal. The face is broken into flat
# facets between scattered corners pushed in by uneven amounts; the panels are cut along the facets' edges (crease_cuts), so
# the folds are sharp and what lies between them stays flat. The levels share the corners: the same folds go deeper.
# level: how deep the middle goes, how uneven the corners are, how far the hood's own folds stand up
CORNER, FLANKS = [(.05, .032), (.115, .072), (.20, .105)], [(.026, .020), (.060, .042), (.105, .062)]
CREASED = {'front': [(.05, .030, .012), (.12, .075, .055), (.215, .115, .125)], 'rear': [(.045, .030), (.10, .068), (.175, .105)],
           'left': CORNER, 'right': CORNER, 'rear_left': CORNER, 'rear_right': CORNER, 'side_left': FLANKS, 'side_right': FLANKS}
GAP = {**{z: .17 for z in CREASED}, 'front': .19, 'hood': .23}      # m between corners
# what is stiff goes in whole, and the metal round it with it: the headlights, and the tail lamps with their indicators
LAMPS_ = [Vector((sx * LX, HEAD_Y, LZ)) for sx in (-1, 1)]; TAILS_ = [Vector((sx * TX, TAIL_F, sum(TZ) / 2)) for sx in (-1, 1)]
STIFF = {**{z: LAMPS_ for z in ('front', 'left', 'right')}, **{z: TAILS_ for z in ('rear', 'rear_left', 'rear_right')}, 'side_left': [], 'side_right': []}
# the wing tears up from the wheel arch at 3: a line on the side (y, z), its way, its length
TEARS = {}
for z_, sx, sy in (('left', -1, 1), ('right', 1, 1), ('rear_left', -1, -1), ('rear_right', 1, -1)):
    a_ = math.radians(47); d_ = Vector((0, sy * math.cos(a_), math.sin(a_)))
    TEARS[z_] = (sx, Vector((0, AY[sy], WZ)) + d_ * .612, d_, .19)   # from just outside the arch's moulding to under the pinstripe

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
    if zone == 'front' and p.z > HOOD[3] + .001:   # the hood folds: hardest behind the grille, nothing at the cowl and the wings
        m = smooth((p.y - .85) / .45) * smooth((.80 - abs(p.x)) / .22) * smooth((1.86 - p.y) / .12)
        if m > 0: q.z += m * crease('hood', p.x, p.y, lambda c: CREASED['front'][lvl - 1][2] * (.45 + .75 * c[2]) * max(0., 1 - abs(c[1] - 1.36) / .5))
    if bumper:   # the bar kinks at the punch and its near end sags
        c = Vector(ZONES[zone][1])
        if abs(p.y - c.y) < .45:
            q -= o * .035 * lvl * max(0., 1 - abs(p.x - c.x) / .3); q.z -= .04 * lvl * smooth(p.x * (1 if c.x > 0 else -1) / .85)
    return q

def crease_cuts(bm, mw, inv, zone):
    """Cut a panel along the edges of the zone's facets, where the knock reaches it."""
    c0 = Vector(ZONES[zone][1]); o = Vector(ZONES[zone][0]).normalized(); ax = Vector((o.y, -o.x, 0)); R3 = inv.to_3x3()
    for z, axes, org, along, on in ((zone, (ax, Vector((0, 0, 1))), c0, o, lambda c, n: (abs(n.dot(o)) if zone == 'front' else n.dot(o)) > .3 and reach(zone, c)[0] > 0),
                                    ('hood', (Vector((1, 0, 0)), Vector((0, 1, 0))), Vector(), Vector((0, 0, 1)), lambda c, n: c.z > HOOD[3] + .001 and .85 < c.y < 1.86 and abs(c.x) < .8 and n.z > .3))[:2 if zone == 'front' else 1]:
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

def plate_moved(key, front):
    """How far a number plate goes with its bumper: whole, and just clear of the folds behind it."""
    y, z = PLF if front else PLR; out = Vector((0, 1 if front else -1, 0)); hub = Vector((0, y, z)); by = lambda p: moved_by(key, p, True) - p; go = by(hub)
    return go + out * max(0., max((by(Vector((x, y - out.y * .012, z + dz))) - go).dot(out) for x in (-.19, -.12, -.06, 0, .06, .12, .19) for dz in (-.05, 0, .05)))

# where the number plates' lettering goes
for t, y0, z0, zs in (('F', *PLF, ('front', 'left', 'right')), ('R', *PLR, ('rear', 'rear_left', 'rear_right'))):
    for z in zs:
        for k in key_names(z): empty('PlateDent_%s_%s' % (t, k), tuple(Vector((0, y0, z0)) + plate_moved(k, t == 'F')), root)

REFLECT = mat('LampBowl', 0x8C939B, .25); SHARD = mat('LampShard', 0xF3F1DE, .08); EDGE = mat('ShardEdge', 0xBFE3E0, .1)

def lens_cracks(zone, lvl, c, hw, hh, dome, seed, d, n=5):
    """A chipped square lens: a bruise near one corner and a few cracks running from it over the glass, which stays in.
    dome(u, v) is how far the glass stands out, u and v -1..1 across it."""
    rng = random.Random(seed); ps = []; R = min(hw, hh); hub = Vector((hw * .52 * rng.choice((-1, 1)), hh * .50)); away = math.atan2(-hub.y, -hub.x)
    inside = lambda p: abs(p.x) < hw * .95 and abs(p.y) < hh * .95
    def at(p): return c + Vector((p.x, d * (dome(p.x / hw, p.y / hh) + .0008), p.y))
    for k in range(n):
        an = away + (k - (n - 1) / 2) * (1.05 if n > 3 else .8) + rng.uniform(-.35, .35); reach_ = R * rng.uniform(.8, 1.9); p0 = hub; p = hub.copy(); w = .0024 * (R / .12) ** 1.6
        for i in range(14):
            q = p + Vector((math.cos(an), math.sin(an))) * R * .13; an += rng.uniform(-.32, .32)
            if not inside(q) or (q - p0).length > reach_: break
            ps.append(turned('LensCrack', tuple(at(p)), tuple(at(q)), [(0, w), (1, w * .86)], EDGE, seg=4)); p = q; w *= .86
    for _ in range(9):
        p = hub + Vector((rng.gauss(0, .07), rng.gauss(0, .07))) * R
        ps.append(turned('Chip', tuple(at(p)), tuple(at(p + Vector((rng.uniform(-.06, .06), rng.uniform(-.06, .06))) * R)), [(0, .0032 * R / .12), (1, .001)], SHARD, seg=4))
    b = join('Broken_%s_%d' % (zone, lvl), ps); cabin_uv(b); parent_keep(b, root)

def shard(pts, back, face, edge):
    """A thick piece of lens: `pts` its outline on the glass, `back` the same outline on its inside; its broken sides in `edge`."""
    n = len(pts); o = mesh('Shard', [tuple(p) for p in pts + back], [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], face)
    o.data.materials.append(edge)   # closed, so the faces point out
    for f in o.data.polygons: f.material_index = 0 if f.index < 2 else 1
    return o

def broken_lamp(zone, sx, lvl):
    """The smashed headlight: an open silver reflector, a bare bulb (the Headlight material, so it still lights), the jagged
    teeth of the lens left in the rim with green-white broken edges, and one big piece hanging on. At 3 it is out of the
    nose, ring and all, and hangs on its wires."""
    rng = random.Random(7 + sx); c = LAMPS_[sx > 0].copy(); ps = []
    def at(k, an, lift=0.):   # k 0..1 from the middle to the square rim, along the angle an
        q = k * .98 / max(abs(math.cos(an)), abs(math.sin(an))); u, v = math.cos(an) * q, math.sin(an) * q
        return c + Vector((u * LHW, .021 + .010 * max(0., 1 - u * u) * max(0., 1 - v * v) + lift, v * LHH))
    rings = [(.016, .016, -.010), (.045, .045, -.007), (.070, .060, -.001), (LHW - .006, .026, .010), (LHW + .001, .016, .014)]
    loops = [[(c.x + x, c.y + y, c.z + z) for x, z in rect(-h, h, -h, h, r_ * .999, 6)] for h, r_, y in rings]; n = len(loops[0])
    ps.append(mesh('Bowl', [v for l in loops for v in l], [tuple(range(n))] + [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(loops) - 1) for i in range(n)], REFLECT))
    ps.append(lathe('Socket', c, (0, 1, 0), [(-.008, 0), (-.008, .020), (.002, .017), (.006, 0)], CHROME, seg=12))
    ps.append(lathe('Bulb', c, (0, 1, 0), [(.002, 0), (.004, .011), (.012, .017), (.021, .013), (.027, 0)], HEAD, seg=14))
    glass_ = lambda pts: ps.append(shard([at(*q) for q in pts], [at(*q, -.008) for q in pts], SHARD, EDGE))
    # (start, end, how far in the tip reaches) round the rim, degrees from 3 o'clock: uneven teeth, gaps where the glass fell
    # out, and one big piece left across the bottom
    for a0, a1, tip in [(2, 34, .66), (34, 45, .87), (58, 101, .53), (101, 112, .83), (135, 168, .74), (168, 186, .90), (196, 222, .71)]:
        a0, a1 = math.radians(a0), math.radians(a1); am = a0 + (a1 - a0) * rng.uniform(.15, .85)
        glass_([(1, a0), (1, (a0 + a1) / 2), (1, a1), (tip + .05 + rng.uniform(0, .11), a1 - (a1 - am) * .6), (tip, am)])
    glass_([(1, math.radians(a)) for a in (226, 250, 270, 290, 315, 330, 352)] + [(.68, math.radians(345)), (.40, math.radians(318)), (.56, math.radians(300)), (.10, math.radians(282)), (.53, math.radians(252)), (.40, math.radians(238))])
    for a, r in ((262, .38), (290, .60), (325, .68)):   # cracks running out to the rim
        ps.append(turned('LensCrack', tuple(at(.24, math.radians(285), .002)), tuple(at(1, math.radians(a), .002)), [(0, .0022), (1, .0007)], EDGE, seg=4))
    if lvl == 3:
        ps.append(dup(bpy.data.objects['HeadRing' + ('L' if sx < 0 else 'R')], 'Ring')); hub = c
        ps.append(turned('Can', tuple(hub + Vector((0, -.062, 0))), tuple(hub + Vector((0, -.008, 0))), [(0, .040), (.35, .068), (1, .088)], REFLECT, seg=28))
        hung = Matrix.Translation(hub + Vector((sx * .035, .105, -.105))) @ Matrix.Rotation(math.radians(-38), 4, 'X') @ Matrix.Rotation(math.radians(sx * 14), 4, 'Z') @ Matrix.Translation(-hub)
        bpy.context.view_layer.update()
        for o in ps: o.data.transform(hung @ o.matrix_world); o.parent = None; o.matrix_world = Matrix()
        ps.append(prism_xz('Socket', rect(hub.x - LHW - .012, hub.x + LHW + .012, hub.z - LHH - .012, hub.z + LHH + .012, .012), hub.y - .014, hub.y - .008, UNDER))
        tail = hung @ (hub + Vector((0, -.062, 0)))
        for k, (x0, z0, m) in enumerate(((-.03, .045, DARK), (.02, .055, STRAP))):   # its two wires, from the socket over to its back
            a = Vector((hub.x + x0, hub.y - .010, hub.z + z0)); pts = [a.lerp(tail, t) + Vector((0, .05, .035)) * math.sin(math.pi * t) for t in (i / 9 for i in range(10))]
            for u, v in zip(pts, pts[1:]): ps.append(turned('Wire', tuple(u), tuple(v), [(0, .0045), (1, .0045)], m, seg=6))
    b = join('Broken_%s_%d' % (zone, lvl), ps); smooth_by_angle(b, 30); cabin_uv(b); parent_keep(b, root)

RED_Z = (TZ[0] + (TZ[1] - TZ[0]) * .34, TZ[1])       # the red part of a tail lamp
TLC, TLW, TLH = Vector((.852, TAIL_F, sum(RED_Z) / 2)), .066, (RED_Z[1] - RED_Z[0]) / 2 - .003   # and its flat face
def broken_tail(zone, sx):
    """The smashed tail lamp: its silver tray open, the bulb bare (the Taillight material, so it still lights), red teeth in the rim."""
    c = Vector((sx * TLC.x, TLC.y, TLC.z)); ps = [corner_block('Bowl', sx, RED_Z[0] + .004, RED_Z[1] - .004, .0060, REFLECT, xin=LAMP_IN + .012, yf=TAIL_Y[0] + .008)]
    ps.append(lathe('Bulb', c, (0, -1, 0), [(.004, 0), (.004, .012), (.012, .017), (.022, .014), (.029, 0)], TAIL, seg=14))
    ps.append(corner_block('Shard', sx, RED_Z[0] + .0012, RED_Z[0] + .016, .016, RED, xin=LAMP_IN + .008))   # the foot of the lens is still in
    for pts in ([(-1, 1), (-1, .25), (-.62, .55), (-.70, .82), (-.30, 1)], [(-.22, 1), (.05, .48), (.22, .70), (.34, 1)], [(1, 1), (.52, 1), (.66, .60), (.40, .20), (.80, .02), (1, .30)],
                [(-1, -.80), (-.35, -.80), (-.52, -.30), (-.80, -.42), (-1, -.05)], [(-.10, -.80), (.70, -.80), (.42, -.42), (.18, -.16), (.06, -.50)]):
        P = [c + Vector((sx * u * TLW, 0, v * TLH)) for u, v in pts]; ps.append(shard([p + Vector((0, -.016, 0)) for p in P], [p + Vector((0, -.007, 0)) for p in P], RED, RED))
    b = join('Broken_%s_3' % zone, ps); smooth_by_angle(b, 30); cabin_uv(b); parent_keep(b, root)

RED = mat('TailShard', 0x8E1A16, .12)
for z_, sx in (('left', -1), ('right', 1)):
    lens_cracks(z_, 1, LAMPS_[sx > 0], LHW, LHH, lambda u, v: .023 + .010 * (1 - u * u) * (1 - v * v), 5 + sx, 1)
    broken_lamp(z_, sx, 2); broken_lamp(z_, sx, 3)
    lens_cracks('rear_' + z_, 2, Vector((sx * TLC.x, TLC.y, TLC.z)), TLW, TLH, lambda u, v: .0162, 15 + sx, -1, n=3)
    broken_tail('rear_' + z_, sx)

# the doors' mouldings come off the skin as their own mesh, with one whose rub strip has sprung (2) and one with it snapped (3) to swap in
def broken_trim(nm, sx, src, lvl):
    o = dup(src, '%sTrim_%d' % (nm, lvl)); bpy.context.view_layer.update(); mw = o.matrix_world.copy(); inv = mw.inverted(); rng = random.Random(90 + lvl * 2 + sx)
    y0, y1 = DOOR[0], DOOR[1]; mid_y = ZONES['side_left' if sx < 0 else 'side_right'][1][1]; low = lambda z: z < STRIP[1] + .02
    bm = bmesh.new(); bm.from_mesh(o.data)
    ys = [y0 + (y1 - y0) * i / 30 for i in range(1, 30)] + ([mid_y + .05, mid_y - .06] if lvl == 3 else [])
    for y in ys: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=inv @ Vector((0, y, 0)), plane_no=inv.to_3x3() @ Vector((0, 1, 0)))
    if lvl == 3:   # snapped through at the punch, both ends standing off the door
        gone = [f for f in bm.faces if low((mw @ f.calc_center_median()).z) and mid_y - .06 < (mw @ f.calc_center_median()).y < mid_y + .05]
        bmesh.ops.delete(bm, geom=gone, context='FACES'); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    for v in bm.verts:
        p = mw @ v.co; f = 0.
        if low(p.z):
            if p.y < mid_y or lvl == 2: held = mid_y + (.10 if lvl == 2 else -.52); f = (held - p.y) / (held - y1) if lvl == 2 else 0.   # sprung from the rear edge
            if lvl == 3: f = 1 - (abs(p.y - (mid_y - .005)) - .055) / (.42 if p.y < mid_y else .20)
            f = max(0., min(1., f)); k = f ** 1.7
            p += Vector((sx * (.060 if lvl == 2 else .105 if p.y < mid_y else .055) * k, 0, (-.030 if lvl == 2 else -.085 if p.y < mid_y else .030) * f ** 1.5))
        elif lvl == 3: p.x += sx * .010 * smooth(1 - abs(p.y - mid_y) / .2)   # the pinstripe lifts a little over the punch
        v.co = inv @ p
    bm.to_mesh(o.data); bm.free(); smooth_by_angle(o, 30); cabin_uv(o)

for nm, sx in (('DoorL', -1), ('DoorR', 1)):
    w_ = split_off(bpy.data.objects[nm + 'Panel'], nm + 'Trim', lambda m, c: m in ('CarRubber', 'CarGreyline', 'CarChrome'), doors[nm])
    for lvl in (2, 3): broken_trim(nm, sx, w_, lvl)

def mount(a, b, c): return [turned('Mount', tuple(a), tuple(b), [(0, .026), (1, .024)], DARK, seg=6), turned('Mount', tuple(b), tuple(c), [(0, .024), (.7, .021), (1, .006)], DARK, seg=6)]
ps = []   # and the rear bumper's
for sx in (-1, 1):
    a = creased('rear', 3, Vector((sx * .44, -2.28, .428))); b = creased('rear', 3, Vector((sx * .44, -2.37, .432))) + Vector((sx * .03, -.03, 0)); ps += mount(a, b, b + Vector((-sx * .025, -.05, -.04)))
m_ = join('Mount_rear_3', ps); smooth_by_angle(m_, 35); cabin_uv(m_); parent_keep(m_, root)

def broken_grille(lvl):
    """The egg-crate after a knock, built where the nose now is: bars bend in stiff lengths, snap with bare ends, or are gone."""
    rng = random.Random(60 + lvl); ps = []; r_ = (.12, .30, .44)[lvl - 1]
    def put(x, z, y): return creased('front', lvl, Vector((x, y, z)))
    def bar(nm, q, w):   # q: its corners where the uprights and the levels cross, in the straight grille
        pts = [put(*p) for p in q]
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            m0 = [(u + v) / 2 for u, v in zip(q[i], q[i + 1])]; hurt = 1 - min(1., math.hypot(m0[0] - .12, (m0[1] - gz) * 1.2) / r_)
            if hurt > .15 and lvl == 1:   # bent, still whole
                k = a.lerp(b, .5) + Vector((rng.uniform(-.008, .008), -.022, rng.uniform(-.012, .012))); ps.extend([blade(nm, a, k, w, GD * .7, SATIN), blade(nm, k, b, w, GD * .7, SATIN)])
            elif hurt > .15:
                if rng.random() < (.18, .42)[lvl - 2]: continue                          # knocked right out
                kick = Vector((rng.uniform(-.02, .02), -.030 - .025 * lvl * hurt, rng.uniform(-.025, .025))); m = a.lerp(b, rng.uniform(.35, .65))
                for end in (a, b):                                                       # snapped: two stubs, pushed in
                    if rng.random() < .85: ps.append(blade(nm, end, end.lerp(m, rng.uniform(.6, .95)) + kick * rng.uniform(.5, 1.), w * .92, GD * .7, SATIN))
            else: ps.append(blade(nm, a, b, w, GD, SATIN))
    XS, ZS = [GRL[0], *UPRIGHTS, GRL[1]], [GRL[2], *LEVELS, GRL[3]]
    for x in UPRIGHTS: bar('Upright', [(x, z, GY - .006) for z in ZS], .020)
    for z in LEVELS: bar('Level', [(x, z, GY) for x in XS], .021)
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
    def near(co): return any(reach(z, co)[0] > 0 or (co - Vector(ZONES[z][1])).length < .7 or (z == 'front' and co.z > HOOD[3] + .001 and .9 < co.y < 1.82) for z in hit)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4 and any(near(mw @ v.co) for v in f.verts)])
    fine = .04 if o.name.startswith('Door') else .075   # the doors' thin mouldings must fold with the skin under them, not sink in it
    for _ in range(8):
        es = [e for e in bm.edges if (mw @ e.verts[0].co - mw @ e.verts[1].co).length > fine
              and (near(mw @ e.verts[0].co) or near(mw @ e.verts[1].co) or near(mw @ (e.verts[0].co + e.verts[1].co) / 2))]
        if not es: break
        bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True)
    sheet = o.name in ('Body', 'HoodPanel', 'GateMesh') or o.name.startswith(('DoorLPanel', 'DoorRPanel')); sides = {}
    if sheet:
        for z in hit: bm.faces.ensure_lookup_table(); crease_cuts(bm, mw, inv, z)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    if o.name == 'Body':
        rips = {z: tear_cut(bm, z) for z in TEARS}; bm.verts.index_update()
        sides = {v.index: k for rip in rips.values() for v, k in rip.items()}
    bm.to_mesh(o.data); bm.free()
    if o.name.startswith('Door'): smooth_by_angle(o, 30)   # flat faces cut small would shade as a checkerboard once bent
    plate_ = {i for f in o.data.polygons if o.name.startswith('Bumper') and o.material_slots[f.material_index].material == PLATE for i in f.vertices}
    moves = o.name.startswith(ENGINE_MOVES); lamp = moves or o.name.startswith(('Lamp', 'Head', 'TailLamp', 'TailLens', 'Broken_'))
    def pushed(z, i, p):
        if lamp:
            hub = mw.translation if moves and o.name != 'LeadOn' else mid_ if moves else (LAMPS_ if mid_.y > 0 else TAILS_)[mid_.x > 0]; return p + moved_by(z, hub) - hub
        if i in plate_: return p + plate_moved(z, o.name == 'BumperF')
        q = moved_by(z, p, o.name.startswith('Bumper'))
        if z.startswith('side') and 'Trim' in o.name: q += Vector(ZONES[z[:-2]][0]) * .01 * min(1., (q - p).length / .03)
        if o.name == 'Body' and z[-1] == '3' and z[:-2] in TEARS: q += torn(z[:-2], p, sides.get(i, 0))
        return q
    moved = {}; rest = [v.co.copy() for v in o.data.vertices]
    for z in hit:
        on = [i for i, co in enumerate(rest) if lamp or o.name.startswith(('Gate', 'Bumper')) or (z == 'front' and (mw @ co).z > HOOD[3] + .001) or reach(z, mw @ co)[0] > 0]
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


sys.path.insert(0, HERE); import car_wear   # years of salted road: every painted face finds its place on one sheet (car_wear.py)
bpy.context.view_layer.update()
for o in root.children_recursive:
    if o.type == 'MESH' and not o.name.startswith(ENGINE_MOVES + ('Engine',)): car_wear.lay(o, o.name.startswith(('Cabin', 'Lining', 'Steer', 'Turn', 'DoorLCard', 'DoorRCard', 'Brush')))

if DRAFT: save_draft()
bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for c in root.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'keeper_car.glb'), export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_cameras=False, export_lights=False)
tris = sum(len(o.data.loop_triangles) if (o.data.calc_loop_triangles() or True) else 0 for o in root.children_recursive if o.type == 'MESH')
print('CAR_OK tris', tris, {o.name: len(o.data.loop_triangles) for o in root.children_recursive if o.type == 'MESH'})
