"""
The yard round the mountain inn (Godot 2.0): snowy ground with drifts, and outside the yard fence (z 11.2) a plowed
driveway running south from the gate with berms and wheel tracks, and a packed parking bay beside it. Inside the fence the
yard is 1.0's: no drive, no berms (the porch path and its flagstones are the game's own).

  blender.exe -b --factory-startup --python build_inn_yard.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/inn_yard.glb. Godot coordinates in the comments (the cabin sits at the origin facing +Z); Blender Y = -Godot Z.
  Yard_terrain  flat (y -.06) round the cabin and under the driveway, drifts rising away from it
  Yard_drive    the packed-snow driveway (x 0.25..5.75, z 12.5..52) with Yard_tracks (wheel tracks) and Yard_bay (bay pad)
  Yard_berm     plowed snow along both sides of the drive: rounded, smooth-shaded, tapering in and out
"""
import bpy, math, os, sys
import numpy as np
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

DX, DW = 3.0, 5.5              # driveway centre x and width
Z0, Z1 = 12.5, 52.0            # driveway Godot z range: starts just past the yard fence (z 11.2)
BAY = (7.5, 17.5)              # bay centre (x, z), Godot: outside the fence, east of the drive (mountain_inn.gd BAY)
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def B(x, z, h): return (float(x), float(-z), float(h))

def rect_dist(x, z, x0, x1, z0, z1): return math.hypot(max(x0 - x, 0, x - x1), max(z0 - z, 0, z - z1))
def ground_h(x, z):
    d = min(rect_dist(x, z, -16, 16, -14, 14), rect_dist(x, z, DX - DW / 2 - 2.6, DX + DW / 2 + 2.6, Z0 - 3, Z1 + 20),
            rect_dist(x, z, BAY[0] - 3, BAY[0] + 3, BAY[1] - 4.5, BAY[1] + 4.5))
    wob = .5 * math.sin(x * .17 + z * .09) + .35 * math.sin(z * .21 - x * .13) + .25 * math.sin(x * .41 + z * .37)
    return -.06 + float(sm(0, 7, d)) * (.45 + wob * float(sm(1, 9, d))) + .05 * d

def grid(name, xs, zs, hf, m):
    """Mesh over Godot x list and z list, heights from hf(x, z), facing up."""
    verts = [B(x, z, hf(x, z)) for z in zs for x in xs]
    n = len(xs); faces = []
    # z increases -> Blender y decreases, so wind the quad the other way round
    for j in range(len(zs) - 1):
        for i in range(n - 1):
            a, b, c, d = j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i
            faces.append((a, d, c, b))
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o

SNOW, PACK, SLUSH = mat('YardSnow', 0xE6EBF3, .95), mat('DriveSnow', 0xDCE1E8, .92), mat('DriveSlush', 0xC4CDDD, .95)
objs = []
G = 2.0
xs = list(np.arange(-70, 70.1, G)); zs = list(np.arange(-50, 56.1, G))   # past z 56 the road's terrain carries on (build_road.py SEAM)
objs.append(grid('Yard_terrain', xs, zs, ground_h, SNOW))
objs.append(grid('Yard_drive', [DX - DW / 2, DX + DW / 2], [Z0, Z1], lambda x, z: 0.0, PACK))
for sd in (-1, 1):
    objs.append(grid('Yard_tracks', [DX + sd * .95 - .27, DX + sd * .95 + .27], [Z0, Z1 - 2], lambda x, z: .012, SLUSH))
# the bay: a packed pad beside the drive
objs.append(grid('Yard_bay', [BAY[0] - 2.0, BAY[0] + 2.0], [BAY[1] - 3.3, BAY[1] + 3.3], lambda x, z: .006, SLUSH))
# berms: rounded plowed banks both sides of the drive, a smooth cross-section (rising steeply from the drive's edge,
# falling gently back to the ground), sampled finely and smooth-shaded, swelling and settling along their length and
# tapering in at each end so they never stop in a cliff
def berm_h(o, z, a, b, seed):
    t = o / 1.9
    prof = math.sin(math.pi * min(max(t, 0.0), 1.0) ** 0.75) ** 1.4
    swell = 1.0 + .18 * math.sin(z * .37 + seed) + .1 * math.sin(z * .91 + seed * 2.3)
    taper = float(sm(a, a + 3.0, z) * sm(b, b - 3.0, z))
    return -.06 * min(max(t, 0.0), 1.0) + .55 * prof * swell * taper   # level with the drive inside, with the yard (-.06) outside
OFFS = [i * 1.9 / 11 for i in range(12)]
for sd in (-1, 1):
    edge = DX + sd * (DW / 2 + .1)
    spans = [(Z0 + 1.5, Z1)] if sd < 0 else [(BAY[1] + 5.0, Z1)]   # the east bank opens for the bay
    for a, b in spans:
        xs2 = sorted(edge + sd * o for o in OFFS)
        zs2 = list(np.arange(a, b + .01, .5))
        o = grid('Yard_berm', xs2, zs2, lambda x, z, a=a, b=b, sd=sd, edge=edge: berm_h(abs(x - edge), z, a, b, sd * 1.7), SNOW)
        for p in o.data.polygons: p.use_smooth = True
        objs.append(o)
if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'
    sc.render.resolution_x, sc.render.resolution_y = 900, 600
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.3, 0.35, 0.45)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
    cam.location = Vector(B(40, 60, 45)); cam.rotation_euler = (Vector(B(0, 15, 0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'yard.png'); bpy.ops.render.render(write_still=True)

bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'inn_yard.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('YARD_OK')
