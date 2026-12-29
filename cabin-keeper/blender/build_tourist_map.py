"""
The keeper's fold-out tourist map (M): one rolled sheet of clay in ten panels, and the red-headed pin that says where you are.

  blender.exe -b --factory-startup --python build_tourist_map.py -- <out_dir>      (<out_dir>: godot/assets/models)

Writes tourist_map.glb. Blender Z up; glTF turns +Z into the game's up and -Y into its +Z (toward the viewer).

  Map_sheet   0.40 x 0.25 m, lying flat and facing -Y, origin in the middle. Each panel (five across, two down) has its own
              vertices, so the creases stay sharp. UVMap runs over the whole sheet; UVPanel holds the panel's column and row,
              which shaders/tourist_map.gdshader folds it by.
  Map_pin     origin at the needle's point, standing along -Y out of the paper.
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index('--') + 1]
helpers = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read().split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns); mat = ns['mat']
bpy.ops.wm.read_factory_settings(use_empty=True)

COLS, ROWS, PW, PH, N = 5, 2, .08, .125, 6

T = .0018   # rolled out like clay, not cut from paper; the shader lays each side off the fold by its own half of it

vs, ns, fs, uv, panel, side = [], [], [], [], [], {}
for front in (True, False):
    for c in range(COLS):
        for r in range(ROWS):
            base = len(vs)
            for j in range(N + 1):
                for i in range(N + 1):
                    u, v = (c + i / N) / COLS, (r + j / N) / ROWS   # v down the sheet
                    ex, ez = (u == 1) - (u == 0), (v == 0) - (v == 1)   # the rim: its normals lean out, so it looks rounded
                    vs.append(((u - .5) * COLS * PW + ex * -.0004, -T / 2 if front else T / 2, (.5 - v) * ROWS * PH - ez * .0004)); uv.append((u, 1 - v)); panel.append((c, 1 - r))
                    ns.append(Vector((ex, (-1 if front else 1) * (.8 if ex or ez else 1), ez)).normalized()); side[(front, c, r, i, j)] = base + j * (N + 1) + i
            for j in range(N):
                for i in range(N):
                    a = base + j * (N + 1) + i; q = (a, a + N + 1, a + N + 2, a + 1); fs.append(q if front else q[::-1])
def rim(cells):   # from one side's edge round to the other's
    for (c, r, i, j), (i2, j2) in cells: fs.append((side[(True, c, r, i, j)], side[(True, c, r, i2, j2)], side[(False, c, r, i2, j2)], side[(False, c, r, i, j)])[::-1])
for c in range(COLS): rim([((c, 0, i + 1, 0), (i, 0)) for i in range(N)]); rim([((c, ROWS - 1, i, N), (i + 1, N)) for i in range(N)])
for r in range(ROWS): rim([((0, r, 0, j), (0, j + 1)) for j in range(N)]); rim([((COLS - 1, r, N, j + 1), (N, j)) for j in range(N)])
me = bpy.data.meshes.new('Map_sheet'); me.from_pydata(vs, [], fs); me.update()
for p in me.polygons: p.use_smooth = True
me.normals_split_custom_set_from_vertices(ns)
sheet = bpy.data.objects.new('Map_sheet', me); bpy.context.scene.collection.objects.link(sheet)
me.materials.append(mat('MapPaper', 0xFAECD0, .95))
for name, src in (('UVMap', uv), ('UVPanel', panel)):
    layer = me.uv_layers.new(name=name)
    for l in me.loops: layer.data[l.index].uv = src[l.vertex_index]
assert me.polygons[0].normal.y < -.99, 'the printed side must face -Y'
top = me.polygons[2 * COLS * ROWS * N * N]; assert top.normal.z > .9, 'the rim must face out'

# the pin: a needle, a little collar and a round glossy head, turned on a lathe
def turned(name, prof, m, seg=20):
    vs, fs = [], []
    for y, r in prof:
        vs += [(r * math.cos(k * math.tau / seg), -y, r * math.sin(k * math.tau / seg)) for k in range(seg)]
    for i in range(len(prof) - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            fs.append((a, b, b + seg, a + seg))
    fs += [tuple(reversed(range(seg))), tuple(range(len(vs) - seg, len(vs)))]
    m_ = bpy.data.meshes.new(name); m_.from_pydata(vs, [], fs); m_.update(); m_.materials.append(m)
    for p in m_.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, m_); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    o.select_set(False)
    return o

R, L = .0074, .0150   # a fat bead of clay
head = [(L + R - R * math.cos(a), max(R * math.sin(a), .0008)) for a in (math.pi * i / 12 for i in range(1, 13))]
pin = bpy.data.objects.new('Map_pin', None); bpy.context.scene.collection.objects.link(pin)
for o in (turned('Map_needle', [(0, .00012), (.003, .0006), (L + .001, .0006)], mat('PinSteel', 0xC9CED6, .3)),
          turned('Map_collar', [(L - .0016, .0009), (L - .0013, .0023), (L - .0004, .0026), (L + .0016, .0030)], mat('PinHeadDark', 0x8E2C2A, .4)),
          turned('Map_head', head, mat('PinHead', 0xC8423A, .6))):
    o.parent = pin

bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'tourist_map.glb'), export_format='GLB', export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('TOURIST_MAP_OK')
