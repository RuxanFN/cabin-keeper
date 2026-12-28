"""
The keeper's own acoustic (Christian, 2026-12-25): the one Loose Strings sells, with strings that shake.

  blender.exe -b --factory-startup --python build_guitar.py [-- --out <dir>]

Writes clay_guitar.glb (default godot/assets/models): `Item_guitar`, its foot on the origin, the neck up +Z, the strings toward -Y and the low E at -X.
  GuitarBody          the box, neck, head and pegs, one baked material
  GuitarString0..5    low E to high E, saddle to nut, with the shape key `Vib` (it bows sideways 1 cm in its middle). guitar.gd shakes it
  GuitarDot           a clay fingertip marker, its middle on the origin
  GuitarPick          the pick, its point down -Z on the origin
`--amos` writes clay_guitar_amos.glb instead: the old man in the bandstand's own (town_busker.gd), the same size in dark, worn wood.
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_front import *
import clay_music as M
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
SADDLE, NUT, YS, YN, WS, WN = .152, .86, -.0675, -.0650, .066 * .82, .054 * .78   # as clay_music.acoustic()'s neck; guitar.gd has them too

bpy.ops.wm.read_factory_settings(use_empty=True)
AMOS = '--amos' in A
def guitar(c): M.acoustic(c, *((0xB9713A, 0x5A2E1C, 0xE8D8B4, 0x3A1E16) if AMOS else ()), strings=False)
def dot(c): c.ball((0, 0, 0), (.0078, .0050, .0078), 0xE8503C, .001)
def pick(c): c.slab([(-.013, .030), (.013, .030), (.0035, .002), (-.0035, .002)], .0028, lumpy(0x2F7F80, 0x5FB8B4, .8, 160), r=.0014)
his, tris = [], []
for name, f, vox, n in (('GuitarBody', guitar, .0014, 26000), ('GuitarDot', dot, .0009, 300), ('GuitarPick', pick, .0008, 400)):
    c = Clay(name, vox, n); f(c); o = sculpt(c); his.append(o); tris.append(n); print('sculpted', name, len(o.data.polygons), flush=True)
low = {o.name: o['low'] for o in his}; los = bake(his, tris, 1024, 'Guitar')
root = bpy.data.objects.new('Item_guitar', None); bpy.context.collection.objects.link(root)
for name, o in los.items():
    for v in o.data.vertices: v.co.z += low[name]
    o.name = o.data.name = name; o.parent = root
def metal(name, h):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(h), 1); b.inputs['Roughness'].default_value = .38; b.inputs['Metallic'].default_value = .35; return m
bronze, steel = metal('StringBronze', 0xC98F4E), metal('StringSteel', 0xD9DCDD)
for i in range(6):
    t, r, n, k = i / 5 - .5, .00150 - .00016 * i, 28, 6; p, q = Vector((t * WS, YS, SADDLE)), Vector((t * WN, YN, NUT)); V, F = [], []
    for j in range(n + 1):
        m = p.lerp(q, j / n); V += [m + Vector((math.cos(a) * r, math.sin(a) * r, 0)) for a in (l * tau / k for l in range(k))]
    F = [(k * j + l, k * j + (l + 1) % k, k * j + k + (l + 1) % k, k * j + k + l) for j in range(n) for l in range(k)]
    me = bpy.data.meshes.new('GuitarString%d' % i); me.from_pydata(V, [], F); me.shade_smooth(); me.uv_layers.new(); me.materials.append(bronze if i < 4 else steel)
    o = bpy.data.objects.new(me.name, me); bpy.context.collection.objects.link(o); o.parent = root; o.shape_key_add(name='Basis'); s = o.shape_key_add(name='Vib'); s.value = 0
    for v in me.vertices: s.data[v.index].co = v.co + Vector((.010 * math.sin(math.pi * (v.index // k) / n), 0, 0))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_guitar_amos.glb' if AMOS else 'clay_guitar.glb'), export_format='GLB', use_selection=True, export_yup=True, export_morph=True, export_morph_normal=False, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('GUITAR OK')
