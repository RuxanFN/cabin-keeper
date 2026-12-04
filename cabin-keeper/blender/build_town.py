"""
Town pieces for the Godot 2.0 spike (godot/): a street, a car that parks, a street lamp and one small shop.

  blender.exe -b --factory-startup --python build_town.py -- <out_dir> [--preview <preview_dir>]

<out_dir> is normally godot/assets/models. Writes one .glb per piece (town_street.glb, town_car.glb, town_lamp.glb,
town_shop.glb), so each Godot scene instances only its own model. Godot imports the .glb directly (no glb_to_json step). Metres, Blender Z up; the glTF export turns
+Z into Godot's up and -Y into Godot's +Z.

  Town_street  40 m of snowy road along X: asphalt, lane dashes, parking bays on the -Y side (Godot +Z, the building
               side), curbs, sidewalks (top at .15), plowed snow banks and the snowy ground beyond.
  Town_car     a little station wagon, front toward Blender +Y (Godot -Z, Godot's forward). "WheelFL/FR/BL/BR" are
               pivots at each axle so the game can spin them; "DriverOut" marks where the driver steps out (right side, by the curb).
  Town_lamp    a street lamp; "LampLight" marks the bulb.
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
x = 0
st = item('Town_street', x)
ASPH, DASH, CURB, WALK = mat('Asphalt', 0x3A3B42, .92), mat('LaneDash', 0xE9D9A6, .7), mat('Curb', 0x8B8A88, .85), mat('Sidewalk', 0x9C9792, .9)
L = 40.0
put(box('Road', (L, 6.4, .1), (x, 0, -.05), ASPH), st)
for k in range(14):
    put(box('Dash', (1.4, .12, .01), (x - L / 2 + 1.5 + k * 2.9, 0, .004), DASH), st)
for k in range(6):   # parallel-parking ticks along the shop-side curb, 5.5 m apart
    put(box('BayLine', (.1, 1.9, .01), (x - 13.75 + k * 5.5, -2.25, .004), DASH), st)
for s in (-1, 1):
    put(box('Curb', (L, .2, .16), (x, s * 3.3, .07), CURB, bevel=.02), st)
    put(box('Sidewalk', (L, 2.4, .15), (x, s * 4.6, .075), WALK), st)
    put(box('Ground', (L, 10, .12), (x, s * 10.8, .06), SNOW), st)
    put(box('Slush', (L, .45, .012), (x, s * 2.98, .006), SNOWD), st)
    # plowed banks along the far curb only, so the parking bays stay clear on the shop side
    if s > 0:
        put(blob('Bank', [{'co': (x - L / 2 + .8 + k * 1.3, s * 3.0, .05), 'r': .32 + .08 * ((k * 7) % 3), 'size': (2.2, 1.0, .5)} for k in range(30)], SNOW, res=.06, ratio=.5), st)
    if s > 0: put(blob('WalkDrift', [{'co': (x - L / 2 + 1 + k * 2.6, s * 5.85, .15), 'r': .22 + .06 * ((k * 5) % 3), 'size': (2.6, 1.0, .45)} for k in range(15)], SNOW, res=.05, ratio=.5), st)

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
    put(box('DoorSeam', (.012, .02, .5), (x + s * .905, .15, .7), mat('Seam', 0x5A221C, .8)), car)
    put(box('DoorSeam', (.012, .02, .5), (x + s * .905, -.75, .7), mat('Seam', 0x5A221C, .8)), car)
    put(box('Handle', (.02, .14, .03), (x + s * .91, .0, .84), CHROME), car)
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

# ---------------------------------------------------------------- the street lamp
x = 60
lp = item('Town_lamp', x)
IRON, LGLASS = mat('LampIron', 0x2A2826, .5), mat('LampGlass', 0xFFE6A8, .2)
put(cone('LampBase', .16, .11, .35, (x, 0, .175), IRON, verts=8), lp)
put(cone('LampPost', .06, .045, 3.0, (x, 0, 1.85), IRON, verts=8), lp)
put(box('LampArm', (.05, .5, .05), (x, .22, 3.3), IRON), lp)
put(cone('LampHood', .02, .26, .2, (x, .45, 3.24), IRON, verts=8), lp)
put(ico('LampBulb', .12, (x, .45, 3.05), LGLASS, sub=2), lp)
put(blob('LampSnow', [{'co': (x, .45, 3.36), 'r': .14, 'size': (1.4, 1.4, .4)}], SNOW, res=.02, ratio=.5), lp)
empty('LampLight', (x, .45, 3.0), lp)

# ---------------------------------------------------------------- the shop
x = 70
sh = item('Town_shop', x)
SIDING, TRIM, FLOOR, ROOF, WOOD, AWN = mat('ShopSiding', 0x4F6B5A, .8), mat('ShopTrim', 0xEFE3C8, .7), mat('ShopFloor', 0x7A5234, .8), mat('ShopRoof', 0x3E2B23, .85), mat('ShopWood', 0x8A5A36, .75), mat('Awning', 0xB0413A, .8)
WGLASS = mat('ShopGlass', 0x3A4A58, .08)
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
    put(box('Roof', (span, SD + OV * 2, .14), (x + s * half / 2 + nx * .07, SD / 2, zc + nz * .07), ROOF, rot=(0, s * slope, 0)), sh)
    put(box('RoofSnow', (span - .1, SD + OV * 2 - .1, .1), (x + s * half / 2 + nx * .18, SD / 2, zc + nz * .18), SNOW, rot=(0, s * slope, 0)), sh)
for yy, n in ((0, 'GableF'), (SD, 'GableB')):
    put(poly(n, [(x - SW / 2, yy - T / 2, H), (x + SW / 2, yy - T / 2, H), (x, yy - T / 2, H + RISE), (x - SW / 2, yy + T / 2, H), (x + SW / 2, yy + T / 2, H), (x, yy + T / 2, H + RISE)],
             [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], SIDING), sh)
put(box('Fascia', (SW + .1, .08, .12), (x, -.05, H), TRIM), sh)
# the sign: a carved board with a little lantern-and-parcel emblem
put(box('Sign', (2.0, .08, .6), (x, -.12, H + .45), WOOD, bevel=.02), sh)
put(box('SignEdge', (2.1, .05, .68), (x, -.09, H + .45), TRIM, bevel=.01), sh)
put(box('Emblem', (.34, .04, .26), (x, -.17, H + .45), TRIM, bevel=.01), sh)
put(box('EmblemTie', (.04, .045, .28), (x, -.175, H + .45), AWN), sh)
put(box('EmblemTie', (.36, .045, .04), (x, -.175, H + .45), AWN), sh)
# the door: a hinged panel with a window, hinge on the left (x = -DW/2)
dp = empty('ShopDoor', (x - DW / 2, T / 2, 0), sh)
put(box('DoorPanel', (DW - .04, .06, DH - .02), (x, T / 2, DH / 2), WOOD, bevel=.01), dp)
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

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 480
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Town_street': (6, 0), 'Town_car': (1.6, .7), 'Town_lamp': (1.3, 1.8), 'Town_shop': (3.2, 2)}[rt.name]
        cam.location = rt.location + Vector((1.6 * k, -2.6 * k, tz + .9 * k)); cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots:
    rt.location = (0, 0, 0)
    bpy.ops.object.select_all(action='DESELECT')
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, rt.name.lower() + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('TOWN_OK', len(roots))
