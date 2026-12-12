"""
The yard round the mountain inn (Godot 2.0): snowy ground with drifts, and outside the yard fence (z 11.2) a plowed
driveway running south from the gate with berms and wheel tracks, and a packed parking bay beside it. Inside the fence the
yard is 1.0's: no drive, no berms (the porch path and its flagstones are the game's own).

  blender.exe -b --factory-startup --python build_inn_yard.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/inn_yard.glb. Godot coordinates in the comments (the cabin sits at the origin facing +Z); Blender Y = -Godot Z.
  Yard_terrain  flat (y -.06) round the cabin and under the driveway, drifts rising away from it
  Yard_drive    the packed-snow driveway, 5.5 m wide from z 12.5 to 52, with Yard_tracks (wheel tracks) and Yard_bay (bay pad).
                Past z 20 it bends west and back (cx below; godot/scripts/driveway.gd has the same curve), so the cabin hides
                until you round the bend
  Yard_layby    a packed pull-off east of the lower lane where guests' cars park on busy nights (driveway.gd LAYBY)
  Yard_grime    grey, dirtier snow churned up along the wheel tracks (DriveGrime)
  Yard_path     the trampled footpath from the bay to the yard gate (YardPath); the game lays stepping stones on it
  Yard_berm     plowed snow along both sides of the drive: rounded, smooth-shaded, tapering in and out
  Yard_spill    chunks of plow spill thrown up on the berm tops (Snow: the props' pile look)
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
if bpy.app.background:
    bpy.ops.wm.read_factory_settings(use_empty=True)
else:   # a live Blender (MCP): keep the app and its add-ons, empty the scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for coll_ in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras):
        for d in list(coll_): coll_.remove(d)

DX, DW = 3.0, 5.5              # driveway centre x and width
Z0, Z1 = 12.5, 52.0            # driveway Godot z range: starts just past the yard fence (z 11.2)
BAY = (7.5, 17.5)              # bay centre (x, z), Godot: outside the fence, east of the drive (mountain_inn.gd BAY)
ZA, ZB, BEND = 20.0, 52.0, -6.0   # the bend: from z ZA to ZB the lane swings BEND metres west and back (driveway.gd)
LAYBY = (40.5, 50.0, 3.2)      # the guests' pull-off: z from, z to, how far past the east edge
PATH = [(6.9, 16.5), (5.0, 16.4), (3.4, 16.1), (2.6, 15.4), (2.4, 14.3), (2.4, 13.0), (2.4, 11.75)]   # bay to gate: straight out of the gate, then one turn to the bay (driveway.gd PATH)
def cx(z):
    t = min(max((z - ZA) / (ZB - ZA), 0.0), 1.0)
    return DX + BEND * math.sin(math.pi * t) ** 2
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def B(x, z, h): return (float(x), float(-z), float(h))

def rect_dist(x, z, x0, x1, z0, z1): return math.hypot(max(x0 - x, 0, x - x1), max(z0 - z, 0, z - z1))
def ground_h(x, z):
    c = cx(min(max(z, Z0), Z1))
    d = min(rect_dist(x, z, -16, 16, -14, 14), rect_dist(x - c + DX, z, DX - DW / 2 - 2.6, DX + DW / 2 + 2.6, Z0 - 3, Z1 + 20),
            rect_dist(x - c + DX, z, DX + DW / 2, DX + DW / 2 + LAYBY[2] + 2.0, LAYBY[0] - 2, LAYBY[1] + 2),
            rect_dist(x, z, BAY[0] - 3, BAY[0] + 3, BAY[1] - 4.5, BAY[1] + 4.5))
    wob = .5 * math.sin(x * .17 + z * .09) + .35 * math.sin(z * .21 - x * .13) + .25 * math.sin(x * .41 + z * .37)
    return -.06 + float(sm(0, 7, d)) * (.45 + wob * float(sm(1, 9, d))) + .05 * d

def grid(name, xs, zs, hf, m, bent=False):
    """Mesh over Godot x list and z list, heights from hf(x, z), facing up. bent: the x list is the lane's own (x at DX),
    each row shifted onto the bend (hf still gets the unshifted x, so lane-relative profiles stay simple)."""
    verts = [B(x + (cx(z) - DX if bent else 0), z, hf(x, z)) for z in zs for x in xs]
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
ZS = list(np.arange(Z0, Z1 + .01, .5))
objs.append(grid('Yard_drive', [DX - DW / 2, DX + DW / 2], ZS, lambda x, z: 0.0, PACK, True))
for sd in (-1, 1):
    objs.append(grid('Yard_tracks', [DX + sd * .95 - .27, DX + sd * .95 + .27], ZS[:-4], lambda x, z: .012, SLUSH, True))
# grime: grey churned snow either side of each track, its width wandering, in short broken patches
GRIME = mat('DriveGrime', 0xB9C1CC, .95)
grng = np.random.default_rng(31)
for sd in (-1, 1):
    for side in (-1, 1):
        z = Z0 + 1.0
        while z < Z1 - 3:
            ln = float(grng.uniform(1.5, 4.5)); w = float(grng.uniform(.12, .3))
            x0 = DX + sd * .95 + side * .27
            xs_ = sorted([x0, x0 + side * w])
            zz = list(np.arange(z, min(z + ln, Z1 - 2.5) + .01, .5))
            if len(zz) > 1:
                objs.append(grid('Yard_grime', xs_, zz, lambda x, z, a=z, b=zz[-1]: .013 * float(sm(a, a + .6, z) * sm(b, b - .6, z)) + .001, GRIME, True))
            z += ln + float(grng.uniform(.5, 3.0))
# the lay-by: a packed pad off the east edge of the lower lane
objs.append(grid('Yard_layby', [DX + DW / 2 - .05, DX + DW / 2 + LAYBY[2]], list(np.arange(LAYBY[0], LAYBY[1] + .01, .5)), lambda x, z: .004, PACK, True))
# the footpath from the bay to the gate: a trampled ribbon along PATH
def ribbon(name, pts, w, h, m):
    vs, fs = [], []
    for i, (x, z) in enumerate(pts):
        a = pts[max(i - 1, 0)]; b = pts[min(i + 1, len(pts) - 1)]
        tx, tz = b[0] - a[0], b[1] - a[1]; ln = math.hypot(tx, tz); nx, nz = -tz / ln, tx / ln
        for sd in (-1, 1): vs.append(B(x + nx * sd * w / 2, z + nz * sd * w / 2, h))
    for i in range(len(pts) - 1):
        a, b, c, d = 2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2
        fs.append((a, b, c, d))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    for p in me.polygons:   # face up whichever way the path runs
        if p.normal.z < 0: p.flip()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(m)
    return o
objs.append(ribbon('Yard_path', PATH, .85, .016, mat('YardPath', 0xD3D9E2, .95)))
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
    spans = [(Z0 + 1.5, Z1)] if sd < 0 else [(BAY[1] + 8.5, LAYBY[0] - .5)]   # (room to swing out of the bay onto the bend)   # the east bank opens for the bay and the lay-by
    for a, b in spans:
        xs2 = sorted(edge + sd * o for o in OFFS)
        zs2 = list(np.arange(a, b + .01, .5))
        o = grid('Yard_berm', xs2, zs2, lambda x, z, a=a, b=b, sd=sd, edge=edge: berm_h(abs(x - edge), z, a, b, sd * 1.7), SNOW, True)
        for p in o.data.polygons: p.use_smooth = True
        objs.append(o)
        # plow spill: soft lumps the blade threw up, resting on the crest (tops of the berm), a few tumbled down the face
        crng = np.random.default_rng(57 + sd)
        z = a + 2.5
        chunks = []
        while z < b - 2.5:
            o_ = float(crng.uniform(.45, 1.1)); hh = berm_h(o_, z, a, b, sd * 1.7)
            r_ = float(crng.uniform(.09, .2))
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r_, location=B(edge + sd * o_ + cx(z) - DX, z, hh - r_ * .1),
                                                  rotation=tuple(float(v) for v in crng.uniform(0, 6.28, 3)))
            c_ = bpy.context.active_object; c_.scale = tuple(float(v) for v in crng.uniform(.7, 1.4, 3)) ; c_.scale[2] *= .55   # half sunk in the crest, flattened: lumps, not blocks
            chunks.append(c_)
            z += float(crng.uniform(.6, 2.2))
        if chunks:
            bpy.ops.object.select_all(action='DESELECT')
            for c_ in chunks: c_.select_set(True)
            bpy.context.view_layer.objects.active = chunks[0]; bpy.ops.object.join()
            j = bpy.context.active_object; j.name = 'Yard_spill'
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            j.data.materials.clear(); j.data.materials.append(mat('Snow', 0xEEF2F8, .9))
            for p in j.data.polygons: p.use_smooth = True
            objs.append(j)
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
