"""
Town pieces for Godot (godot/): a street, a car that parks, one small shop, and the shells the clay models stand on.

  blender.exe -b --factory-startup --python build_town.py -- <out_dir> [--preview <preview_dir>]

<out_dir> is normally godot/assets/models. Writes one .glb per piece (town_street.glb, town_car.glb,
town_shop.glb), so each Godot scene instances only its own model. Godot imports the .glb directly (no glb_to_json step). Metres, Blender Z up; the glTF export turns
+Z into Godot's up and -Y into Godot's +Z.

  Town_street  40 m of plowed winter street along X, in clay (streets.py): the lumpy crowned road, soft kerb stones and
               pavers (top at .15; town_map.py lays all three), manholes, drains, lane paint and the snowy ground beyond.
  Town_car     a little station wagon, front toward Blender +Y (Godot -Z, Godot's forward). "WheelFL/FR/BL/BR" are
               pivots at each axle so the game can spin them; "DriverOut" marks where the driver steps out (right side, by the curb).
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

# Faster part helpers, for the town only (its thousands of parts made every bpy.ops call crawl: each one walks the whole
# scene, so a build took 27-40 min). Same meshes, checked against the operator versions (positions, normals, UVs,
# materials); they build the mesh data directly and skip the scene refreshes. Other build scripts keep build_models.py's.
import bmesh
from mathutils import Matrix
def select_only(o):
    for s_ in bpy.context.selected_objects: s_.select_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
def _world(o):   # matrix_world from the transforms themselves, so nothing waits on a depsgraph update
    return (_world(o.parent) @ o.matrix_parent_inverse if o.parent else Matrix()) @ o.matrix_basis
def parent_keep(child, parent):
    mw = _world(child)
    child.parent = parent
    child.matrix_basis = (_world(parent) @ child.matrix_parent_inverse).inverted() @ mw
def finish(o, name, m, smooth=False):
    o.name = name
    if m:
        o.data.materials.clear()
        o.data.materials.append(m)
    R = o.matrix_basis.to_3x3()   # transform_apply(rotation, scale) without the operator
    o.data.transform(R.to_4x4())
    if R.determinant() < 0: o.data.flip_normals()
    o.rotation_euler = (0, 0, 0); o.scale = (1, 1, 1)
    if smooth: o.data.shade_smooth()
    else: o.data.shade_flat()
    select_only(o)
    return o
def _prim(base, make, loc, rot):
    me = bpy.data.meshes.new(base); bm = bmesh.new(); bm.loops.layers.uv.new('UVMap')
    make(bm); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(base, me); coll().objects.link(o)
    o.location = loc; o.rotation_euler = rot
    return o
def ico(name, r, loc, m, scale=(1, 1, 1), sub=2, rot=(0, 0, 0)):
    o = _prim('Icosphere', lambda bm: bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r, calc_uvs=True), loc, rot); o.scale = scale
    return finish(o, name, m)
def cone(name, r1, r2, depth, loc, m, verts=8, rot=(0, 0, 0)):
    return finish(_prim('Cone', lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r1, radius2=r2, depth=depth, calc_uvs=True), loc, rot), name, m)
def box(name, size, loc, m, rot=(0, 0, 0), bevel=0.0):
    o = _prim('Cube', lambda bm: bmesh.ops.create_cube(bm, size=1, calc_uvs=True), loc, rot); o.scale = size
    finish(o, name, m)
    if bevel:
        mod = o.modifiers.new('bevel', 'BEVEL'); mod.width = bevel; mod.segments = 2
        select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); o.data.shade_flat()
    return o
for _k in ('select_only', 'parent_keep', 'finish', 'ico', 'cone', 'box'): ns[_k] = globals()[_k]   # torus, blob, empty and the rest use them too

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
# A plowed winter street in clay. The road, kerbs and sidewalk of the street and of every other road in town are one shape,
# laid by town_map.py with the pieces in streets.py; it hands this model (Town_street) the part along the street. Here:
# the street's measurements, its centre dashes, the snowy ground behind the walks, manhole covers and storm drains.
# Its west end meets the mountain road (build_road.py), whose last 40 m wear from packed snow to slush over this asphalt.
import numpy as np
x = 0
st = item('Town_street', x)
DASH = mat('LaneDash', 0xC9B470, .75)
IRON = mat('Iron', 0x4E5056, .45)
L = 40.0; HALF_L = L / 2   # HALF_L for the functions below: L is reused further down
exec(compile(open(os.path.join(HERE, 'streets.py'), encoding='utf8').read(), os.path.join(HERE, 'streets.py'), 'exec'))
DRAINS = ((-12.0, -1), (4.0, -1), (-2.0, 1), (14.0, 1))
def ground_strip(name, x, a_, b_, s, z1, m, parent, in_, far):
    """The snowy ground along street x a_..b_ on side s, from ke + in_ (under the sidewalk's back edge) out to |y| = far."""
    xs = list(np.arange(a_, b_, .5)) + [b_]; v, f = [], []
    for px in xs:
        y0, y1 = ke(px, s) + (in_ if s < 0 else .15 + (in_ - .15) * walk_end(px)), far
        v += [(x + px, s * y0, z1), (x + px, s * y1, z1), (x + px, s * y1, -.02), (x + px, s * y0, -.02)]
    for i in range(len(xs) - 1):
        a = 4 * i
        for q in range(4):
            fc = (a + q, a + (q + 1) % 4, a + 4 + (q + 1) % 4, a + 4 + q); f.append(fc if s < 0 else fc[::-1])
    f.append((3, 2, 1, 0) if s < 0 else (0, 1, 2, 3)); e = 4 * (len(xs) - 1); f.append((e, e + 1, e + 2, e + 3) if s < 0 else (e + 3, e + 2, e + 1, e))
    o = poly(name, v, f, m); me_ = o.data
    for p_ in me_.polygons:   # outward, whatever the winding came out as (end caps: away from the strip's middle)
        cen = sum((me_.vertices[i].co for i in p_.vertices), Vector()) / len(p_.vertices)
        mx = x + (a_ + b_) / 2 if abs(p_.normal.x) > .9 else cen.x
        out = cen - Vector((mx, s * (ke(cen.x - x, s) + in_ + far) / 2, z1 / 2))   # from the strip's middle
        if p_.normal.dot(out) < 0: p_.flip()
    return put(o, parent)
# Maplewood Falls (town_map.py): Maple Lane leaves the street's +Y side (Godot -Z) here, so that side's kerb, sidewalk,
# ground, banks and gutter snow stop at this gap (street x, the lane's asphalt and kerbs).
GAPS = ((0.9, 7.3),)
GROUND_GAP = (-2.4, 10.0)   # the snow boxes beyond the sidewalk leave room for the lane's own walks as it bends (town_map.py's ground fills it)
# Hollis Oil & Gas (gas_station.py) stands outside town, on the road in (build_road.py's last straight), on the right (Godot
# +Z) before the Maplewood Falls sign; its forecourt meets the road's edge across GAS_GAP (town x). GAS_AT: the house's
# front-wall middle (town x, z). build_road.py GAS_PAD keeps the ground flat and the berm, trees and cabins off this lot.
GAS_AT = (-33.5, 17.2)
GAS_GAP = (-39.0, -24.4)
def in_gap(px, m=0.0): return any(a - m < px < b + m for a, b in GAPS)
PK, PK_TAPER = 5.2, 4.0   # a parking lane each side (Christian: widen the street for the angled bays, don't paint them into the lanes; 3.4 left cars poking into the lane)
WEST_S = 6.0   # the mountain road's right edge where it reaches the street (build_road.py wR): the south kerb meets it there
def walk_end(px): e = np.clip((np.asarray(px, float) + HALF_L) / 3.0, 0, 1); return e * e * (3 - 2 * e)   # the +Y walk narrows away to its kerb where the street meets the mountain road
def ke(px, s=1):   # |y| of the kerb face at street x on side s (Blender y): the lanes' 3.2 plus the parking lane, narrowing away over the last PK_TAPER m of each end
    e = float(np.clip(min(px + HALF_L, HALF_L - px) / PK_TAPER, 0, 1)); k = WEST_S if s < 0 and px < 0 else 3.2
    return k + (3.2 + PK - k) * e * e * (3 - 2 * e)
def lane_crown(px, py):   # the street's 5 cm crown over its lanes, flat over the parking lanes, levelling off to the mountain road's end
    e = np.clip((np.asarray(px, float) + HALF_L) / 5.0, 0, 1); return .05 * np.maximum(0.0, 1 - (np.asarray(py, float) / 2.9) ** 2) * e * e * (3 - 2 * e)
def crown(px, py): return float(lane_crown(px, py) + gutter(ke(px, 1 if py > 0 else -1) - abs(py)))   # the road's top at street (x, Blender y)
DM = Clay()
for k in range(14):   # clean, even centre dashes (Christian: no chipped or missing ones)
    x0 = -L / 2 + 1.5 + k * 2.9 - .7; paint_strip(DM, [(q, 0.0) for q in np.linspace(x0, x0 + 1.4, 5)], [(0.0, 1.0)] * 5, .06)
DM.out('Dash', DASH, st, lambda px, pz: lane_crown(px, pz))
import random as _r
rr = _r.Random(9)
def joined(parts, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name; return o
for s in (-1, 1):
    for k in range(int(L)): rr.uniform(-.004, .004)   # the draws the old kerb blocks made, so the shelves' stock below stays the same
    for a_, b_ in ([(-L / 2, L / 2)] if s < 0 else [(-L / 2, GROUND_GAP[0]), (GROUND_GAP[1], L / 2)]):
        ground_strip('Ground', x, a_, b_, s, .12, SNOW, st, 2.5, 15.8 + PK)   # behind the kerb all along: a flat box from 5.8 lay in the parking lane
    # no snow in the gutters or along the kerbs (Christian): the parking stalls run along both kerbs and the heaps blocked the car
    for c in np.arange(-L / 2, L / 2 + .01, .5): rr.random()   # the draws the gutter snow made, so the shelves' stock below stays the same
    if s > 0: put(blob('WalkDrift', [{'co': (x - L / 2 + 1 + k * 2.6, s * (ke(-L / 2 + 1 + k * 2.6) + 2.65), .15), 'r': .22 + .06 * ((k * 5) % 3), 'size': (2.6, 1.0, .45)} for k in range(15) if not in_gap(-L / 2 + 1 + k * 2.6, 1.6)], SNOW, res=.05, ratio=.5), st)
# manhole covers: a thick clay disc with a rolled rim, bars pressed across it and a lifting slot, tilted to the crown
BARS = mat('IronWorn', 0x6E7076, .35)   # the raised pattern is polished by tyres
DARK = mat('DrainDark', 0x111214, .9)
def disc(r, n=28): return [(r * math.cos(k * math.tau / n), r * math.sin(k * math.tau / n)) for k in range(n)]
SOFT = lambda r: ((0, -r * 1.6, .95), (r * .3, -r * .35, .7), (r, 0, .1))   # a soft shoulder r m wide
for (mx, my) in ((-6.0, 1.6), (9.0, -1.6)):
    slope = lambda px, pz: np.array([crown(a, -b) for a, b in zip(px, pz)])
    I_, W_ = Clay(), Clay(); at = lambda P: [(mx + a, -my + b) for a, b in P]
    I_.paver(at(disc(.35)), .004, None, SOFT(.02)); I_.paver(at(disc(.29)), .009, None, SOFT(.012))
    for j in (-.16, -.055, .055, .16):
        for a, b in ((-.2, -.02), (.02, .2)): W_.paver(at([(a, j - .028), (b, j - .028), (b, j + .028), (a, j + .028)]), .016, None, SOFT(.009), small=True)
    I_.out('Manhole', IRON, st, slope); W_.out('ManholeBar', BARS, st, slope)
# storm drains: a soft-cast grate on the gutter, a dark tray between its bars, tucked against the kerb's foot
for (dx_, s) in DRAINS:
    slope = lambda px, pz: np.array([crown(a, -b) for a, b in zip(px, pz)])
    y1 = s * (ke(dx_, s) + .01); y0 = y1 - s * .36; q = lambda a, b, c, d: [(dx_ + a, -c), (dx_ + b, -c), (dx_ + b, -d), (dx_ + a, -d)]
    I_, D_ = Clay(), Clay(); D_.paver(q(-.3, .3, y0, y1), .004, None, ((0, -.02, .9), (.01, 0, .05)))
    for a, b, c, d in ((-.33, -.27, y0, y1), (.27, .33, y0, y1), (-.33, .33, y0, y0 + s * .055), (-.33, .33, y1 - s * .055, y1)): I_.paver(q(a, b, c, d), .016, None, SOFT(.012), small=True)
    for k in range(6): I_.paver(q(-.235 + k * .085, -.19 + k * .085, y0 + s * .03, y1 - s * .03), .014, None, SOFT(.009), small=True)
    I_.out('Drain', IRON, st, slope); D_.out('DrainTray', DARK, st, slope)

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
# the two front doors (guest_car.gd swings them): DoorL / DoorR are hinge pivots on the front edge (y .15), the door runs
# back to y -.75. Each is a painted skin proud of the body, the cream stripe, a cream window frame round its own pane and a
# chrome handle at the back edge. DoorHoleL/R is the dark opening behind it (floor, seat cushion and seat back), hidden
# under the closed door, so an open door shows into the car instead of onto solid paint.
INSIDE, SEAT = mat('CarInside', 0x1E1B1A, .9), mat('CarSeat', 0x6B4A3A, .85)
for s, sd in ((-1, 'L'), (1, 'R')):
    hinge = empty('Door' + sd, (x + s * .905, .15, 0), car)
    put(box('DoorSkin', (.05, .88, .54), (x + s * .925, -.3, .63), PAINT, bevel=.02), hinge)
    put(box('DoorStripe', (.012, .86, .06), (x + s * .955, -.3, .82), CREAM), hinge)
    put(box('DoorSill', (.15, .88, .04), (x + s * .885, -.3, .93), CREAM, bevel=.01), hinge)
    put(box('DoorFrame', (.04, .88, .05), (x + s * .835, -.3, 1.42), CREAM), hinge)
    for py in (.12, -.72):
        put(box('DoorFrame', (.04, .06, .5), (x + s * .835, py, 1.18), CREAM), hinge)
    put(box('DoorPane', (.01, .78, .44), (x + s * .84, -.3, 1.18), GLASS), hinge)
    put(box('Handle', (.02, .14, .03), (x + s * .96, -.6, .84), CHROME), hinge)
    hole = empty('DoorHole' + sd, (x + s * .9, -.3, .6), car)
    put(box('HoleLow', (.004, .86, .52), (x + s * .914, -.3, .63), INSIDE), hole)   # outside the body's stripe (.91), inside the shut door's skin
    put(box('HoleHigh', (.004, .84, .5), (x + s * .825, -.3, 1.17), INSIDE), hole)
    put(box('SeatCushion', (.004, .62, .12), (x + s * .918, -.4, .72), SEAT, bevel=.001), hole)
    put(box('SeatBack', (.004, .3, .42), (x + s * .828, -.62, 1.12), SEAT), hole)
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

# the street lamps and the traffic light are clay models of their own: build_street.py

# ---------------------------------------------------------------- the shop
from mathutils import Euler
def glow(name, hexcol, strength=1.0, rough=.4):
    """A material that gives its own light (lanterns, lit windows, bulbs): glTF emissive, so Godot shows it at night."""
    m = mat(name, hexcol, rough); b = m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Emission Color'].default_value = (*lin(hexcol), 1); b.inputs['Emission Strength'].default_value = strength
    return m
def darker(hexcol, k=.8): return sum(int(((hexcol >> s_) & 255) * k) << s_ for s_ in (16, 8, 0))
class Mesher:
    """Many small boxes as ONE mesh (siding boards, stones, slats): an object each made thousands of nodes and colliders
    in Godot. box() takes an optional (rx, ry, rz) rotation about the box's centre."""
    def __init__(self): self.v, self.f = [], []
    def box(self, c, size, rot=None):
        R = Euler(rot).to_matrix() if rot else None; n = len(self.v)
        for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
            o = Vector((a * size[0] / 2, b * size[1] / 2, cc * size[2] / 2))
            if R: o = R @ o
            self.v.append((c[0] + o.x, c[1] + o.y, c[2] + o.z))
        self.f += [(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)]
    def cyl(self, c, r, h, n=10):   # an upright n-sided cylinder centred on c
        k = len(self.v)
        for zz in (-h / 2, h / 2):
            for i in range(n): a = i * math.tau / n; self.v.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + zz))
        self.f += [tuple(k + i for i in range(n))[::-1], tuple(k + n + i for i in range(n))] + [(k + i, k + (i + 1) % n, k + n + (i + 1) % n, k + n + i) for i in range(n)]
    def out(self, name, m, parent):
        if self.v: put(poly(name, self.v, self.f, m), parent)
TAU_ = math.tau
STONE, STONE2, TIMBER = mat('Stone', 0x8E8A84, .9), mat('StoneDark', 0x6F6A64, .9), mat('Timber', 0x5A3A26, .8)
EVER, BERRY, BOW = mat('Evergreen', 0x3E5A3C, .85), mat('Berry', 0xB8322E, .5), mat('Bow', 0xB0302A, .6)
LANTERN, IRONK = glow('LanternGlow', 0xFFC978, 3.0), mat('LanternIron', 0x2A2826, .5)
def stones(M, x0, x1, y, z0, z1, d=.06, axis='x', rows=2, seed=0):
    """A band of fitted stones along a wall face (axis 'x': the face at y; axis 'y': the face at x = y)."""
    r_ = _r.Random(seed); h = (z1 - z0) / rows
    for k in range(rows):
        t = x0 + (r_.uniform(0, .2) if k % 2 else 0)
        while t < x1 - .05:
            w = min(r_.uniform(.25, .45), x1 - t); hh = h * r_.uniform(.82, .95); zc = z0 + h * (k + .5) + r_.uniform(-.01, .01)
            dd = d * r_.uniform(.7, 1.1)
            M.box((t + w / 2, y, zc) if axis == 'x' else (y, t + w / 2, zc), (w - .03, dd, hh) if axis == 'x' else (dd, w - .03, hh))
            t += w
def lap(M, x0, x1, y, z0, z1, holes=(), axis='x', step=.24, width=None):
    """Lap siding: a board edge every `step` up a wall, round the window and door `holes` (a, b, za, zb).
    `width(z)` gives a gable's half width with height instead of x0..x1."""
    z = z0 + step
    while z < z1 - .03:
        segs = [(x0, x1) if width is None else (-width(z), width(z))]
        for a, b, za, zb in holes:
            if za - .02 < z < zb + .02:
                segs = [q for (p_, r2) in segs for q in ((p_, min(r2, a)), (max(p_, b), r2)) if q[1] - q[0] > .05]
        for a, b in segs:
            M.box(((a + b) / 2, y, z) if axis == 'x' else (y, (a + b) / 2, z), (b - a, .025, .03) if axis == 'x' else (.025, b - a, .03))
        z += step
def chimney(parent, cx, cy, z0, z1, w=.62, seed=1):
    """A stone chimney from z0 (inside the roof) to z1: a core, fitted stones on all four faces, a cap and snow."""
    put(box('ChimneyCore', (w - .04, w - .04, z1 - z0), (cx, cy, (z0 + z1) / 2), STONE2), parent)
    M = Mesher(); rows = max(2, int((z1 - z0) / .17))
    for sy in (-1, 1):
        stones(M, cx - w / 2, cx + w / 2, cy + sy * (w / 2 - .02), z0, z1, d=.06, rows=rows, seed=seed + sy)
        stones(M, cy - w / 2, cy + w / 2, cx + sy * (w / 2 - .02), z0, z1, d=.06, axis='y', rows=rows, seed=seed + 5 + sy)
    M.out('ChimneyStone', STONE, parent)
    put(box('ChimneyCap', (w + .14, w + .14, .1), (cx, cy, z1 + .05), STONE2, bevel=.02), parent)
    put(blob('ChimneySnow', [{'co': (cx, cy, z1 + .12), 'r': .2, 'size': (1.7, 1.7, .55)}], SNOW, res=.025, ratio=.5), parent)
def wreath(parent, cx, cy, cz, r=.2):
    """An evergreen wreath on a front wall (facing -Y): berries round it, a red bow at the bottom."""
    put(torus('Wreath', r, r * .32, (cx, cy, cz), EVER, rot=(math.pi / 2, 0, 0), seg=16, ring=6), parent)
    M = Mesher()
    for k in range(9):
        a = k * TAU_ / 9 + .3
        if not 4.2 < a % TAU_ < 5.2: M.box((cx + r * math.cos(a), cy - r * .3, cz + r * math.sin(a)), (.035, .035, .035))
    M.out('WreathBerries', BERRY, parent)
    B = Mesher()
    for sx in (-1, 1):
        B.box((cx + sx * .06, cy - r * .35, cz - r), (.1, .03, .06), rot=(0, sx * .5, 0))
        B.box((cx + sx * .04, cy - r * .35, cz - r - .1), (.04, .02, .14), rot=(0, sx * .3, 0))
    B.out('WreathBow', BOW, parent)
def lantern(parent, cx, cy, cz, out=-1):
    """A wall lantern on a bracket: out -1 sticks out toward -Y (a front wall), -2 toward -X, 2 toward +X."""
    M = Mesher(); ax = abs(out) == 2; sg = 1 if out == 2 else -1
    arm = (sg * .14, 0) if ax else (0, sg * .14)
    M.box((cx + arm[0] * .7, cy + arm[1] * .7, cz + .2), (.2, .03, .03) if ax else (.03, .2, .03))
    lx, ly = cx + arm[0] * 1.6, cy + arm[1] * 1.6
    M.box((lx, ly, cz - .12), (.17, .17, .03)); M.box((lx, ly, cz + .12), (.19, .19, .03))
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): M.box((lx + a * .075, ly + b * .075, cz), (.02, .02, .24))
    M.box((lx, ly, cz + .18), (.04, .04, .08))
    M.out('LanternFrame', IRONK, parent)
    put(box('LanternGlass', (.13, .13, .22), (lx, ly, cz), LANTERN), parent)
    put(blob('LanternSnow', [{'co': (lx, ly, cz + .15), 'r': .07, 'size': (1.4, 1.4, .5)}], SNOW, res=.015, ratio=.5), parent)
def barrel(parent, cx, cy, h=.7, r=.26, snow=True):
    W_ = mat('BarrelWood', 0x8A5A36, .8)
    put(cone('Barrel', r * .9, r * .9, h, (cx, cy, h / 2), W_, verts=12), parent)
    put(cone('BarrelBulge', r, r, h * .5, (cx, cy, h / 2), W_, verts=12), parent)
    for zz in (h * .18, h * .82): put(torus('BarrelHoop', r * .93, .018, (cx, cy, zz), IRONK, seg=14, ring=4), parent)
    if snow: put(blob('BarrelSnow', [{'co': (cx, cy, h + .02), 'r': r * .75, 'size': (1.4, 1.4, .4)}], SNOW, res=.02, ratio=.5), parent)
def shrub(parent, cx, cy, cz, r=.3, name='Shrub'):
    put(blob(name, [{'co': (cx + a * r, cy + b * r, cz + c * r), 'r': r * .75} for a, b, c in ((0, 0, 0), (.5, .1, -.15), (-.5, -.1, -.1), (.1, .4, .2))], EVER, res=.04, ratio=.5), parent)
    put(blob(name + 'Snow', [{'co': (cx + a * r * .3, cy, cz + r * .62), 'r': r * .45, 'size': (1.2, 1.2, .55)} for a in (-1, 1)], SNOW, res=.025, ratio=.5), parent)
def bench(parent, cx, cy, w=1.3):
    M = Mesher()
    for k in range(3): M.box((cx, cy - .12 + k * .13, .45), (w, .11, .04))
    for k in range(2): M.box((cx, cy + .2, .62 + k * .16), (w, .03, .1), rot=(-.15, 0, 0))
    for sx in (-1, 1):
        M.box((cx + sx * (w / 2 - .1), cy - .1, .22), (.06, .06, .45)); M.box((cx + sx * (w / 2 - .1), cy + .18, .4), (.06, .06, .8))
    M.out('Bench', mat('BenchWood', 0x6E4A2E, .8), parent)
    put(blob('BenchSnow', [{'co': (cx + a * w * .3, cy + .02, .47), 'r': .09, 'size': (2.6, 1.6, .4)} for a in (-1, 0, 1)], SNOW, res=.02, ratio=.5), parent)
def aboard(parent, cx, cy, lines=3):
    """A chalk sandwich board on the sidewalk, a few lines chalked on its front."""
    M, C, L = Mesher(), Mesher(), Mesher()
    for sy, a in ((-1, -.22), (1, .22)):
        M.box((cx, cy + sy * .1, .42), (.56, .035, .84), rot=(a, 0, 0))
        C.box((cx, cy + sy * .12, .47), (.46, .02, .6), rot=(a, 0, 0))
    for k in range(lines):   # on the front face, which leans back: its y follows the lean with height
        zz = .66 - k * .15
        L.box((cx - .04 + (k % 2) * .05, cy - .1 - .028 + (zz - .42) * math.tan(.22), zz), (.28 - (k % 2) * .1, .012, .025), rot=(-.22, 0, 0))
    M.out('BoardFrame', mat('BenchWood', 0x6E4A2E, .8), parent); C.out('Chalk', mat('Chalk', 0x2B2E2C, .9), parent)
    L.out('ChalkWriting', mat('ChalkLines', 0xE8E2D4, .9), parent)
def crate(M, cx, cy, cz, w=.55, d=.4, h=.3):
    for sy in (-1, 1): M.box((cx, cy + sy * (d / 2 - .015), cz), (w, .03, h))
    for sx in (-1, 1): M.box((cx + sx * (w / 2 - .015), cy, cz), (.03, d, h))
    M.box((cx, cy, cz - h / 2 + .015), (w, d, .03))
def hang_sign(parent, emblem, AWN, bx, by, bz, w=.6, h=.55, board=None):
    """A sign hung from an iron arm out of a side wall (the wall at bx - .8, the arm along +X), carved with `emblem`
    on both faces."""
    M = Mesher()
    M.box((bx - .38, by, bz + h / 2 + .14), (.85, .035, .035)); M.box((bx - .62, by, bz + h / 2 - .05), (.03, .03, .4), rot=(0, .9, 0))
    for sy in (-1, 1): M.box((bx + sy * w * .3, by, bz + h / 2 + .07), (.015, .015, .14))
    M.out('SignArm', IRONK, parent)
    g = empty('HangSign', (bx, by, bz), parent)
    put(box('HangBoard', (w, .05, h), (bx, by, bz), board or mat('ShopWood', 0x8A5A36, .75), bevel=.012), g)
    put(box('HangEdge', (w + .06, .035, h + .06), (bx, by, bz), mat('ShopTrim', 0xEFE3C8, .7), bevel=.01), g)
    for turn in (0, math.pi):
        e = empty('HangFace', (bx, by, bz), g)
        emblem(bx, by - .045, bz, e, AWN)
        e.rotation_euler.z = turn
    g.rotation_euler.z = math.pi / 2
    put(blob('SignArmSnow', [{'co': (bx - .38, by, bz + h / 2 + .17), 'r': .03, 'size': (14.0, 1.4, .6)}], SNOW, res=.012, ratio=.5), parent)
SHOP_COMMON = dict(TRIM=mat('ShopTrim', 0xEFE3C8, .7), FLOOR=mat('ShopFloor', 0x7A5234, .8), ROOF=mat('ShopRoof', 0x3E2B23, .85),
                   WOOD=mat('ShopWood', 0x8A5A36, .75), WGLASS=glow('ShopGlass', 0x6E5A3E, 2.0, .08))   # lit from inside: warm at night
def parcel(x, y, z, sh, AWN):   # the general store's lantern-and-parcel: a parcel tied with string
    put(box('Emblem', (.34, .04, .26), (x, y, z), SHOP_COMMON['TRIM'], bevel=.01), sh)
    put(box('EmblemTie', (.04, .045, .28), (x, y - .005, z), AWN), sh)
    put(box('EmblemTie', (.36, .045, .04), (x, y - .005, z), AWN), sh)
def cash_register(parent_, cx, cy, cz, s=1.0):
    """An old brass cash register on a wooden cash drawer, keys toward -Y: a sloped bed of round keys in rows, a crank on
    its right side, and the tall back with the sale tabs showing in a little window. Built facing -Y, then turned round
    so the keys face the keeper behind the counter (+Y; Christian: it stood backwards in the hardware store and diner)."""
    parent = empty('Register', (cx, cy, cz), parent_)
    BR, BRD = mat('RegBrass', 0xC9A15A, .3), mat('RegBrassDark', 0x8A6A32, .4)
    KEY, TAB = mat('RegKey', 0xF2EAD6, .4), mat('RegTab', 0xF4EBD8, .5)
    put(box('RegisterDrawer', (.46 * s, .44 * s, .1 * s), (cx, cy, cz + .05 * s), mat('RegWood', 0x5A3A26, .6), bevel=.01 * s), parent)
    put(box('RegisterPull', (.08 * s, .02 * s, .025 * s), (cx, cy - .225 * s, cz + .05 * s), BR), parent)
    put(box('RegisterBody', (.42 * s, .3 * s, .2 * s), (cx, cy + .06 * s, cz + .2 * s), BR, bevel=.025 * s), parent)
    a = math.radians(32)
    put(box('RegisterBed', (.4 * s, .2 * s, .04 * s), (cx, cy - .13 * s, cz + .17 * s), BRD, rot=(a, 0, 0)), parent)
    K = Mesher()
    for r_ in range(3):
        for c_ in range(7):
            t = -.07 + r_ * .07
            K.box((cx + (-.15 + c_ * .05) * s, cy + (-.13 + t * math.cos(a)) * s, cz + (.2 + t * math.sin(a)) * s), (.03 * s, .03 * s, .03 * s), rot=(a, 0, 0))
    K.out('RegisterKeys', KEY, parent)
    put(box('RegisterBack', (.34 * s, .12 * s, .22 * s), (cx, cy + .13 * s, cz + .4 * s), BR, bevel=.02 * s), parent)
    put(box('RegisterCrest', (.24 * s, .1 * s, .06 * s), (cx, cy + .13 * s, cz + .54 * s), BR, bevel=.02 * s), parent)
    put(box('RegisterWindow', (.24 * s, .01 * s, .08 * s), (cx, cy + .068 * s, cz + .43 * s), mat('RegGlass', 0x2A2420, .2)), parent)
    T_ = Mesher()
    for k in range(3): T_.box((cx + (-.07 + k * .07) * s, cy + .06 * s, cz + .43 * s), (.05 * s, .01 * s, .06 * s))
    T_.out('RegisterTabs', TAB, parent)
    put(cone('RegisterCrankHub', .035 * s, .035 * s, .03 * s, (cx + .225 * s, cy + .05 * s, cz + .22 * s), BRD, verts=10, rot=(0, math.pi / 2, 0)), parent)
    put(box('RegisterCrank', (.02 * s, .02 * s, .14 * s), (cx + .245 * s, cy + .05 * s, cz + .16 * s), BRD), parent)
    put(cone('RegisterCrankKnob', .02 * s, .02 * s, .05 * s, (cx + .27 * s, cy + .05 * s, cz + .1 * s), mat('RegWood', 0x5A3A26, .6), verts=8, rot=(0, math.pi / 2, 0)), parent)
    parent.rotation_euler.z = math.pi
def holed(M, y0, y1, x0, x1, z0, z1, holes):
    """A wall along x between y0 and y1, from x0 to x1 and z0 to z1, with rectangular holes (x0, x1, z0, z1)."""
    hs = sorted(h for h in holes if h[1] > x0 and h[0] < x1 and h[3] > z0 and h[2] < z1)
    xs = [x0] + [c for h in hs for c in (max(h[0], x0), min(h[1], x1))] + [x1]
    for a_, b_ in zip(xs[0::2], xs[1::2]):
        if b_ - a_ > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (b_ - a_, y1 - y0, z1 - z0))
    for h in hs:
        a_, b_ = max(h[0], x0), min(h[1], x1)
        if h[2] - z0 > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + h[2]) / 2), (b_ - a_, y1 - y0, h[2] - z0))
        if z1 - h[3] > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (h[3] + z1) / 2), (b_ - a_, y1 - y0, z1 - h[3]))
def clay_shell(name, x, w, d, T, FL, CH, RF, FH, panes, door, light, keeper, solid=(), glass=(), steps=True, gaps=()):
    """A shop you only see in clay (build_<shop>.py, build_<shop>_inside.py): its colliders, window glass, ceiling and markers.
    w x d, walls T thick, floor FL, ceiling CH, roof RF, the front wall's top FH; panes and door: openings (x0, x1, z0, z1),
    glass in the panes; solid, glass: more boxes (centre, size); gaps: openings without glass."""
    root = item('Town_' + name.lower(), x); g = empty(name + 'Body', (0, 0, 0)); X2 = w / 2
    W = Mesher()
    holed(W, 0, T, -X2, X2, -.4, FH, [*panes, *gaps, door])
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RF - .4) / 2), (T, d, RF + .4))
    W.box((0, d - T / 2, (RF - .4) / 2), (w - 2 * T, T, RF + .4))
    W.box((0, d / 2, (FL - .43) / 2), (w - 2 * T, d - 2 * T, FL + .37)); W.box((0, d / 2 + .2, RF + .09), (w + .1, d - .3, .18))
    dx, dw = (door[0] + door[1]) / 2, door[1] - door[0]
    W.box((dx, T / 2, FL - .01), (dw + .1, T + .04, .04))
    if steps: W.box((dx, -.2, FL / 2), (dw + .6, .4, FL)); W.box((dx, -.55, FL / 4), (dw + .9, .3, FL / 2))
    for c, s in solid: W.box(c, s)
    W.out(name + 'Outside-colonly', STONE, g)
    GL = Mesher()
    for x0, x1, z0, z1 in panes: GL.box(((x0 + x1) / 2, T / 2, (z0 + z1) / 2), (x1 - x0, .02, z1 - z0))
    for c, s in glass: GL.box(c, s)
    GL.out(name + 'Glass', mat('ClearGlass', 0xCFE3EA, .05), g)   # shop.gd makes it see-through
    put(box(name + 'Ceiling', (w - 2 * T, d - 2 * T, .04), (0, d / 2, CH + .02), mat('ShopCeiling', 0xD9C9A8, .9)), g)   # `Ceiling` tells the game you are indoors
    g.location = (x, 0, 0); parent_keep(g, root)
    empty('ShopLight', (x + light[0], light[1], light[2]), root); empty('Shopkeeper', (x + keeper[0], keeper[1], keeper[2]), root)
    return g

def build_shop(name, x, p, siding, awning, emblem):
    """A small shop (see Town_shop above): `p` prefixes its own siding and awning materials, `emblem` draws the sign's
    carving."""
    sh = item(name, x)
    TRIM, FLOOR, ROOF, WOOD, WGLASS = (SHOP_COMMON[k] for k in ('TRIM', 'FLOOR', 'ROOF', 'WOOD', 'WGLASS'))
    SIDING, AWN = mat(p + 'Siding', siding, .8), mat(p + 'Awning', awning, .8)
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
        put(box('Roof', (span, SD + 2 * OV, .14), (x + s * half / 2 + nx * .07, SD / 2, zc + nz * .07), ROOF, rot=(0, s * slope, 0)), sh)
        put(box('RoofSnow', (span - .1, SD + 2 * OV - .1, .1), (x + s * half / 2 + nx * .18, SD / 2, zc + nz * .18), SNOW, rot=(0, s * slope, 0)), sh)
    for yy, n in ((0, 'GableF'), (SD, 'GableB')):
        put(poly(n, [(x - SW / 2, yy - T / 2, H), (x + SW / 2, yy - T / 2, H), (x, yy - T / 2, H + RISE), (x - SW / 2, yy + T / 2, H), (x + SW / 2, yy + T / 2, H), (x, yy + T / 2, H + RISE)],
                 [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], SIDING), sh)
    put(box('Fascia', (SW + .1, .08, .12), (x, -.05, H), TRIM), sh)
    # the sign: a carved board with a little lantern-and-parcel emblem
    put(box('Sign', (2.0, .08, .6), (x, -.12, H + .45), WOOD, bevel=.02), sh)
    put(box('SignEdge', (2.1, .05, .68), (x, -.09, H + .45), TRIM, bevel=.01), sh)
    emblem(x, -.17, H + .45, sh, AWN)
    empty('SignText', (x, -.17, H + .45), sh)   # where the game writes the shop's name
    # the door: a hinged panel with a window, hinge on the left (x = -DW/2)
    dp = empty('ShopDoor', (x - DW / 2, T / 2, 0), sh)
    put(box('DoorPanel', (DW - .04, .06, DH - .12), (x, T / 2, DH / 2 + .05), WOOD, bevel=.01), dp)   # clears the threshold (shop_details)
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
    return sh
build_shop('Town_shop', 70, 'Shop', 0x4F6B5A, 0xB0413A, parcel)

# ---------------------------------------------------------------- Maplewood Falls: the shops round the square
# Three shops on the square's north side, each the general store's build in its own colours, with a carved emblem on the
# sign and the shop's name written beside it by the game (SignText). Their interiors are the same shelves and counter.
INK = mat('SignInk', 0x2A2220, .6)
# the grocery is walk-in now: town_map.py grocery_bld builds Town_grocery

# ---------------------------------------------------------------- the town inn (for sale)
# The bigger inn the keeper can buy one day, closed up for now (no inside). All you see is clay (build_inn.py, clay_inn.glb): here are
# the dark glass in its front and side windows, what you bump into and the porch light, on the same measurements. Origin at the
# middle of its front wall on the ground, front facing Blender -Y (Godot +Z). The for-sale sign beside it: clay_forsale.glb.
x = 160
inn = item('Town_inn', x)
IW, ID, IH, RISE, PD = 12.0, 9.0, 6.0, 2.6, 2.4
G_ = Mesher()
for wx, wz, h in [(w, 1.55, 1.4) for w in (-4.4, -2.3, 2.3, 4.4)] + [(w, 4.55, 1.2) for w in (-4.4, -2.2, 0.0, 2.2, 4.4)]: G_.box((x + wx, .06, wz), (1.06, .03, h + .06))
for sx in (-1, 1):
    for wy in (2.6, 6.4):
        for wz, h in ((1.55, 1.4), (4.55, 1.2)): G_.box((x + sx * (IW / 2 - .06), wy, wz), (.03, 1.06, h + .06))
G_.out('InnGlass', glow('InnGlass', 0x6E5A3E, 2.0, .1), inn)
B_ = Mesher(); B_.box((x, ID / 2, IH / 2 - .2), (IW, ID, IH + .4))
n_ = len(B_.v); B_.v += [(x + a * (IW / 2 + .4), y_, z_) for a in (-1, 1) for y_, z_ in ((-.4, IH), (ID + .4, IH), (ID / 2, IH + RISE + .4))]; B_.f += [tuple(n_ + i for i in f) for f in ((0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5))]
B_.box((x, -1.3, 3.22), (11.8, 3.0, .2), rot=(math.radians(14), 0, 0))                                                                      # the porch's roof
B_.box((x - IW / 2 - .66, ID / 2, 2.6), (1.36, 1.42, 5.8))                                                                                  # the west chimney
for px in (-5.5, -1.7, 1.7, 5.5): B_.box((x + px, -PD + .15, 1.6), (.26, .26, 2.6))
for sx in (-1, 1): B_.box((x + sx * 3.6, -PD + .15, .77), (3.7, .14, .95)); B_.box((x + sx * 5.5, -PD / 2 + .05, .77), (.14, 2.1, .95)); B_.box((x + sx * 3.35, -.95, .85), (.6, .8, 1.1))   # rails, rockers
B_.box((x + 1.66, -.42, .62), (.66, .36, .6)); B_.box((x + IW / 2 + .22, 4.5, .55), (.4, .56, 1.2)); B_.box((x + 3.4, ID + .31, .36), (3.8, .58, .75))   # luggage, sled, woodpile
B_.box((x, ID + .55, .15), (1.7, 1.12, .34)); B_.box((x, ID + 1.28, .06), (1.3, .36, .2))                                                   # the back stoop
B_.out('InnBody-colonly', STONE, inn)
pd_ = empty('PorchDeck', (x, 0, 0), inn); P_ = Mesher()   # boards underfoot (audio.gd)
P_.box((x, -PD / 2, .1), (IW - .6, PD, .44))
for k in range(3): P_.box((x, -PD - .18 - k * .34, (.22 - k * .1) / 2 - .1), (2.6, .36, .22 - k * .1 + .2))
P_.out('PorchBoards-colonly', STONE, pd_)
empty('InnPorchLight', (x, -.6, 2.85), inn)

# ---------------------------------------------------------------- lettering
# Signs carry real modelled letters cut from two display fonts in blender/fonts (Ultra: Apache 2.0, Bungee: OFL; their
# licences sit beside them), not the game's pixel font.
from mathutils import Matrix
FONT_DIR, _fonts = os.path.join(HERE, 'fonts'), {}
def letters(name, txt, fnt, size, depth, at, m, parent, width=None, height=None, tilt=0.0, res=3, space=1.0, grow=0.0, turn=0.0):
    """`txt` as one mesh standing up and facing -Y, its box centred on `at`, scaled to fit `width` and `height` if given;
    `tilt` turns it in its own plane (radians, anticlockwise as you read it). `grow` fattens every stroke by that much (font
    units) but scales as the plain text would, so a grown copy behind the text is its outline."""
    if fnt not in _fonts: _fonts[fnt] = bpy.data.fonts.load(os.path.join(FONT_DIR, fnt))
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = txt; cu.font = _fonts[fnt]; cu.size = size; cu.extrude = depth / 2
    cu.align_x = 'CENTER'; cu.resolution_u = res; cu.space_character = space; cu.offset = grow
    tmp = bpy.data.objects.new(name, cu); coll().objects.link(tmp); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp); bpy.data.curves.remove(cu)
    xs, ys = [v.co.x for v in me.vertices], [v.co.y for v in me.vertices]
    fit = ([width / (max(xs) - min(xs) - 2 * grow)] if width else []) + ([height / (max(ys) - min(ys) - 2 * grow)] if height else [])
    k = min(fit) if fit else 1.0
    me.transform(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Rotation(tilt, 4, 'Z')
                 @ Matrix.Diagonal((k, k, 1, 1)) @ Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, 0)))
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); coll().objects.link(o); return put(o, parent)

# ---------------------------------------------------------------- the town sign
# The old roadside kind (Christian's reference): a painted plank board between two square posts. Twin snowy peaks with
# shaded flanks over a row of pines on a pale winter sky, a dark forest band across the bottom, WELCOME TO and
# MAPLEWOOD FALLS in cream Ultra and "Population 1,887" between two little red maple leaves. Snow along the top, stone
# footings, shrubs, and two ground uplights (Uplight empties: town.gd puts a spotlight in each, in the street lamps'
# tint, aimed at the SignAim empty).
x = 180
wl = item('Town_welcome', x)   # clay (build_street.py welcome): here are what you bump into and the game's markers
W_ = Mesher(); W_.box((x, 0, 1.55), (5.1, .28, 3.5))
for sx in (-1, 1): W_.box((x + sx * 2.42, 0, .2), (.66, .66, .7))
W_.out('SignBoard-colonly', STONE, wl)
empty('SignAim', (x, -.045, 1.95), wl)
for sx in (-1, 1): empty('Uplight', (x + sx * 1.2, -1.35 + .13 * math.sin(math.radians(35)), .24 + .13 * math.cos(math.radians(35))), wl)

# built here, after letters(), which its section signs use
_CW = [(-2.6, -1.2, .8, 2.2), (1.2, 2.6, .8, 2.2)]   # the cottages' windows (clay_front.py CWIN)
clay_shell('Records', 140, 6.0, 5.0, .2, .05, 3.15, 3.2, 3.2, _CW, (-.6, .6, 0, 2.3), (0, 2.5, 2.9), (1.4, 4.1, 0), steps=False, solid=[((0, -.28, -.01), (1.7, .52, .22))])
clay_shell('Hardware', 130, 6.0, 5.0, .2, .05, 3.15, 3.2, 3.2, _CW, (-.6, .6, 0, 2.3), (0, 2.5, 2.9), (1.4, 4.1, 0), steps=False, solid=[   # the porch and the lumber shed
    ((0, -.85, -.15), (6.3, 1.7, .7)), ((0, -1.9, -.2), (1.7, .36, .6)), *[((x_, -1.6, 1.4), (.16, .16, 2.5)) for x_ in (-3.07, -.95, .95, 3.07)], *[((s_ * 3.07, -.8, .65), (.1, 1.5, .95)) for s_ in (-1, 1)],
    ((0, -.95, 2.95), (6.6, 2.1, .16)), *[((4.3, y_, 1.0), (.14, .14, 2.4)) for y_ in (.3, 2.5, 4.7)], ((3.78, 2.5, 2.55), (1.75, 5.1, .16)), ((3.66, 2.5, .3), (1.16, 4.1, .75))])
exec(compile(open(os.path.join(HERE, 'post_office.py'), encoding='utf8').read(), os.path.join(HERE, 'post_office.py'), 'exec'))
exec(compile(open(os.path.join(HERE, 'gas_station.py'), encoding='utf8').read(), os.path.join(HERE, 'gas_station.py'), 'exec'))

# ---------------------------------------------------------------- Maplewood Falls: the whole town (town_map.py)
exec(compile(open(os.path.join(HERE, 'town_map.py'), encoding='utf8').read(), os.path.join(HERE, 'town_map.py'), 'exec'))

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 480
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Town_street': (6, 0), 'Town_car': (1.6, .7), 'Town_shop': (3.2, 2)}.get(rt.name, (4, 2))
        cam.location = rt.location + Vector((1.6 * k, -2.6 * k, tz + .9 * k)); cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

ONLY = ARGS[ARGS.index('--only') + 1].split(',') if '--only' in ARGS else None   # e.g. --only Town_car: write just those
for rt in roots:
    if ONLY and rt.name not in ONLY:
        continue
    rt.location = (0, 0, 0)
    bpy.ops.object.select_all(action='DESELECT')
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, rt.name.lower() + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                              export_image_format='WEBP')   # Godot's JPEG decoder refused Blender's albedo/roughness
print('TOWN_OK', len(roots))
