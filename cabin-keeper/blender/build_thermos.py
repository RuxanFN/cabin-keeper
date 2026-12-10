"""
The keeper's thermos for the lookout bench on the mountain road (godot/scripts/lookout_bench.gd).

  blender.exe -b --factory-startup --python build_thermos.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/thermos.glb with two top-level nodes, each standing on z 0 at its own origin (glTF Y up):
  Item_thermos     an old green hammertone vacuum flask, cup off: steel shoulder and neck, the black stopper in, a wire
                   bail on the side. It stands on the bench beside the keeper.
  Item_thermoscup  its screw-on cup, in the keeper's mittens: green outside, steel lip, a fold-out handle on +X (in the
                   XZ plane, like Item_mug's, so the game's mug hold finds it). Parts: CupBody, CupHandle, CupTea (the
                   coffee's surface, which the steam rises from).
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

GREEN = mat('ThermosGreen', 0x3F6A4C, .5)
STEEL = mat('ThermosSteel', 0xA7ADB2, .3)
DARK = mat('ThermosStopper', 0x2A2623, .7)
TEA = mat('ThermosCoffee', 0x5A3018, .12)


def lathe(name, prof, mats, mat_of=lambda i: 0, seg=32, bottom=None, top=None):
    """Revolve a (r, z) profile round Z; bottom/top close the first/last ring with a centre vertex at that z."""
    vs, fs, fm = [], [], []
    n = len(prof)
    for r, z in prof:
        for k in range(seg):
            a = k / seg * 2 * math.pi
            vs.append((math.cos(a) * r, math.sin(a) * r, z))
    for i in range(n - 1):
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k)); fm.append(mat_of(i))
    if bottom is not None:
        vs.append((0, 0, bottom)); c = len(vs) - 1
        for k in range(seg): fs.append((c, (k + 1) % seg, k)); fm.append(mat_of(0))
    if top is not None:
        vs.append((0, 0, top)); c = len(vs) - 1; base = (n - 1) * seg
        for k in range(seg): fs.append((c, base + k, base + (k + 1) % seg)); fm.append(mat_of(n - 2))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in mats: o.data.materials.append(m)
    for i, p in enumerate(me.polygons): p.material_index = fm[i]; p.use_smooth = True
    return o


def tube(name, pts, r, m, seg=10):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 1, 0))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth = True
    return o


roots = []
def item(name):
    r = empty(name, (0, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o

# ---- the flask: a steel foot ring, the green body with two raised bands, steel shoulder and neck, the stopper
th = item('Item_thermos')
BODY = [(.040, .0), (.046, .004), (.047, .014),                     # steel foot
        (.046, .016), (.046, .030), (.0475, .032), (.0475, .040), (.046, .042),   # a raised band low on the body
        (.046, .200), (.0475, .202), (.0475, .210), (.046, .212),   # and one high
        (.046, .232),                                               # top of the green
        (.0465, .234), (.044, .246), (.036, .256), (.030, .262),    # steel shoulder
        (.029, .284), (.031, .286), (.031, .290), (.029, .292)]     # threaded neck the cup screws onto
put(lathe('ThermosBody', BODY, [GREEN, STEEL], mat_of=lambda i: 1 if i < 2 or i >= 12 else 0, bottom=.0, top=None), th)
STOP = [(.026, .286), (.027, .292), (.025, .300), (.022, .308), (.014, .312)]
put(lathe('ThermosStopper', STOP, [DARK], top=.313), th)
# the wire bail: two lugs on the band at +-Y... on the -X side, a loop between them standing a little off the body
for z in (.036, .206):
    put(ico('BailLug', .006, (-.048, 0, z), STEEL, scale=(1, 1.4, 1.2), sub=1), th)
bail = [(-.049, 0, .036), (-.058, 0, .05), (-.062, 0, .12), (-.058, 0, .19), (-.049, 0, .206)]
put(tube('ThermosBail', bail, .0028, STEEL, seg=8), th)

# ---- the cup: a little flared beaker, green outside, a steel lip and inside, a fold-out handle on +X
cup = item('Item_thermoscup')
CUP = [(.034, .0), (.037, .002), (.038, .006),             # foot
       (.040, .010), (.0435, .062), (.0445, .066),          # green flared wall
       (.0455, .068), (.0455, .074), (.0435, .0755),        # steel lip
       (.0415, .072), (.039, .030), (.036, .010), (.030, .007), (.01, .007)]   # inside, down to the floor
put(lathe('CupBody', CUP, [GREEN, STEEL], mat_of=lambda i: 0 if 2 <= i < 5 else 1, bottom=.0, top=.007), cup)
hp = []
for i in range(17):   # a D-shaped handle, out on +X, in the XZ plane like the mug's
    t = i / 16; a = math.pi / 2 - t * math.pi
    hp.append((.043 + math.cos(a) * .022, 0, .038 + math.sin(a) * .022))
put(tube('CupHandle', hp, .0045, STEEL, seg=10), cup)
put(lathe('CupTea', [(.0395, .058), (.0, .058)], [TEA], seg=32), cup)   # coffee, a little under the lip

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 512
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    cup.location = (.16, 0, 0)
    cam.location = (.55, -.6, .42); tgt = Vector((.08, 0, .14))
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'thermos.png'); bpy.ops.render.render(write_still=True)
    cam.location = (.16 + .12, -.16, .2); tgt = Vector((.17, 0, .05))
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'thermos_cup.png'); bpy.ops.render.render(write_still=True)
    cup.location = (0, 0, 0)

bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'thermos.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('THERMOS_OK', len(roots))
