"""
Kitchen pieces for the Godot 2.0 port (godot/), port PR 7 (cooking). 1.0 drew these with three.js shapes in code.

  blender.exe -b --factory-startup --python build_kitchen.py -- <out_dir>

<out_dir> is normally godot/assets/models. Writes kitchen.glb. Metres, Blender Z up (Godot +Y after export).

  Kitchen_ladle  the wooden ladle that rests in the hearth cauldron and goes round when you stir. Origin at the middle of
                 the cup's rim, the handle rising along +Z (1.0: cup r .032, handle .36 from .007 to .009 thick, a knob
                 on the end). The cup is an open bowl with a real wall, so soup shows inside it.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)

wood = mat('Wood', 0xB0834F, .85)
wood_end = mat('WoodEnd', 0xD9AD74, .8)   # the lighter end grain on the knob


def cup(name, r, wall, m, seg=12, rings=4):
    """An open hemispherical bowl, rim at z 0, with an outer and an inner skin joined at the rim."""
    bm = bmesh.new()
    def shell(rad, flip):
        rows = []
        for i in range(rings + 1):
            a = i / rings * math.pi / 2                    # 0 at the rim, pi/2 at the bottom
            rows.append([bm.verts.new((math.cos(k / seg * 2 * math.pi) * rad * math.cos(a), math.sin(k / seg * 2 * math.pi) * rad * math.cos(a), -rad * math.sin(a))) for k in range(seg)])
        for i in range(rings):
            for k in range(seg):
                q = [rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]]
                bm.faces.new(q if flip else q[::-1])
        return rows
    out = shell(r, False)
    inn = shell(r - wall, True)
    for k in range(seg):                                   # the rim: outer edge to inner edge
        bm.faces.new([out[0][k], out[0][(k + 1) % seg], inn[0][(k + 1) % seg], inn[0][k]][::-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    return o


root = empty('Kitchen_ladle', (0, 0, 0))
c = cup('LadleCup', .032, .004, wood)
parent_keep(c, root)
# the handle leaves the cup's rim on the far side and runs up; a little collar where it meets the rim
h = turned('LadleHandle', (-.029, 0, -.004), (-.029, 0, .36), [(0, .0095), (.04, .0085), (.5, .008), (.97, .0072), (1, .0062)], wood, seg=7)
parent_keep(h, root)
k = turned('LadleKnob', (-.029, 0, .352), (-.029, 0, .378), [(0, .006), (.35, .012), (.75, .011), (1, .004)], wood_end, seg=8)
parent_keep(k, root)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for ch in root.children_recursive: ch.select_set(True)
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'kitchen.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('KITCHEN_OK')
