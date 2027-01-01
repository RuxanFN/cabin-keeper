"""
The keeper's arms for carrying Biscuit in the Godot 2.0 game (godot/scripts/cat.gd, `_arms_step`): keeper_arms.py's 'cradle' mittens; and for
striking a match (match_strike.gd), its 'pinch' and 'clamp'; and for firewood
(log_toss.gd), its 'log'; and its 'round' fists, one for each thickness of handle (hands.gd ROUNDS); and the open 'flat' and 'book' hands.

  blender.exe -b --factory-startup --python build_cat_arms.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/cat_arms.glb (default godot/assets/models): Item_arm_<f or m>_<pose>, a file of their own so 1.0's
items.glb stays as it is.
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
exec(compile(src.split('# ---------------------------------------------------------------- Biscuit')[0], 'build_models.py', 'exec'))
# after build_models.py's helpers, which set names of their own
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
M, roots = {}, []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
exec(compile(open(os.path.join(HERE, 'keeper_arms.py'), encoding='utf8').read(), 'keeper_arms.py', 'exec'))
make_arm('Item_arm_f_cradle', 0, True, 'cradle')
make_arm('Item_arm_m_cradle', .3, False, 'cradle')
for i, pose in enumerate(('pinch', 'clamp', 'log', 'flat', 'book')):
    make_arm('Item_arm_f_' + pose, .6 + .6 * i, True, pose); make_arm('Item_arm_m_' + pose, .9 + .6 * i, False, pose)
for i, r in enumerate(ROUNDS):
    for k, fem in (('f', True), ('m', False)): make_arm('Item_arm_%s_round%d' % (k, r), 3.6 + .6 * i + .3 * (not fem), fem, 'round%d' % r)

if PREVIEW:
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new('W'); sc.world.use_nodes = True
    sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.35, .37, .42, 1)
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (.6, .5, 0); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 60
    sc.render.resolution_x, sc.render.resolution_y = 900, 600
    for pose, x in (('cradle', 0), ('pinch', .6), ('clamp', 1.2), ('log', 1.8), ('flat', 2.4), ('book', 3.0), ('round13', 6.0)):
        for nm, loc in (('back', (.15, -.1, .6)), ('palm', (.15, -.1, -.6)), ('thumb', (-.5, .15, .12)), ('front', (.15, .6, .1)), ('whole', (.15, -.2, 1.1))):
            at = Vector((x + (.15 if nm != 'thumb' else 0), -.2 if nm == 'whole' else -.02, 0))
            cam.location = Vector(loc) + Vector((x, 0, 0)); cam.rotation_euler = (at - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PREVIEW, '%s_%s.png' % (pose, nm)); bpy.ops.render.render(write_still=True)

for r in roots: r.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for r in roots:
    r.select_set(True)
    for c in r.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'cat_arms.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_vertex_color='NAME', export_vertex_color_name='Color', export_active_vertex_color_when_no_material=False)
print('CAT_ARMS_OK')
