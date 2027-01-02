"""
Wildlife for the Godot 2.0 drive (its script is gone: no animals cross the road any more): a deer, a fox and a moose to go with 1.0's reindeer and hare.

  blender.exe -b --factory-startup --python build_road_animals.py -- <out_dir> [--preview <preview_dir>] [--only Animal_fox]

Writes <out_dir>/road_animals.glb. Each animal is an empty at the origin, facing the game's +Z (Blender -Y), feet on y 0, built like the
1.0 animals in build_extras.py. Pivots: "Body" (the whole animal), "Head" (at the base of the neck: neck and head dip together),
"LegFL/FR/BL/BR" (at the shoulder and hip joints, so rotating X swings the leg), and "Tail" (fox and deer) at the tail's root.
  Animal_deer   a white-tailed buck: tan coat, pale belly, white tail flag, small forked antlers
  Animal_fox    a red fox: rust coat, white chest and tail tip, black socks and ear backs, a big brush
  Animal_moose  a bull moose: dark brown, humped shoulders, a long drooping muzzle with a bell, wide palmate antlers
Reuses the helpers in build_models.py (above the Biscuit marker).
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
ONLY = ARGS[ARGS.index('--only') + 1].split(',') if '--only' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name):
    r = empty(name, (0, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def A(gx, gy, gz): return (gx, -gz, gy)   # game axes (x right, y up, z forward) -> Blender
def gblob(name, elems, m, res=.03, ratio=.45):
    return blob(name, [{**e, 'co': A(*e['co']), **({'size': (e['size'][0], e['size'][2], e['size'][1])} if 'size' in e else {})} for e in elems], m, res=res, ratio=ratio)
def glimb(a, b, r0, r1, step=.04):
    a, b = Vector(a), Vector(b); n = max(2, int((b - a).length / step) + 1)
    return [{'co': tuple(a.lerp(b, i / (n - 1))), 'r': r0 + (r1 - r0) * i / (n - 1)} for i in range(n)]
def gpivot(name, at, parent): return empty(name, A(*at), parent)
def gbox(name, size, loc, m, rot=(0, 0, 0), bevel=0.0): return box(name, (size[0], size[2], size[1]), A(*loc), m, rot=rot, bevel=bevel)
def gtube(name, pts, r0, r1, m, seg=6):   # a tapering stick from game-axis points
    pts = [Vector(A(*p)) for p in pts]; vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized(); a = t.cross(Vector((0, 0, 1)))
        a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized(); rr = r0 + (r1 - r0) * i / max(1, n - 1)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
def mat2(name, hexcol, rough=.9):
    return mat(name, hexcol, rough)
def leg(root, body, name, at, mid, foot, r0, r1, upper, lower, hoof, hw=.03):
    pv = gpivot(name, at, body)
    put(gblob(name + 'Up', glimb(at, mid, r0, r1), upper, res=.02, ratio=.5), pv)
    put(gtube(name + 'Low', [mid, foot], r1 * .9, r1 * .6, lower, 7), pv)
    put(gblob(name + 'Hoof', [{'co': (foot[0], foot[1] + .03, foot[2] + .012), 'r': hw, 'size': (.8, 1, 1.45)}], hoof, res=.01, ratio=.6), pv)
    return pv
def eyes(head, pts, r, m):
    for p in pts: put(ico('Eye', r, A(*p), m, sub=1), head)

EYE = mat2('AnimalEye', 0x14100E, .2)
NOSE = mat2('AnimalNose', 0x1E1A1E, .4)

# ---- the buck: slim, long-legged, a pale belly, white under the tail, little two-tined antlers
deer = item('Animal_deer')
DC, DB, DL, DH, DA = mat2('WtdCoat', 0xA77B52, 1.0), mat2('WtdBelly', 0xEADFC8, 1.0), mat2('WtdLeg', 0x7C5A3C, .95), mat2('WtdHoof', 0x231C18, .5), mat2('WtdAntler', 0xD0BB92, .75)
body = gpivot('Body', (0, 0, 0), deer)
tor = gblob('DeerTorso', [{'co': (0, .86, -.4), 'r': .23, 'size': (.9, .95, 1.1)}, {'co': (0, .84, -.02), 'r': .25, 'size': (.85, .85, 1.6)}, {'co': (0, .88, .36), 'r': .21, 'size': (.85, 1, 1.1)}], DC, res=.03)
paint(tor, [(DB, lambda c, n: n.z < -.5)]); put(tor, body)
put(gblob('DeerRump', [{'co': (0, .94, -.58), 'r': .1, 'size': (1.2, 1, .7)}], DB, res=.02), body)
head = gpivot('Head', (0, .95, .5), body)
put(gblob('DeerNeck', glimb((0, .95, .46), (0, 1.3, .82), .13, .085), DC, res=.025), head)
hd = gblob('DeerHead', [{'co': (0, 1.36, .95), 'r': .09, 'size': (.85, .85, 1.3)}, {'co': (0, 1.31, 1.07), 'r': .06, 'size': (.9, .85, 1.25)}], DC, res=.016)
put(hd, head)
put(ico('DeerNose', .026, A(0, 1.315, 1.13), NOSE, sub=1, scale=(1.1, 1, .8)), head)
for s in (1, -1):
    eyes(head, [(s * .062, 1.395, .96)], .014, EYE)
    ear = cone('DeerEar', .034, .004, .12, A(s * .1, 1.43, .88), DC, verts=6, rot=(0, -s * 1.0, 0)); ear.scale = (1, .45, 1); put(ear, head)
    beam = [(s * .045, 1.44, .9), (s * .07, 1.58, .86), (s * .1, 1.7, .9), (s * .11, 1.78, .98)]
    put(gtube('DeerAntler', beam, .017, .008, DA, 6), head)
    put(gtube('DeerTine', [(s * .07, 1.55, .87), (s * .1, 1.62, .98), (s * .1, 1.67, 1.04)], .011, .005, DA, 5), head)
    put(gtube('DeerTine2', [(s * .1, 1.7, .9), (s * .15, 1.76, .84)], .01, .005, DA, 5), head)
tail = gpivot('Tail', (0, .96, -.62), body)
put(gblob('DeerTail', [{'co': (0, .94, -.7), 'r': .06, 'size': (.7, 1.3, 1.1)}, {'co': (0, .86, -.74), 'r': .05, 'size': (.7, 1.2, .8)}], DB, res=.015), tail)
for s, sd in ((1, 'L'), (-1, 'R')):
    leg(deer, body, 'LegF' + sd, (s * .1, .78, .34), (s * .1, .42, .36), (s * .1, .04, .35), .07, .04, DC, DL, DH, .026)
    leg(deer, body, 'LegB' + sd, (s * .1, .8, -.38), (s * .1, .44, -.46), (s * .1, .04, -.4), .09, .042, DC, DL, DH, .026)

# ---- the fox: low and quick, rust coat, white chest and brush tip, black socks and ear backs
fox = item('Animal_fox')
FC, FW, FK, FB = mat2('FoxCoat', 0xC7662E, 1.0), mat2('FoxWhite', 0xF2EBDD, 1.0), mat2('FoxBlack', 0x2A211E, .9), mat2('FoxBrush', 0xB45826, 1.0)
body = gpivot('Body', (0, 0, 0), fox)
tor = gblob('FoxTorso', [{'co': (0, .3, -.16), 'r': .1, 'size': (.9, .95, 1.3)}, {'co': (0, .31, .08), 'r': .105, 'size': (.85, .95, 1.4)}, {'co': (0, .31, .22), 'r': .095}], FC, res=.014)
paint(tor, [(FW, lambda c, n: n.z < -.45)]); put(tor, body)
head = gpivot('Head', (0, .34, .24), body)
put(gblob('FoxNeck', glimb((0, .32, .2), (0, .4, .34), .075, .06), FC, res=.012), head)
hd = gblob('FoxHead', [{'co': (0, .42, .36), 'r': .065, 'size': (.95, .85, 1.0)}, {'co': (0, .39, .45), 'r': .04, 'size': (.8, .75, 1.3)}], FC, res=.01, ratio=.55)
paint(hd, [(FW, lambda c, n: n.z < -.6)]); put(hd, head)
put(ico('FoxNose', .014, A(0, .39, .515), NOSE, sub=1), head)
for s in (1, -1):
    eyes(head, [(s * .04, .445, .4)], .008, EYE)
    ear = cone('FoxEar', .03, .004, .09, A(s * .045, .5, .33), FK, verts=5, rot=(-.15, -s * .25, 0)); ear.scale = (1, .5, 1); put(ear, head)
tail = gpivot('Tail', (0, .33, -.3), body)
put(gblob('FoxBrush', [{'co': (0, .3, -.4), 'r': .06, 'size': (.9, .9, 1.3)}, {'co': (0, .27, -.54), 'r': .075, 'size': (.9, .9, 1.4)}, {'co': (0, .22, -.68), 'r': .06}], FB, res=.014), tail)
put(gblob('FoxBrushTip', [{'co': (0, .2, -.74), 'r': .05, 'size': (.9, .9, 1.1)}], FW, res=.01), tail)
for s, sd in ((1, 'L'), (-1, 'R')):
    leg(fox, body, 'LegF' + sd, (s * .06, .26, .2), (s * .06, .14, .22), (s * .06, .02, .22), .04, .022, FC, FK, FK, .018)
    leg(fox, body, 'LegB' + sd, (s * .065, .27, -.2), (s * .065, .14, -.25), (s * .065, .02, -.22), .05, .024, FC, FK, FK, .018)

# ---- the moose: huge and dark, a hump over the shoulders, stilt legs, a long soft muzzle, a bell, palmate antlers
moose = item('Animal_moose')
MC, ML, MH, MA, MM = mat2('MooseCoat', 0x3F2C22, 1.0), mat2('MooseLeg', 0xA89A86, 1.0), mat2('MooseHoof', 0x1B1614, .5), mat2('MooseAntler', 0xB8A27A, .8), mat2('MooseMuzzle', 0x5A4535, 1.0)
body = gpivot('Body', (0, 0, 0), moose)
tor = gblob('MooseTorso', [{'co': (0, 1.38, -.58), 'r': .36, 'size': (.85, .9, 1.0)}, {'co': (0, 1.46, -.05), 'r': .42, 'size': (.82, .9, 1.4)}, {'co': (0, 1.58, .42), 'r': .36, 'size': (.8, 1, 1.0)},
                       {'co': (0, 1.74, .32), 'r': .22, 'size': (.7, 1, 1.2)}], MC, res=.05, ratio=.4)
put(tor, body)
head = gpivot('Head', (0, 1.6, .62), body)
put(gblob('MooseNeck', glimb((0, 1.62, .55), (0, 1.74, 1.0), .24, .17, step=.06), MC, res=.045), head)
hd = gblob('MooseHead', [{'co': (0, 1.74, 1.1), 'r': .22, 'size': (.85, .9, 1.3)}, {'co': (0, 1.58, 1.36), 'r': .17, 'size': (.9, .95, 1.5)}, {'co': (0, 1.46, 1.55), 'r': .15, 'size': (1.0, .9, 1.2)}], MC, res=.03)
paint(hd, [(MM, lambda c, n: c.z < -1.3)]); put(hd, head)
put(gblob('MooseBell', glimb((0, 1.55, .98), (0, 1.3, 1.02), .05, .035, step=.05), MC, res=.02), head)
put(ico('MooseNose', .045, A(0, 1.44, 1.72), NOSE, sub=1, scale=(1.4, .9, .8)), head)
for s in (1, -1):
    eyes(head, [(s * .17, 1.8, 1.16)], .026, EYE)
    ear = cone('MooseEar', .06, .008, .2, A(s * .2, 1.86, 1.0), MC, verts=6, rot=(0, -s * 1.15, 0)); ear.scale = (1, .45, 1); put(ear, head)
    # palmate antler: a stem out and up, a flat blade with points along its edge
    put(gtube('MooseStem', [(s * .12, 1.88, 1.05), (s * .3, 1.96, 1.02), (s * .5, 2.02, 1.0)], .04, .03, MA, 6), head)
    put(gbox('MooseBlade', (.62, .03, .5), (s * .88, 2.08, 1.0), MA, rot=(0, 0, s * .12), bevel=.012), head)
    for k in range(5):
        tx = s * (.62 + k * .13)
        put(cone('MooseTine', .028, .004, .24, A(tx, 2.08, 1.0 + (.26 if k % 2 else -.26)), MA, verts=5, rot=(math.pi / 2, 0, 0)), head)
    put(cone('MooseTine', .028, .004, .26, A(s * 1.24, 2.1, 1.0), MA, verts=5, rot=(0, s * math.pi / 2, 0)), head)
for s, sd in ((1, 'L'), (-1, 'R')):
    leg(moose, body, 'LegF' + sd, (s * .2, 1.2, .46), (s * .2, .66, .5), (s * .2, .08, .5), .13, .06, MC, ML, MH, .05)
    leg(moose, body, 'LegB' + sd, (s * .2, 1.22, -.55), (s * .2, .66, -.64), (s * .2, .08, -.58), .16, .062, MC, ML, MH, .05)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 560; sc.render.resolution_y = 420
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.55, 0.62, 0.72)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 50
    bpy.context.view_layer.update()
    for rt in roots:
        objs = [o for o in rt.children_recursive if o.type == 'MESH']
        if not objs or (ONLY and rt.name not in ONLY): continue
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; size = max((hi - lo).length, .05)
        cam.location = c + Vector((.9, -1.0, .35)).normalized() * size * 1.9
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
        print(rt.name, 'tris', sum(len(o.data.polygons) for o in objs))
    for o in bpy.data.objects: o.hide_render = False

os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type in ('MESH', 'EMPTY'): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_animals.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('ANIMALS_OK')
