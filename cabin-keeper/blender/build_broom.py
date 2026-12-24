"""
The shopkeepers' corn broom (godot/scripts/town_hold.gd "broom"), life size, in the shovel's own frame: the bristles' tips at the origin,
the handle up +Y, flat across X.

  blender.exe -b --factory-startup --python build_broom.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/broom.glb (default godot/assets/models), one node `Item_broom`. The mesh helpers are build_town_props.py's.
"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_town_props.py'), encoding='utf-8').read(); exec(src[:src.index('# ---------------------------------------------------------------- the ice rod')])
WOOD, WOODD, STRAW, STRAWD, STRAWL = mat('BroomWood', 0xA9713F, .6), mat('BroomWoodDark', 0x7A4C28, .7), mat('BroomStraw', 0xD8B061, .95), mat('BroomStrawDark', 0xB28842, .95), mat('BroomStrawLight', 0xE9CB86, .95)
TWINE, CORD = mat('BroomTwine', 0xB23A2C, .8), mat('BroomCord', 0xE6DAC0, .9)
root = item('Item_broom'); M = Mesh(); TOPY = 1.28
def prof(y):
    """Half width and half depth of the head at height y: a skirt at the tips, square shoulders, drawn in to the handle."""
    if y < .30: u = y / .30; return .155 - .035 * u ** .8, .030 + .012 * math.sin(PI * min(1, u + .15))
    u = min(1, (y - .30) / .13); s = u * u * (3 - 2 * u); return .120 * (1 - s) + .021 * s, .034 * (1 - s) + .021 * s
# the handle, hand-turned: a hair uneven, a rounded top with a dark band, a hole with a loop of cord
hs = [.36 + i * (TOPY - .36) / 26 for i in range(27)]
M.tube([(.0015 * math.sin(y * 5), y, .0015 * math.cos(y * 4)) for y in hs] + [(0, TOPY + .007, 0), (0, TOPY + .011, 0)], [.0145 + .0008 * math.sin(y * 9) for y in hs] + [.010, .003], WOOD, 14)
M.tube([(0, 1.165, 0), (0, 1.168, 0), (0, 1.192, 0), (0, 1.195, 0)], [.0146, .0162, .0162, .0146], WOODD, 14)
M.tube([(.016 * math.sin(a), TOPY - .035 + .045 * (1 - math.cos(a)) * .5 + .0, .016 + .03 * math.sin(a * .5)) for a in [i / 16 * TAU for i in range(17)]], .0024, CORD, 6)
# the head: a solid core, and stalks of corn laid over it, each to its own length
ys = [.035 + i * .395 / 18 for i in range(19)]; n = 28; vs, fs = [], []
for y in ys:
    w, d = prof(y); vs += [(w * .93 * math.copysign(abs(math.cos(a)) ** .7, math.cos(a)), y, d * .88 * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))) for a in [k / n * TAU for k in range(n)]]
for i in range(18): fs += [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for k in range(n)]
M.add(vs, fs + [tuple(range(n))[::-1], tuple(18 * n + k for k in range(n))], STRAWD)
for k in range(110):
    a = k / 110 * TAU + rnd.uniform(-.02, .02); lo = max(0, rnd.gauss(.008, .012)); fan = rnd.uniform(-.006, .006); c, s = math.cos(a), math.sin(a); pts = []
    for i in range(9):
        y = lo + (.425 - lo) * i / 8; w, d = prof(y); u = 1 - i / 8
        pts.append((w * math.copysign(abs(c) ** .7, c) + fan * u * 1.5, y, d * math.copysign(abs(s) ** .8, s) + rnd.uniform(-.002, .003) * u))
    M.tube(pts, [.0022, .0034, .0040, .0042, .0042, .0042, .0040, .0036, .0028], rnd.choices([STRAW, STRAWL, STRAWD], [6, 3, 2])[0], 5)
# three rows of red stitching right round the head, and the binding at the neck
for y in (.215, .255, .295):
    w, d = prof(y); m = 44
    M.tube([((w + .0035) * math.copysign(abs(math.cos(a)) ** .7, math.cos(a)), y + .003 * math.sin(a * 22), (d + .0035) * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))) for a in [i / m * TAU for i in range(m + 1)]], .0026, TWINE, 6)
for i in range(7):
    y = .405 + i * .0062; w, d = prof(y); M.ring((0, y, 0), (0, 1, 0), max(w, .021) + .0022, .0032, TWINE, 22, 6)
M.out('Broom', root, smooth=45)
print('BROOM', sum(len(p.vertices) - 2 for o in root.children for p in o.data.polygons), 'triangles')
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True); sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 640; sc.world = bpy.data.worlds.new('W'); sc.world.color = (.16, .13, .12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 60; cam.data.clip_start = .01
    for nm, eye, tg in (('broom', (1.0, 1.0, 1.9), (0, .64, 0)), ('broom_head', (.35, .45, .75), (0, .22, 0))):
        cam.location = G(eye); cam.rotation_euler = (G(tg) - G(eye)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = os.path.join(PREVIEW, nm + '.png'); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'broom.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
