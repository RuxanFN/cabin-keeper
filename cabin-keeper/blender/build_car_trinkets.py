"""
Trinkets for the keeper's car's dash top (godot/scripts/car_trinkets.gd, the Decorate panel's "Dash" category).

  blender.exe -b --factory-startup --python build_car_trinkets.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/car_trinkets.glb. Each top-level node stands on z 0 at its own origin on a felt pad, its face toward
Blender -Y (toward the driver; Godot +Z), all about 7 to 9 cm tall (glTF Y up):
  Trinket_moose   a carved, painted wooden moose bobblehead in a red scarf; its head rides on the "Bob" pivot (the
                  neck's spring: the game wobbles it with the car's bumps and turns).
  Trinket_globe   a snow globe on a turned walnut base: a tiny log cabin with a lit window, two pines and snow drifts
                  under a glass dome (material GlobeGlass: the game makes it see-through), flakes hanging in the water.
  Trinket_owl     a hand-carved owl on a birch-log slice: carved feather rows, big amber eyes, ear tufts, folded wings.
Reuses the helpers in build_models.py (above the Biscuit marker).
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
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o

FELT = mat('TrinketFelt', 0x2E3B2C, .95)
EYE = mat('TrinketEye', 0x141110, .25)
def pad(g, x, r=.026):
    put(turned('Pad', (x, 0, 0), (x, 0, .004), [(0, r), (1, r * .97)], FELT, seg=20), g)

# ---------------------------------------------------------------- the moose bobblehead
WOOD = mat('MooseWood', 0x7A4E2C, .6)
DARKW = mat('MooseDark', 0x4A2E1B, .6)
ANTLER = mat('MooseAntler', 0xD9C49A, .55)
SCARF = mat('MooseScarf', 0xB0362A, .85)
SCARF2 = mat('MooseScarfStripe', 0xEFE6D2, .85)
NOSE = mat('MooseNose', 0x2B1A12, .5)
x = 0
g = item('Trinket_moose', x)
pad(g, x, .03)
put(turned('Plinth', (x, 0, .004), (x, 0, .012), [(0, .028), (.5, .029), (1, .026)], DARKW, seg=20), g)
put(ico('Body', .022, (x, .004, .038), WOOD, scale=(1, 1.45, .95), sub=3), g)
put(ico('Hump', .014, (x, .012, .052), WOOD, scale=(1.1, 1.2, .8), sub=2), g)
for sx in (-1, 1):
    for sy in (-1, 1):
        lx, ly = x + sx * .011, .004 + sy * .02
        put(turned('Leg', (lx, ly, .012), (lx, ly, .032), [(0, .0045), (.15, .0055), (.6, .0042), (1, .0055)], WOOD, seg=8), g)
        put(turned('Hoof', (lx, ly, .012), (lx, ly, .016), [(0, .005), (1, .0045)], DARKW, seg=8), g)
put(turned('Tail', (x, .034, .044), (x, .04, .036), [(0, .003), (1, .0015)], DARKW, seg=6), g)
put(torus('Scarf', .0135, .0038, (x, -.012, .052), SCARF, rot=(math.radians(70), 0, 0), seg=18, ring=6), g)
put(torus('ScarfStripe', .0136, .0012, (x, -.0128, .0565), SCARF2, rot=(math.radians(70), 0, 0), seg=18, ring=4), g)
put(box('ScarfTail', (.008, .003, .02), (x + .008, -.022, .042), SCARF, rot=(.2, 0, .2), bevel=.0012), g)
put(box('ScarfFringe', (.008, .0032, .002), (x + .0095, -.0235, .0315), SCARF2, rot=(.2, 0, .2)), g)
# the head on its spring: Bob sits at the top of the neck; everything above is built in place and hung on it
bob = empty('Bob', (x, -.014, .058), g)
put(turned('Spring', (x, -.014, .052), (x, -.016, .064), [(0, .003), (1, .003)], mat('MooseSpring', 0xBFC2C4, .3), seg=6), bob)
put(ico('Head', .013, (x, -.022, .07), WOOD, scale=(1, 1.15, 1), sub=3), bob)
put(ico('Muzzle', .01, (x, -.038, .066), WOOD, scale=(1, 1.4, .9), sub=2), bob)
put(ico('Snout', .0085, (x, -.048, .064), DARKW, scale=(1.05, .8, .85), sub=2), bob)
for sx in (-1, 1):
    put(ico('Nostril', .0018, (x + sx * .004, -.054, .065), NOSE, sub=1), bob)
    put(ico('Eye', .0022, (x + sx * .0085, -.031, .075), EYE, sub=1), bob)
    put(ico('EyeGlint', .0007, (x + sx * .0083, -.0332, .0762), mat('TrinketGlint', 0xFFFFFF, .2), sub=1), bob)
    put(ico('Ear', .004, (x + sx * .012, -.016, .082), WOOD, scale=(1.6, .5, .8), sub=2, rot=(0, sx * .5, 0)), bob)
    # palmate antlers: a beam out to the side, a flat palm, four tines along its top edge
    bx = x + sx * .008
    put(turned('AntlerBeam', (bx, -.018, .08), (bx + sx * .014, -.016, .088), [(0, .0026), (1, .0022)], ANTLER, seg=6), bob)
    put(ico('AntlerPalm', .011, (bx + sx * .022, -.015, .093), ANTLER, scale=(1.2, .28, .7), sub=2, rot=(0, -sx * .35, 0)), bob)
    for k in range(4):
        tx = bx + sx * (.014 + k * .0055)
        tz = .1 + .0015 * k - (.004 if k == 3 else 0)
        put(cone('Tine', .0022, .0006, .009, (tx, -.015, tz + .004), ANTLER, verts=6, rot=(0, sx * (.25 + k * .12), 0)), bob)
put(ico('Bell', .0045, (x, -.034, .052), mat('MooseBell', 0x2F2A26, .5), scale=(1, .8, 1.5), sub=2), bob)   # the dewlap

# ---------------------------------------------------------------- the snow globe
x = .12
g = item('Trinket_globe', x)
WAL = mat('GlobeWalnut', 0x5A3A22, .45)
BRASS = mat('GlobeBrass', 0xC9A24A, .3)
GLASS = mat('GlobeGlass', 0xDDE8EE, .05)
SNOW = mat('GlobeSnow', 0xF4F6F7, .8)
LOG = mat('GlobeLog', 0x6B4428, .8)
ROOF = mat('GlobeRoof', 0x8E3A2C, .7)
PINE = mat('GlobePine', 0x2F5A3C, .8)
LIT = mat('GlobeWindow', 0xFFC266, .4)
b = LIT.node_tree.nodes.get('Principled BSDF')
b.inputs['Emission Color'].default_value = (1.0, .6, .2, 1); b.inputs['Emission Strength'].default_value = 1.5
pad(g, x, .032)
put(turned('Base', (x, 0, .004), (x, 0, .026), [(0, .031), (.15, .033), (.35, .03), (.7, .027), (.85, .029), (1, .026)], WAL, seg=28), g)
put(torus('BaseRing', .0262, .0016, (x, 0, .026), BRASS, seg=28, ring=6), g)
put(box('Plaque', (.016, .002, .006), (x, -.0305, .015), BRASS, rot=(-.12, 0, 0), bevel=.0006), g)
R = .028
C = Vector((x, 0, .026 + R * .82))
put(ico('Glass', R, C, GLASS, sub=4), g)
put(ico('Drift', R * .86, (x, 0, .03), SNOW, scale=(1, 1, .28), sub=3), g)   # the snow floor inside the glass
# a tiny log cabin with a lit window and a red roof
cz = .034
put(box('Cabin', (.016, .012, .01), (x - .002, .004, cz + .005), LOG, bevel=.001), g)
for k in range(4):
    put(box('LogLine', (.0162, .0122, .0006), (x - .002, .004, cz + .0015 + k * .0025), mat('GlobeLogDark', 0x4A2E1B, .8)), g)
for sx in (-1, 1):
    put(box('RoofSide', (.0115, .015, .0014), (x - .002 + sx * .0045, .004, cz + .0125), ROOF, rot=(0, -sx * .65, 0)), g)
    put(box('RoofSnow', (.0105, .0145, .0012), (x - .002 + sx * .0046, .004, cz + .0137), SNOW, rot=(0, -sx * .65, 0)), g)
put(box('Window', (.004, .0008, .0035), (x - .002, -.0021, cz + .006), LIT), g)
put(box('Door', (.0035, .0008, .0055), (x + .003, -.0021, cz + .0035), mat('GlobeDoor', 0x3A2416, .8)), g)
put(box('Chimney', (.0025, .0025, .006), (x + .002, .007, cz + .016), mat('GlobeStone', 0x7D7770, .9)), g)
for (px, py, h) in ((-.014, .008, .022), (.011, .01, .017)):
    put(turned('Trunk', (x + px, py, cz - .002), (x + px, py, cz + .004), [(0, .0015), (1, .0012)], LOG, seg=6), g)
    for k, (r, z0) in enumerate(((.0065, .003), (.005, .009), (.0035, .014))):
        put(cone('PineTier', r * h / .022, .0004, .008 * h / .022, (x + px, py, cz + z0 * h / .022 + .004), PINE, verts=8), g)
        put(cone('PineSnow', r * h / .022 * .8, .0003, .003, (x + px, py, cz + z0 * h / .022 + .0068), SNOW, verts=8), g)
import random
rnd = random.Random(7)
for k in range(22):   # flakes hanging in the water
    while True:
        p = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.2, 1))) * R * .78
        if p.length < R * .8: break
    put(ico('Flake', .0009, C + p, SNOW, sub=1), g)

# ---------------------------------------------------------------- the carved owl
x = .24
g = item('Trinket_owl', x)
OWL = mat('OwlWood', 0x9C6B3E, .7)
OWLD = mat('OwlCarve', 0x6A4426, .7)
FACE = mat('OwlFace', 0xD9B98A, .7)
AMBER = mat('OwlAmber', 0xE0A030, .3)
BIRCH, BIRCHD = mat('OwlBirch', 0xE6E0D2, .8), mat('OwlBirchMark', 0x2E2B28, .8)
RING = mat('OwlRings', 0xC9A877, .8)
pad(g, x, .03)
put(turned('Log', (x, 0, .004), (x, 0, .016), [(0, .029), (1, .028)], BIRCH, seg=24), g)
put(turned('LogTop', (x, 0, .0158), (x, 0, .0163), [(0, .0275), (1, .0275)], RING, seg=24), g)
for k in range(3):
    put(torus('LogRing', .008 + k * .0065, .0004, (x, 0, .0163), mat('OwlRingLine', 0xA8875A, .8), seg=20, ring=3), g)
for k in range(7):   # the birch's dark marks round the side
    a = k * math.tau / 7 + .3
    put(box('BirchMark', (.006, .0015, .0016), (x + math.cos(a) * .0288, math.sin(a) * .0288, .007 + (k % 3) * .003), BIRCHD, rot=(0, 0, a + math.pi / 2)), g)
put(ico('OwlBody', .02, (x, 0, .036), OWL, scale=(1, .92, 1.15), sub=3), g)
put(ico('OwlBelly', .015, (x, -.008, .033), FACE, scale=(1, .6, 1.2), sub=3), g)
for row in range(4):   # carved feather chevrons on the belly
    for k in range(3 - row % 2):
        fx = x + (k - (1 if row % 2 == 0 else .5)) * .0065
        put(cone('Feather', .0022, .0002, .004, (fx, -.0168, .025 + row * .0055), OWLD, verts=6, rot=(math.radians(100), 0, 0)), g)
put(ico('OwlHead', .017, (x, -.001, .061), OWL, scale=(1.1, .95, .9), sub=3), g)
for sx in (-1, 1):
    put(ico('FaceDisc', .0085, (x + sx * .0072, -.0125, .061), FACE, scale=(1, .45, 1), sub=2), g)
    put(ico('EyeRing', .0058, (x + sx * .0072, -.0158, .0615), OWLD, scale=(1, .3, 1), sub=2), g)
    put(ico('EyeAmber', .0047, (x + sx * .0072, -.0168, .0615), AMBER, scale=(1, .3, 1), sub=2), g)
    put(ico('Pupil', .0025, (x + sx * .0072, -.0182, .0615), EYE, scale=(1, .3, 1), sub=1), g)
    put(ico('EyeGlint', .0008, (x + sx * .0062, -.019, .0628), mat('TrinketGlint', 0xFFFFFF, .2), sub=1), g)
    put(cone('EarTuft', .0045, .0006, .011, (x + sx * .012, 0, .076), OWL, verts=6, rot=(0, sx * .45, 0)), g)
    put(ico('Wing', .012, (x + sx * .0175, .002, .036), OWLD, scale=(.45, .9, 1.35), sub=2, rot=(0, -sx * .12, 0)), g)
    for k in range(3):   # the wing's carved primaries
        put(box('WingLine', (.0012, .012, .0009), (x + sx * .0228, .002, .03 + k * .006), OWL, rot=(0, -sx * .12, 0)), g)
    for k in (-1, 0, 1):   # talons on the log
        put(ico('Talon', .0022, (x + sx * .007 + k * .0028, -.012, .0175), OWLD, scale=(.8, 1.6, .7), sub=1), g)
put(cone('Beak', .0032, .0004, .007, (x, -.017, .056), mat('OwlBeak', 0x3B2A1E, .5), verts=6, rot=(math.radians(110), 0, 0)), g)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 900, 400
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    cam.data.lens = 50
    glass = [o for o in bpy.data.objects if o.name.startswith('Glass')]
    for o in glass: o.hide_render = True   # Workbench can't show it see-through: look inside
    for nm, loc, tgt in (('trinkets.png', (.12, -.62, .24), (.12, 0, .045)), ('trinket_moose.png', (-.09, -.16, .12), (0, -.01, .06)),
                         ('trinket_globe.png', (.08, -.15, .09), (.12, 0, .04)), ('trinket_owl.png', (.21, -.15, .08), (.24, 0, .045))):
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, nm); bpy.ops.render.render(write_still=True)
    for o in glass: o.hide_render = False

for rt in roots:   # each at its own origin for the game
    rt.location.x = 0
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'car_trinkets.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('TRINKETS_OK', len(roots))
