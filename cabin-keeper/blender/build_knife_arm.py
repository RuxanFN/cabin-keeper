"""
The keeper's hand on the kitchen knife (godot/scripts/cut_board.gd): keeper_arms.py's own fist for a handle that thick, closed round it, with
the wrist turned toward the little finger as anyone's is over a cutting board. So the knife points away from you while your arm comes in from the side.

  blender.exe -b --factory-startup --python build_knife_arm.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/clay_knifehand.glb (default godot/assets/models): Item_arm_f_knife and Item_arm_m_knife. Build it again when keeper_arms.py changes.
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
exec(compile(src.split('# ---------------------------------------------------------------- Biscuit')[0], 'build_models.py', 'exec'))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
M, roots = {}, []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
exec(compile(open(os.path.join(HERE, 'keeper_arms.py'), encoding='utf8').read(), 'keeper_arms.py', 'exec'))

R = 9                                     # mm: the fist (ROUNDS)
TURN, AT, Y0, Y1 = 0.42, -.040, -.068, -.014   # CutBoard.TURN: the wrist's turn in rad, about y = AT, shared out from Y0 to Y1

ASLANT = .60                              # the handle runs aslant through the palm, as in anyone's: the knuckles slope back toward the little finger by this much
SLANT = ASLANT + .08                      # CutBoard.SLANT

def turn_wrist(o, x):
    for v in o.data.vertices:
        cy = round_cup(R / 1000)[0]; k = max(0, min(1, (v.co.y + .050) / .038)); k *= k * (3 - 2 * k)
        v.co.y += k * ((v.co.y - cy) * (1 / math.cos(ASLANT) - 1) - (v.co.x - x) * math.tan(ASLANT))
        t = max(0, min(1, (v.co.y - Y0) / (Y1 - Y0))); a = -TURN * (.8 * t + .2 * t * t * (3 - 2 * t))
        px, py = v.co.x - x, v.co.y - AT
        v.co.x = x + px * math.cos(a) - py * math.sin(a); v.co.y = AT + px * math.sin(a) + py * math.cos(a)
    o.data.update()

for i, (k, fem) in enumerate((('f', True), ('m', False))):
    root = make_arm('Item_arm_%s_knife' % k, .6 * i, fem, 'round%d' % R)
    for o in root.children_recursive:
        if o.name.endswith('Mitt'):
            bpy.context.view_layer.update(); assert o.matrix_world.to_scale().length > 1.7
            turn_wrist(o, .6 * i - o.matrix_world.translation.x)

if PREVIEW:
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new('W'); sc.world.use_nodes = True
    sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.35, .37, .42, 1)
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (.6, .5, 0); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 60
    sc.render.resolution_x, sc.render.resolution_y = 700, 500
    cy, cz = round_cup(R / 1000)
    c = Vector(((cy - AT) * math.sin(TURN), AT + (cy - AT) * math.cos(TURN), cz))
    haft = mat('Haft', 0x8A5A34, .6); iron = mat('Iron', 0xB8BCC4, .4)
    for lo, hi, half, m in ((-.055, .055, (.0063, .0135), haft), (-.24, -.055, (.0015, .020), iron)):   # a stand-in for the knife: seen here only
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.scale = (hi - lo, half[0] * 2, half[1] * 2)
        o.rotation_euler.z = -TURN - SLANT; o.location = c + Vector((math.cos(TURN + SLANT), -math.sin(TURN + SLANT), 0)) * (lo + hi) / 2; o.data.materials.append(m)
    for nm, loc in (('back', (0, -.05, .5)), ('palm', (0, -.05, -.5)), ('thumb', (-.45, .1, .05)), ('little', (.4, -.3, .05)), ('front', (.1, .5, .1)), ('wrist', (-.1, -.25, .45))):
        cam.location = Vector(loc); cam.rotation_euler = (Vector((0, -.02, -.01)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, 'knife_%s.png' % nm); bpy.ops.render.render(write_still=True)

for r in roots: r.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for r in roots:
    r.select_set(True)
    for c in r.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_knifehand.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_vertex_color='NAME', export_vertex_color_name='Color', export_active_vertex_color_when_no_material=False)
print('KNIFE_ARM_OK')
