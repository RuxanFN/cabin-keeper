"""
Newer props for Cabin Keeper, kept in their own file so they can be added without rebuilding the bigger ones.

  blender.exe -b --factory-startup --python build_props.py -- <out_dir> [--preview <preview_dir>]

Writes props.glb (then run glb_to_json.js). Every prop is a top-level node built around its own origin in metres,
Blender Z up; glTF export turns +Z into the game's up and -Y into the game's +Z (toward the viewer).

  Prop_innsign  a signpost for the front gate: a post, an arm, and a carved INN board on chains. Children
                "LanternL" / "LanternR" mark where the game hangs its glowing lanterns.
"""
import bpy, math, os, sys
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
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def tube(name, pts, r, m, seg=8):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o

# ---- the inn sign: a squared post with a snow cap, an arm with a brace, a carved board on two chains
x = 0
sg = item('Prop_innsign', x)
POST, POSTD, BOARD, INK, IRON, SNOW = mat('SignPost', 0x6A4128, .8), mat('SignPostDark', 0x4A2E1B, .85), mat('InnBoard', 0x8A5A36, .75), mat('InnLetters', 0xF1DDAE, .6), mat('SignIron', 0x2E2A28, .45), mat('SignSnow', 0xEEF2F8, .9)
put(box('Post', (.12, .12, 2.3), (x, 0, 1.15), POST, bevel=.012), sg)
put(box('PostCap', (.16, .16, .05), (x, 0, 2.32), POSTD, bevel=.01), sg)
put(blob('PostSnow', [{'co': (x, 0, 2.38), 'r': .09, 'size': (1.1, 1.1, .45)}], SNOW, res=.012, ratio=.5), sg)
put(box('Arm', (.95, .09, .09), (x + .44, 0, 2.08), POST, bevel=.01), sg)
put(blob('ArmSnow', [{'co': (x + .2 + k * .17, 0, 2.14), 'r': .055, 'size': (1.6, 1.1, .5)} for k in range(5)], SNOW, res=.012, ratio=.5), sg)
brace = box('Brace', (.42, .07, .07), (x + .2, 0, 1.93), POSTD, rot=(0, math.radians(-36), 0), bevel=.008); put(brace, sg)   # from the post up under the arm, clear of the board
# the board: a thick plank with a carved border, raised letters on both faces
BX, BZ = x + .55, 1.62
put(box('Board', (.66, .06, .34), (BX, 0, BZ), BOARD, bevel=.02), sg)
for sy in (-1, 1):
    for (w, h, dx, dz) in ((.6, .018, 0, .14), (.6, .018, 0, -.14), (.018, .28, .3, 0), (.018, .28, -.3, 0)):
        put(box('BoardRim', (w, .012, h), (BX + dx, sy * .033, BZ + dz), POSTD), sg)
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    t.data.body = 'INN'; t.data.size = .2; t.data.extrude = .006; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    bpy.ops.object.convert(target='MESH'); t.name = 'InnText'
    t.rotation_euler = (math.pi / 2, 0, 0 if sy < 0 else math.pi); t.location = (BX, sy * .036, BZ)
    t.data.materials.clear(); t.data.materials.append(INK); select_only(t); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True); put(t, sg)
for dx in (-.24, .24):   # two short chains of links up to the arm
    for k in range(9):   # board top to the underside of the arm
        put(torus('ChainLink', .016, .004, (BX + dx, 0, BZ + .185 + k * .028), IRON, rot=(math.pi / 2 if k % 2 else 0, 0, math.pi / 2 if k % 2 else 0), seg=10, ring=4), sg)
# lantern hooks: one at the end of the arm, one on the post facing the road
for nm, at in (('LanternL', (x + .1, -.08, 1.55)), ('LanternR', (x + .88, 0, 2.02))):
    put(tube(nm + 'Hook', [(at[0], at[1] + (.06 if nm == 'LanternL' else 0), at[2] + .12), (at[0], at[1], at[2] + .12), (at[0], at[1], at[2] + .05)], .006, IRON, seg=6), sg)
    h = empty(nm, at); put(h, sg)

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        cam.location = rt.location + Vector((1.6, -2.6, 1.6)); cam.rotation_euler = (rt.location + Vector((.4, 0, 1.4)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'props.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('PROPS_OK', len(roots))
