"""
The keeper's snowball and what is left where one lands, for the Godot 2.0 game (godot/scripts/snowballs.gd), life size.

  blender.exe -b --factory-startup --python build_snowball.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/snowball.glb (default godot/assets/models):
  Snowball      packed by two mittens: round, a few flat pats, a crumbly skin. Its middle at the origin, radius .05
  Splat0..1     stuck to a wall: a thick lumpy middle with broken lobes and loose crumbs round it. Flat side at z = 0, facing up
"""
import bpy, math, os, random, sys
from mathutils import Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
M = bpy.data.materials.new('Snowball'); M.use_nodes = True
bs = next(n for n in M.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
bs.inputs['Base Color'].default_value = (.80, .85, .94, 1); bs.inputs['Roughness'].default_value = .95


def ico(sub, r):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r)
    return bpy.context.object


def finish(o, name):
    o.name = name; o.data.name = name; o.data.materials.clear(); o.data.materials.append(M)
    for p in o.data.polygons: p.use_smooth = True
    return o


def ball():
    o = ico(4, 1.0); r = random.Random(3)
    pats = [Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))).normalized() for _ in range(9)]
    for v in o.data.vertices:
        d = v.co.normalized(); k = 1.0
        for p in pats: k = min(k, .93 / max(.01, d.dot(p)))   # pressed flat by a palm
        k += .05 * noise.noise(d * 2.2) + .028 * noise.noise(d * 7) + .016 * noise.noise(d * 17)
        v.co = d * k * .05
    return finish(o, 'Snowball')


def splat(name, seed):
    r = random.Random(seed); parts = []

    def lump(x, y, s, flat, z=0.0):
        c = ico(3, 1.0)
        for v in c.data.vertices:
            q = v.co.normalized(); w = q * s * (1 + .30 * noise.noise(q * 1.7 + Vector((x * 90, y * 90, seed))) + .12 * noise.noise(q * 5 + Vector((seed, x * 50, 0))))
            v.co = Vector((w.x + x, w.y + y, w.z * flat + z))
        parts.append(c)
    lump(0, 0, .052, .55, .004)
    for k in range(5): a = math.tau * k / 5 + r.uniform(-.4, .4); lump(math.cos(a) * .034, math.sin(a) * .034, r.uniform(.024, .034), .6)
    for k in range(8):   # clods thrown out round it, thinner the further they went
        a = math.tau * k / 8 + r.uniform(-.35, .35); d = r.uniform(.055, .085); lump(math.cos(a) * d, math.sin(a) * d, r.uniform(.013, .024), .5)
    for k in range(12):   # and crumbs that stuck on their own
        a = r.uniform(0, math.tau); lump(math.cos(a) * (d := r.uniform(.09, .15)), math.sin(a) * d, r.uniform(.005, .010), .6)
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    o = parts[0]; bpy.context.view_layer.objects.active = o; bpy.ops.object.join()
    m = o.modifiers.new('one', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = .0036   # one skin over all of them
    m = o.modifiers.new('soft', 'SMOOTH'); m.factor = .5; m.iterations = 3
    m = o.modifiers.new('less', 'DECIMATE'); m.ratio = .30
    bpy.ops.object.convert(target='MESH'); o = bpy.context.object
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.bisect(plane_co=(0, 0, -.002), plane_no=(0, 0, 1), clear_inner=True); bpy.ops.object.mode_set(mode='OBJECT')   # nothing behind the wall
    return finish(o, name)


made = [ball(), splat('Splat0', 1), splat('Splat1', 6)]
assert .09 < max(made[0].dimensions) < .11, tuple(made[0].dimensions)
for o in made[1:]: assert .15 < max(o.dimensions) < .36 and o.dimensions.z < .06, (o.name, tuple(o.dimensions))
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 1000, 420
    for k, o in enumerate(made): o.location = (k * .3, 0, 0)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01
    mid = Vector((.3, 0, 0)); cam.location = mid + Vector((0, -.6, .8)); cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'snowball.png'); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for o in made: o.location = (0, 0, 0)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'snowball.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('SNOWBALL_OK', [(o.name, len(o.data.polygons)) for o in made])
