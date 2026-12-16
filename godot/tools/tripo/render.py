# render a .blend's meshes from 4 sides into one strip (eevee), optional joint markers from a json
import bpy, sys, math, json, os
from mathutils import Vector
a = sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.open_mainfile(filepath=a[0]); out = a[1]
sc = bpy.context.scene; sc.render.engine = 'BLENDER_EEVEE'; sc.render.resolution_x = 400; sc.render.resolution_y = 500
sc.render.film_transparent = False
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.35, .35, .38, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 1.5
ms = [o for o in sc.objects if o.type == 'MESH']
lo = Vector((min(min((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in ms), min(min((o.matrix_world @ Vector(c)).y for c in o.bound_box) for o in ms), min(min((o.matrix_world @ Vector(c)).z for c in o.bound_box) for o in ms)))
hi = Vector((max(max((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in ms), max(max((o.matrix_world @ Vector(c)).y for c in o.bound_box) for o in ms), max(max((o.matrix_world @ Vector(c)).z for c in o.bound_box) for o in ms)))
ctr = (lo + hi) / 2; R = max(hi - lo) * 1.0
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = R * 1.15
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sc.collection.objects.link(sun); sun.data.energy = 3; sun.rotation_euler = (.6, .3, .5)
files = []
for i, (dx, dy) in enumerate([(0, -1), (1, 0), (0, 1), (-1, 0)]):
    cam.location = ctr + Vector((dx, dy, 0)) * R * 3
    cam.rotation_euler = (Vector((0, 0, 0)) - Vector((dx, dy, 0))).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = out + '_%d.png' % i; bpy.ops.render.render(write_still=True); files.append(sc.render.filepath)
print('RENDERED', files)
