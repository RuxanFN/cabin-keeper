# Tripo GLB export -> one joined, welded hi-poly mesh (decimated to `faces`: 1M keeps all the detail the bake in stage2 needs), saved as a .blend
import bpy, sys, time
a = sys.argv[sys.argv.index('--')+1:]
src, out, faces = a[0], a[1], int(a[2]) if len(a) > 2 else 14000
bpy.ops.wm.read_factory_settings(use_empty=True)
t = time.time()
bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True)
ms = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in ms: o.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
if len(ms) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for x in list(bpy.data.objects):
    if x != o: bpy.data.objects.remove(x)
# Tripo's download keeps a separate vertex per triangle corner wherever its UVs split (half the edges are open): weld them
# (UVs live per corner, so seams keep their texture) or decimation shreds the surface into loose triangles
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=o.dimensions.z * 1e-5); bpy.ops.object.mode_set(mode='OBJECT')
n = len(o.data.polygons)
m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1.0, faces / n); m.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier='d')
print('faces', n, '->', len(o.data.polygons), 'in', round(time.time() - t), 's')
o.name = 'Body'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
