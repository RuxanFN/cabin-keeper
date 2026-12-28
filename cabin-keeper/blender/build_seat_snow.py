"""
The night's snow on the bonfire's log seats (godot/scripts/bonfire.gd).

  blender.exe -b --factory-startup --python build_seat_snow.py -- <out_dir>

Writes <out_dir>/seat_snow.glb: Seat_cap, a soft pillow of snow on a sawn log round (radius 0.205 m, build_props.py
seat_round), 7 cm deep at its fullest, a little off centre, its lip sagging over the bark here and there. Origin: the
middle of the seat's top; the game flattens it to a dusting and lets it grow. Material OutSnow (SnowLook.PROP_SNOW gives
it the shared snow look).
"""
import bpy, bmesh, math, os, sys

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)

SNOW = bpy.data.materials.new('OutSnow')
SNOW.use_nodes = True
b = next(n for n in SNOW.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
b.inputs['Base Color'].default_value = (.855, .887, .939, 1)
b.inputs['Roughness'].default_value = .9

SEG, DEEP = 36, .07
# (share of the radius, share of the depth) from the crown out, round the lip and back in under it
PROF = [(.16, 1.0), (.34, .985), (.52, .94), (.68, .85), (.81, .71), (.91, .53), (.975, .33), (1.0, .14), (.985, -.05), (.93, -.17)]


def rim(a):   # the outline: never a circle, sagging out over the bark on two sides
    return .203 + .007 * math.sin(2 * a + .6) + .005 * math.sin(3 * a + 2.1) + .003 * math.sin(7 * a)


def lump(a, r):
    return 1 + r * (.09 * math.sin(a + .9) + .05 * math.sin(3 * a + 4.0) + .025 * math.sin(6 * a + r * 5))


bm = bmesh.new()
top = bm.verts.new((.012, -.008, DEEP))
rings = []
for r, h in PROF:
    ring = []
    for i in range(SEG):
        a = i / SEG * 2 * math.pi
        R = rim(a) * r
        z = h * DEEP * (lump(a, r) if h > 0 else 1 + .5 * math.sin(2 * a + .6))
        ring.append(bm.verts.new((math.cos(a) * R + .012 * (1 - r), math.sin(a) * R - .008 * (1 - r), z)))
    rings.append(ring)
low = bm.verts.new((0, 0, PROF[-1][1] * DEEP))
for i in range(SEG):
    j = (i + 1) % SEG
    bm.faces.new((top, rings[0][i], rings[0][j]))
    for p, q in zip(rings, rings[1:]):
        bm.faces.new((p[i], q[i], q[j], p[j]))
    bm.faces.new((low, rings[-1][j], rings[-1][i]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
me = bpy.data.meshes.new('Seat_cap')
bm.to_mesh(me); bm.free()
ob = bpy.data.objects.new('Seat_cap', me)
bpy.context.collection.objects.link(ob)
me.materials.append(SNOW)
for p in me.polygons:
    p.use_smooth = True
ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'seat_snow.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('SEAT_SNOW_OK')
