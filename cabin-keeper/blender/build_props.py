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

# ---- the mailbox by the road: a rural box with a rounded lid on a post, a red flag on a pivot ("Flag", raised by the
#      game when there's mail) and a door at the front. A child "Envelope" sits inside the mouth; the game shows it.
x = 2.0
mb = item('Prop_mailbox', x)
RED, REDD, FLAG, PAPER, STAMP = mat('BoxRed', 0x9C3B2E, .55), mat('BoxRedDark', 0x7A2C22, .6), mat('FlagRed', 0xC0392B, .5), mat('Envelope', 0xF1E8D8, .85), mat('Stamp', 0x557A8C, .6)
put(box('MailPost', (.1, .1, 1.12), (x, 0, .56), POST, bevel=.01), mb)
put(box('MailShelf', (.22, .5, .03), (x, 0, 1.115), POSTD, bevel=.006), mb)
# the box: a half-cylinder lid over straight sides, running along Y (front of the box at -Y)
vs, fs, SEG, L, W, H = [], [], 12, .46, .26, .14
for j, yy in enumerate((-L / 2, L / 2)):
    for k in range(SEG + 1):
        a = math.pi * k / SEG; vs.append((x + math.cos(a) * W / 2, yy, 1.13 + H + math.sin(a) * W / 2))
for k in range(SEG): fs.append((k, k + 1, SEG + 1 + k + 1, SEG + 1 + k))
me = bpy.data.meshes.new('MailLid'); me.from_pydata(vs, [], fs); me.update(); lid = bpy.data.objects.new('MailLid', me); coll().objects.link(lid); lid.data.materials.append(RED)
sm = lid.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .012; select_only(lid); bpy.ops.object.modifier_apply(modifier=sm.name); put(lid, mb)
for sx in (-1, 1): put(box('MailSide', (.012, L, H), (x + sx * W / 2, 0, 1.13 + H / 2), RED), mb)
put(box('MailBottom', (W, L, .012), (x, 0, 1.136), RED), mb)
put(box('MailBack', (W, .012, H), (x, L / 2, 1.13 + H / 2), REDD), mb)
put(blob('MailBackRound', [{'co': (x, L / 2, 1.13 + H), 'r': W / 2, 'size': (1, .05, 1)}], REDD, res=.012, ratio=.5), mb)
put(box('MailDoor', (W + .01, .014, H + .02), (x, -L / 2 - .004, 1.13 + H / 2), REDD, bevel=.004), mb)
dv = [(x, -L / 2 - .004, 1.13 + H)] + [(x + math.cos(math.pi * k / SEG) * (W / 2 + .005), -L / 2 - .004, 1.13 + H + math.sin(math.pi * k / SEG) * (W / 2 + .005)) for k in range(SEG + 1)]
dme = bpy.data.meshes.new('MailDoorTop'); dme.from_pydata(dv, [], [(0, k + 1, k + 2) for k in range(SEG)]); dme.update()
dtop = bpy.data.objects.new('MailDoorTop', dme); coll().objects.link(dtop); dtop.data.materials.append(REDD)
sm2 = dtop.modifiers.new('solid', 'SOLIDIFY'); sm2.thickness = .014; select_only(dtop); bpy.ops.object.modifier_apply(modifier=sm2.name); put(dtop, mb)   # the door's rounded top closes the arch
put(ico('MailLatch', .012, (x, -L / 2 - .016, 1.13 + H * .8), mat('Brass', 0xC9A04F, .3), sub=1), mb)
put(blob('MailSnow', [{'co': (x, -.1 + k * .1, 1.13 + H + W / 2 + .01), 'r': .07, 'size': (1.3, 1, .45)} for k in range(3)], SNOW, res=.012, ratio=.5), mb)
# the flag on a pivot at the side: arm and a square flag; down = along the box, up = pointing at the sky
fl = empty('Flag', (x + W / 2 + .012, .12, 1.22)); put(fl, mb)   # raised, it stands well clear of the lid
put(box('FlagArm', (.012, .34, .02), (x + W / 2 + .018, -.05, 1.22), FLAG), fl)
put(box('FlagPlate', (.01, .11, .09), (x + W / 2 + .018, -.17, 1.265), FLAG, bevel=.004), fl)
# an envelope poking out of the mouth, its stamp showing
env = empty('Envelope', (x, -L / 2 + .02, 1.17)); put(env, mb)
put(box('EnvelopeBody', (.16, .1, .006), (x, -L / 2 + .02, 1.17), PAPER, rot=(math.radians(-14), 0, math.radians(4))), env)
put(box('EnvelopeStamp', (.025, .03, .002), (x + .055, -L / 2 - .01, 1.178), STAMP, rot=(math.radians(-14), 0, math.radians(4))), env)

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
