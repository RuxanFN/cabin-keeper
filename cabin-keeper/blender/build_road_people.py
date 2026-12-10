"""
The gear for the people along the Godot 2.0 drive (godot/scripts/road_people.gd): a cross-country skier's skis and poles, a resident's
dog, and the kids' sleds by the roadside cabins.

  blender.exe -b --factory-startup --python build_road_people.py -- <out_dir> [--preview <preview_dir>] [--only Animal_dog]

Writes <out_dir>/road_people.glb. Game axes (x right, y up, z forward = Blender -Y), each piece an empty at the origin:
  Gear_ski       one classic touring ski: origin at the binding's toe bar on the snow, tip curling up at +Z, base at y 0
  Gear_pole      one ski pole: origin at the top of the grip, the shaft running down -Y to the tip (1.25 m), basket near the tip
  Animal_dog     a husky with a red collar, facing +Z, feet on y 0. Pivots like road_animals.glb (Body, Head at the base of the neck,
                 LegFL/FR/BL/BR at the shoulders and hips, Tail at its root), plus the empty "Collar" where the leash clips on
  Gear_toboggan  a kid's wooden toboggan: curled front at +Z, origin on the snow under its middle, seat top about y .07;
                 "RopeAt" empty at the curl, where the pull rope ties on
  Gear_sled      a kid's red runner sled: steel runners, slatted deck at about y .15, a steering bar; "RopeAt" at the bar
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
def mesh_obj(name, vs, fs, m):
    import bmesh
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
def gtube(name, pts, r0, r1, m, seg=6):   # a tapering round stick through game-axis points
    pts = [Vector(A(*p)) for p in pts]; vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized(); a = t.cross(Vector((0, 0, 1)))
        a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized(); rr = r0 + (r1 - r0) * i / max(1, n - 1)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    return mesh_obj(name, vs, fs, m)
def slab(name, pts, w, t, m, x=0.0):
    """A flat board swept along game-axis points that lie in one x plane (a ski, a runner, a slat with a curl): `w` wide (a number,
    or a list per point), `t` thick, its underside on the points."""
    P = [Vector((x, p[1], p[2])) for p in pts]; n = len(P); vs, fs = [], []
    ws = w if isinstance(w, (list, tuple)) else [w] * n
    for i, p in enumerate(P):
        tg = (P[min(n - 1, i + 1)] - P[max(0, i - 1)]).normalized()
        up = Vector((0, tg.z, -tg.y)).normalized()   # the board's normal in the y-z plane, up for a flat board running +z
        hw = ws[i] / 2
        for dx, du in ((-hw, 0), (hw, 0), (hw, t), (-hw, t)):
            q = p + Vector((dx, 0, 0)) + up * du
            vs.append(A(q.x, q.y, q.z))
    for i in range(n - 1):
        for k in range(4): fs.append((i * 4 + k, i * 4 + (k + 1) % 4, (i + 1) * 4 + (k + 1) % 4, (i + 1) * 4 + k))
    fs.append((3, 2, 1, 0)); fs.append(tuple((n - 1) * 4 + k for k in range(4)))
    return mesh_obj(name, vs, fs, m)
def curl(z0, z1, y0, rise, r, n=10, back=0.0):
    """Points running +z from z0 to z1 at height y0, then curling up and back over a radius r (rise is how far round, in radians)."""
    pts = [(0, y0, z0 + (z1 - z0) * i / 6) for i in range(7)]
    for k in range(1, n + 1):
        a = rise * k / n
        pts.append((0, y0 + r - r * math.cos(a), z1 + r * math.sin(a)))
    return pts

EYE = mat('AnimalEye', 0x14100E, .2)
NOSE = mat('AnimalNose', 0x1E1A1E, .4)

# ---- the ski: a long narrow waxed board, a red top with a cream stripe, the tip turned up, a black three-pin binding
ski = item('Gear_ski')
SK, SB, ST, SN = mat('SkiTop', 0xB23A2E, .5), mat('SkiBase', 0x2A2522, .35), mat('SkiStripe', 0xEDE3CC, .5), mat('SkiBinding', 0x1C1B1F, .4)
L0, L1 = -.82, .86
pts = curl(L0, L1, 0.0, 1.25, .12, 8)
wid = [.046 + .006 * (1 - abs(p[2] - .02) / .9) for p in pts]   # a little waist under the foot
put(slab('SkiBase', pts, wid, .006, SB), ski)
put(slab('SkiBody', [(0, p[1] + .006, p[2]) if i < 7 else p for i, p in enumerate(pts)], [w_ - .002 for w_ in wid], .012, SK), ski)
put(slab('SkiStripe', [(0, .0182, L0 + .05 + (L1 - .12 - L0) * i / 6) for i in range(7)], .012, .002, ST), ski)
put(gbox('SkiBindPlate', (.05, .012, .13), (0, .024, -.03), SN, bevel=.003), ski)
put(gbox('SkiToeBar', (.056, .03, .03), (0, .03, .045), SN, bevel=.005), ski)
put(gbox('SkiHeelPad', (.044, .01, .07), (0, .022, -.26), SN, bevel=.003), ski)

# ---- the pole: bamboo-brown shaft, black cork-and-rubber grip, a leather wrist loop, a wicker-look basket, a steel tip
pole = item('Gear_pole')
PS, PG, PL, PB, PT = mat('PoleShaft', 0xB89B6A, .55), mat('PoleGrip', 0x241F1E, .7), mat('PoleStrap', 0x6B4129, .8), mat('PoleBasket', 0x3A3330, .7), mat('PoleTip', 0x9EA3A8, .3)
put(gtube('PoleShaft', [(0, -.1, 0), (0, -.7, 0), (0, -1.2, 0)], .0095, .007, PS, 6), pole)
for y in (-.4, -.8):   # bamboo nodes
    put(gtube('PoleNode', [(0, y - .006, 0), (0, y + .006, 0)], .0115, .0115, PS, 6), pole)
put(gtube('PoleGrip', [(0, 0, 0), (0, -.03, 0), (0, -.1, 0), (0, -.15, 0)], .016, .014, PG, 8), pole)
put(gtube('PoleGripCap', [(0, .008, 0), (0, -.004, 0)], .012, .017, PG, 8), pole)
put(gtube('PoleStrap', [(0, -.02, .01), (.012, -.06, .05), (.01, -.12, .07), (0, -.15, .055), (-.008, -.12, .03), (0, -.07, .014)], .005, .005, PL, 5), pole)
put(torus('PoleBasket', .042, .005, A(0, -1.13, 0), PB, rot=(0, 0, 0), seg=12, ring=4), pole)
for k in range(4):
    a = k * math.pi / 2
    put(gtube('PoleSpoke', [(0, -1.13, 0), (math.cos(a) * .04, -1.13, math.sin(a) * .04)], .003, .003, PB, 4), pole)
put(cone('PoleTip', .007, .001, .06, A(0, -1.23, 0), PT, verts=6, rot=(0, 0, 0)), pole)

# ---- the dog: a husky, grey saddle over a white belly and face mask, curled tail, upright ears, a red collar with a ring
dog = item('Animal_dog')
DG, DW, DD, DN, DC, DR = mat('DogCoat', 0x6E7178, 1.0), mat('DogWhite', 0xEDEAE4, 1.0), mat('DogDark', 0x3B3D42, 1.0), mat('DogPaw', 0x2B2625, .6), mat('DogCollar', 0xB8322B, .5), mat('DogTag', 0xD8B04A, .3)
body = gpivot('Body', (0, 0, 0), dog)
tor = gblob('DogTorso', [{'co': (0, .44, -.18), 'r': .13, 'size': (.85, .95, 1.1)}, {'co': (0, .45, .02), 'r': .14, 'size': (.85, .95, 1.3)}, {'co': (0, .47, .17), 'r': .135, 'size': (.85, 1.0, 1.0)}], DG, res=.018)
paint(tor, [(DW, lambda c, n: n.z < -.35), (DD, lambda c, n: n.z > .8)]); put(tor, body)
head = gpivot('Head', (0, .5, .22), body)
put(gblob('DogNeck', glimb((0, .48, .2), (0, .6, .32), .1, .08), DG, res=.016), head)
hd = gblob('DogHead', [{'co': (0, .66, .36), 'r': .085, 'size': (.95, .9, 1.0)}, {'co': (0, .62, .46), 'r': .05, 'size': (.85, .75, 1.2)}], DG, res=.012, ratio=.55)
paint(hd, [(DW, lambda c, n: n.z < .2 or n.y < -.5)]); put(hd, head)
put(ico('DogNose', .018, A(0, .63, .53), NOSE, sub=1, scale=(1.2, 1, .8)), head)
put(torus('DogCollar', .085, .012, A(0, .54, .27), DC, rot=(math.radians(62), 0, 0), seg=14, ring=5), head)
put(torus('DogRing', .014, .003, A(0, .5, .33), DR, rot=(0, math.pi / 2, 0), seg=8, ring=4), head)
empty('Collar', A(0, .48, .335), head)
for s in (1, -1):
    put(ico('Eye', .011, A(s * .038, .69, .43), EYE, sub=1), head)
    ear = cone('DogEar', .036, .004, .09, A(s * .05, .76, .33), DG, verts=5, rot=(-.12, -s * .3, 0)); ear.scale = (1, .5, 1); put(ear, head)
tail = gpivot('Tail', (0, .52, -.3), body)
put(gblob('DogTail', [{'co': (0, .58, -.34), 'r': .045, 'size': (.9, 1.3, .9)}, {'co': (0, .66, -.33), 'r': .05}, {'co': (0, .7, -.25), 'r': .045}, {'co': (0, .68, -.18), 'r': .035}], DG, res=.012), tail)
put(gblob('DogTailTip', [{'co': (0, .64, -.15), 'r': .03}], DW, res=.01), tail)
def dleg(name, at, mid, foot, r0, r1):
    pv = gpivot(name, at, body)
    put(gblob(name + 'Up', glimb(at, mid, r0, r1), DG, res=.014, ratio=.5), pv)
    put(gtube(name + 'Low', [mid, foot], r1 * .9, r1 * .7, DW, 7), pv)
    put(gblob(name + 'Paw', [{'co': (foot[0], foot[1] + .018, foot[2] + .012), 'r': .028, 'size': (.9, .7, 1.25)}], DW, res=.008, ratio=.6), pv)
for s, sd in ((1, 'L'), (-1, 'R')):
    dleg('LegF' + sd, (s * .07, .4, .16), (s * .07, .2, .17), (s * .07, .01, .17), .05, .03)
    dleg('LegB' + sd, (s * .075, .41, -.2), (s * .075, .21, -.25), (s * .075, .01, -.21), .06, .03)

# ---- the toboggan: six maple slats side by side, curled up at the front, two cross bars, side rails and a rope eye
tob = item('Gear_toboggan')
TW, TD, TR = mat('TobogganWood', 0xC9965A, .6), mat('TobogganBar', 0x8A5A32, .6), mat('SledRope', 0xD9C9A3, .9)
for k in range(6):
    x = -.165 + k * .066
    put(slab('TobogganSlat', curl(-.55, .38, .0, 2.3, .14, 12), .06, .016, TW, x=x), tob)
for z in (-.45, -.05, .3):
    put(gbox('TobogganBar', (.4, .02, .035), (0, .025, z), TD, bevel=.004), tob)
for s in (1, -1):
    put(gtube('TobogganRail', [(s * .2, .1, -.5), (s * .2, .1, .3), (s * .2, .19, .5), (s * .2, .27, .45)], .012, .012, TD, 6), tob)
    for z in (-.45, -.05, .3):
        put(gtube('TobogganPost', [(s * .2, .03, z), (s * .2, .1, z)], .008, .008, TD, 5), tob)
put(gtube('TobogganHead', [(-.2, .27, .45), (.2, .27, .45)], .014, .014, TD, 6), tob)
put(torus('TobogganEye', .018, .005, A(0, .29, .46), TR, rot=(math.pi / 2, 0, 0), seg=8, ring=4), tob)
empty('RopeAt', A(0, .29, .47), tob)

# ---- the runner sled: red slats on a black frame, steel runners curling up at the front, a steering bar
sled = item('Gear_sled')
SR, SF, SM, SW = mat('SledRed', 0xB8302A, .55), mat('SledFrame', 0x2C2A2B, .5), mat('SledSteel', 0x8F969C, .3), mat('SledSlatWood', 0xC69A62, .6)
for s in (1, -1):
    run = curl(-.42, .3, 0.0, 2.6, .07, 10)
    put(slab('SledRunner', run, .014, .012, SM, x=s * .16), sled)
    for z in (-.32, -.02, .26):
        put(gtube('SledKnee', [(s * .16, .01, z), (s * .16, .135, z)], .009, .009, SF, 5), sled)
    put(gtube('SledSide', [(s * .16, .135, -.4), (s * .16, .135, .3)], .01, .01, SF, 6), sled)
for k in range(4):
    x = -.135 + k * .09
    put(gbox('SledSlat', (.075, .016, .78), (x, .15, -.06), SR if k in (0, 3) else SW, bevel=.004), sled)
put(gbox('SledBar', (.5, .024, .045), (0, .18, .32), SR, bevel=.006), sled)
for s in (1, -1):
    put(gtube('SledBarGrip', [(s * .2, .18, .32), (s * .27, .18, .32)], .014, .014, SF, 6), sled)
empty('RopeAt', A(0, .2, .34), sled)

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
        cam.location = c + Vector((.9, -1.0, .45)).normalized() * size * 1.6
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
        print(rt.name, 'tris', sum(len(o.data.polygons) for o in objs))
    for o in bpy.data.objects: o.hide_render = False

os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type in ('MESH', 'EMPTY'): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_people.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('PEOPLE_OK')
