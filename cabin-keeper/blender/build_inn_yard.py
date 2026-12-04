"""
The yard round the mountain inn (Godot 2.0 spike): snowy ground with drifts, a plowed driveway running south from the
porch with berms and wheel tracks, a parking bay with painted lines, a mailbox and a signpost at the foot of the drive.

  blender.exe -b --factory-startup --python build_inn_yard.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/inn_yard.glb. Godot coordinates in the comments (the cabin sits at the origin facing +Z); Blender Y = -Godot Z.
  Yard_terrain  flat (y -.06) round the cabin and under the driveway, drifts rising away from it
  Yard_drive    the packed-snow driveway (x 0.25..5.75, z 2..52) with Yard_tracks (wheel tracks) and Yard_bay (bay pad + lines)
  Yard_berm     plowed snow along both sides of the drive
  Yard_mailbox, Yard_sign   post props at the foot of the drive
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
Z0, Z1 = 2.0, 52.0             # driveway Godot z range
BAY = (7.5, 10.0)              # bay centre (x, z), Godot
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

SNOW, PACK, SLUSH, LINE = mat('YardSnow', 0xE6EBF3, .95), mat('DriveSnow', 0xDCE1E8, .92), mat('DriveSlush', 0x9A9CA4, .95), mat('BayLine', 0xEFE3C8, .7)
objs = []
G = 2.0
xs = list(np.arange(-70, 70.1, G)); zs = list(np.arange(-50, 100.1, G))
objs.append(grid('Yard_terrain', xs, zs, ground_h, SNOW))
objs.append(grid('Yard_drive', [DX - DW / 2, DX + DW / 2], [Z0, Z1], lambda x, z: 0.0, PACK))
for sd in (-1, 1):
    objs.append(grid('Yard_tracks', [DX + sd * .95 - .27, DX + sd * .95 + .27], [Z0, Z1 - 2], lambda x, z: .012, SLUSH))
# bay pad with painted lines
objs.append(grid('Yard_bay', [BAY[0] - 2.0, BAY[0] + 2.0], [BAY[1] - 3.3, BAY[1] + 3.3], lambda x, z: .006, SLUSH))
def obox(v, f, c, size):
    sx, sy, sz = size; n = len(v)
    for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        v.append((c[0] + a * sx / 2, c[1] + b * sy / 2, c[2] + cc * sz / 2))
    f.extend([(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)])
def mesh_of(name, v, f, m):
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
lv, lf = [], []
for lx in (-1.8, 1.8): obox(lv, lf, B(BAY[0] + lx, BAY[1], .02), (.08, 6.2, .02))
for lz in (-3.1, 3.1): obox(lv, lf, B(BAY[0], BAY[1] + lz, .02), (3.7, .08, .02))
objs.append(mesh_of('Yard_baylines', lv, lf, LINE))
# berms: rounded plowed ridges both sides of the drive (profile across x, rising then falling back to the ground)
PROF = [(0, -.05), (.3, .22), (.8, .5), (1.3, .36), (1.8, 0.0)]
for sd in (-1, 1):
    edge = DX + sd * (DW / 2 + .15)
    px = [edge + sd * o for o, _ in PROF]; ph = dict(zip(px, [h for _, h in PROF]))
    pairs = sorted(zip(px, [h for _, h in PROF]))
    xs2 = [p for p, _ in pairs]; hs = {p: h for p, h in pairs}
    spans = [(Z0 + 2, Z1)] if sd < 0 else [(Z0 + 2, BAY[1] - 6), (BAY[1] + 10, Z1)]   # the east berm opens for the bay
    for a, b in spans:
        objs.append(grid('Yard_berm', xs2, list(np.arange(a, b + .01, 2.0)), lambda x, z, hs=hs: hs[x], SNOW))
# mailbox and a signpost at the foot of the drive
pv, pf, bv, bf = [], [], [], []
WOOD, BOARD = mat('PostWood', 0x6E5238, .8), mat('SignBoard', 0xEFE3C8, .7)
for (px_, pz, h) in ((DX + DW / 2 + 1.1, Z1 - 4, 1.1), (DX - DW / 2 - 1.3, Z1 - 4, 2.0)):
    obox(pv, pf, B(px_, pz, h / 2), (.1, .1, h))
obox(bv, bf, B(DX + DW / 2 + 1.1, Z1 - 4, 1.2), (.34, .5, .24))            # the mailbox
obox(bv, bf, B(DX - DW / 2 - 1.3, Z1 - 4, 1.7), (.9, .05, .3))             # a board saying road
objs += [mesh_of('Yard_mailpost', pv, pf, WOOD), mesh_of('Yard_mailbox', bv, bf, BOARD)]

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
