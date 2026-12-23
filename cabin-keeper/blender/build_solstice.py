"""
What Ada's inn puts out as the solstice comes nearer, for the Godot 2.0 game (godot/scripts/winter.gd), life size, in metres.

  blender.exe -b --factory-startup --python build_solstice.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/solstice.glb (default godot/assets/models). Origins at the foot unless it hangs:
  Sol_icelantern   ice frozen in a bucket round a candle, spruce and rowan berries caught in it
  Sol_sheaf        a sheaf of oats on a pole for the birds, tied with a red ribbon, snow on its head
  Sol_garland      a spruce swag 2.6 m long, hung from its two ends (y 0), rowan berries, cones and a bow in the middle
  Sol_strawstar    a star of straw tied with red thread, hanging from its top
  Sol_candlearch   seven candles on a painted arch for a window sill
  Sol_star         a lath star with bulbs on a short mast, for the ridge of the roof
"""
import bpy, math, os, random, sys
from mathutils import Vector, Matrix, noise
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(21)
MATS = {}


def mat(name, rgb, rough=.8, glow=0, alpha=1.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); lin = [c ** 2.2 for c in rgb]
    b.inputs['Base Color'].default_value = (*lin, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Alpha'].default_value = alpha
    if glow: b.inputs['Emission Color'].default_value = (*lin, 1); b.inputs['Emission Strength'].default_value = glow
    if alpha < 1: m.surface_render_method = 'BLENDED'
    m.diffuse_color = (*lin, 1); MATS[name] = m
    return m


ICE = lambda: mat('SolIce', (.72, .86, .95), .12, 0, .55)
SNOW = lambda: mat('OutSnow', (.93, .95, .99), .95)
RED = lambda: mat('SolRibbon', (.70, .11, .12), .7)
BERRY = lambda: mat('SolBerry', (.80, .12, .08), .35)
SPRUCE = [lambda: mat('SolSpruceA', (.13, .27, .16), .85), lambda: mat('SolSpruceB', (.20, .37, .20), .85)]
STRAW = [lambda: mat('SolStrawA', (.87, .70, .36), .8), lambda: mat('SolStrawB', (.73, .55, .25), .85)]
WOOD = lambda: mat('SolWood', (.45, .30, .19), .85)
PAINT = lambda: mat('SolPaint', (.71, .13, .12), .55)
WAX = lambda: mat('SolWax', (.95, .90, .78), .5, .12)
FLAME = lambda: mat('SolFlame', (1, .78, .38), .5, 5)


class Build:
    """Collects tubes, lathes and blobs, one material each face, into one object."""
    def __init__(s): s.v, s.f, s.m, s.mats = [], [], [], []

    def add(s, vs, fs, m):
        if m not in s.mats: s.mats.append(m)
        k = len(s.v); s.v += [tuple(q) for q in vs]; s.f += [tuple(i + k for i in q) for q in fs]; s.m += [s.mats.index(m)] * len(fs)

    def tube(s, pts, rad, m, n=6, cap=True):
        pts = [Vector(p) for p in pts]; vs, fs = [], []
        rad = rad if isinstance(rad, (list, tuple)) else [rad] * len(pts); side = None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = (side - d * side.dot(d)).normalized() if side else d.orthogonal().normalized()
            up = d.cross(side)
            vs += [p + (side * math.cos(a) + up * math.sin(a)) * rad[i] for a in (math.tau * k / n for k in range(n))]
        for i in range(len(pts) - 1):
            for k in range(n): fs.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k))
        if cap: fs += [tuple(range(n))[::-1], tuple(range((len(pts) - 1) * n, len(pts) * n))]
        s.add(vs, fs, m)

    def lathe(s, prof, m, n=20, at=(0, 0, 0), wob=0, seed=0):
        """prof: (radius, z) from the foot up."""
        at = Vector(at); vs, fs = [], []
        for r, z in prof:
            for k in range(n):
                a = math.tau * k / n; q = Vector((math.cos(a) * r, math.sin(a) * r, z))
                vs.append(at + q * (1 + wob * noise.noise(q * 14 + Vector((seed, 0, 0)))))
        for i in range(len(prof) - 1):
            for k in range(n): fs.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k))
        s.add(vs, fs, m)

    def blob(s, at, r, m, sub=2, squash=(1, 1, 1), rough=.18):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1); o = bpy.context.object
        c = Vector((R.uniform(0, 50), R.uniform(0, 50), 0)); at = Vector(at)
        vs = [at + Vector([q * k for q, k in zip(v.co * r * (1 + rough * noise.noise(v.co * 1.8 + c)), squash)]) for v in o.data.vertices]
        s.add(vs, [tuple(p.vertices) for p in o.data.polygons], m); bpy.data.objects.remove(o, do_unlink=True)

    def leaf(s, a, b, w, m, up=Vector((0, 0, 1))):
        """A needle spray or an ear: a flat diamond, folded a little so it catches the light."""
        a, b = Vector(a), Vector(b); d = b - a; x = d.cross(up); x = (x if x.length > 1e-5 else d.orthogonal()).normalized() * w
        mid = a + d * .42; y = d.cross(x).normalized() * w * .45
        s.add([a, mid + x + y, b, mid - x + y, mid - y * .6], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2, 1)], m)

    def bow(s, at, size, m, face=Vector((0, -1, 0))):
        at = Vector(at)
        for sx in (-1, 1):
            loop = [at + Vector((sx * size * x, -size * .16 * math.sin(t * math.pi), size * z)) for t, x, z in
                    ((0, 0, 0), (.2, .38, .24), (.4, .82, .34), (.55, 1.0, .12), (.7, .84, -.14), (.85, .4, -.1), (1, 0, 0))]
            s.ribbon(loop, size * .2, m)
            s.ribbon([at, at + Vector((sx * size * .28, -size * .06, -size * .55)), at + Vector((sx * size * .5, -size * .02, -size * 1.15))], size * .2, m)
        s.blob(at + face * size * .1, size * .2, m, 2, (1, .7, 1), .05)

    def ribbon(s, pts, w, m):
        vs, fs = [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); u = Vector((0, 1, 0)).cross(d); u = (u if u.length > .01 else Vector((0, 0, 1))).normalized()
            y = Vector((0, 1, 0)); h = w * .5; t = w * .09   # wide across the view, a little thickness
            vs += [p + u * h + y * t, p + u * h - y * t, p - u * h - y * t, p - u * h + y * t]
        for i in range(len(pts) - 1):
            for k in range(4): fs.append((i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k))
        e = (len(pts) - 1) * 4; fs += [(3, 2, 1, 0), (e, e + 1, e + 2, e + 3)]; s.add(vs, fs, m)

    def flame(s, at, h):
        s.lathe([(.0005, 0), (h * .2, h * .16), (h * .24, h * .34), (h * .15, h * .64), (.0005, h)], FLAME(), 10, at)

    def done(s, name, smooth=True):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); me.validate()
        for m in s.mats: me.materials.append(m)
        for p, i in zip(me.polygons, s.m): p.material_index = i; p.use_smooth = smooth
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
        return o


def sprig(b, a, d, long, m=None, needles=16, w=.006, nl=.045):
    """A spruce twig from `a` along `d`: needles all round, shorter to the tip."""
    a, d = Vector(a), Vector(d).normalized(); x = d.orthogonal().normalized(); y = d.cross(x)
    b.tube([a, a + d * long * .9], [.003, .0015], WOOD(), 4)
    for k in range(needles):
        t = (k + .5) / needles; ang = k * 2.4; out = x * math.cos(ang) + y * math.sin(ang); p = a + d * long * t
        b.leaf(p, p + (d * .8 + out).normalized() * nl * (1.1 - .45 * t), w, m or SPRUCE[k % 2]())


def icelantern():
    b = Build(); H, r0, r1, w = .27, .115, .14, .026
    out = [(r0 - .012, 0), (r0, .012)] + [(r0 + (r1 - r0) * t, .012 + (H - .012) * t) for t in (.25, .5, .75, 1)]
    b.lathe([(.0005, 0)] + out + [(r1 - .008, H + .006), (r1 - w + .006, H + .006), (r1 - w, H - .004), (r0 - w + .004, .05), (.0005, .045)], ICE(), 26, wob=.035, seed=3)
    for k in range(5):   # what froze into it: twigs and berries, standing in the wall
        a = math.tau * k / 5 + .4; rad = r0 + .002; p = Vector((math.cos(a) * rad, math.sin(a) * rad, .03))
        sprig(b, p, (math.cos(a) * .1, math.sin(a) * .1, 1), .17, needles=16, w=.0045, nl=.03)
        for j in range(3): b.blob((math.cos(a + .35 + j * .1) * (rad + .004), math.sin(a + .35 + j * .1) * (rad + .004), .09 + .028 * j + .02 * (k % 2)), .0085, BERRY(), 2, rough=.03)
    b.lathe([(.032, .046), (.032, .13), (.026, .136), (.0005, .131)], WAX(), 14)
    b.flame((0, 0, .137), .055)
    for k in range(9): a = math.tau * k / 9 + R.uniform(-.2, .2); b.blob((math.cos(a) * r1 * .93, math.sin(a) * r1 * .93, H + .004), R.uniform(.018, .03), SNOW(), 2, (1, 1, .55))
    for k in range(10): a = math.tau * k / 10 + .2; b.blob((math.cos(a) * (r0 + .015), math.sin(a) * (r0 + .015), .004), R.uniform(.03, .05), SNOW(), 2, (1, 1, .5))
    return b.done('Sol_icelantern')


def sheaf():
    b = Build(); b.tube([(0, 0, -.25), (.006, 0, .6), (0, .004, 1.5)], [.026, .023, .019], WOOD(), 9)
    tie = 1.02
    for k in range(120):
        a = k * 2.39996; u = math.sqrt((k + .5) / 120); base = .055 * u + .018; lo = .72 + .06 * R.random(); hi = tie + .42 + .16 * R.random() - .10 * u
        dirv = Vector((math.cos(a), math.sin(a), 0)); foot = dirv * (base + .085 * u) + Vector((0, 0, lo)); mid = dirv * base + Vector((0, 0, tie))
        spread = .05 + .19 * u; top = dirv * (base + spread) + Vector((0, 0, hi)); bend = dirv * (base + spread * .42) + Vector((0, 0, tie + (hi - tie) * .55)); m = STRAW[k % 2]()
        b.tube([foot, mid, bend, top], .0032, m, 4)
        droop = top + dirv * .06 + Vector((0, 0, .02 - .07 * u))
        for q in range(5):   # the ears hang from the tip
            s = top.lerp(droop, q / 5) + Vector((R.uniform(-.012, .012), R.uniform(-.012, .012), 0)); b.leaf(s, s + dirv * .025 + Vector((R.uniform(-.015, .015), R.uniform(-.015, .015), -.030)), .0065, STRAW[(k + q) % 2]())
    ring = [(math.cos(a) * .079, math.sin(a) * .079, tie + .006 * math.sin(a * 2)) for a in (math.tau * i / 18 for i in range(19))]
    for dz in (-.017, 0, .017): b.tube([(x, y, z + dz) for x, y, z in ring], .010, RED(), 6, False)
    b.bow((0, -.092, tie), .12, RED())
    for k in range(8): a = math.tau * k / 8; b.blob((math.cos(a) * .07, math.sin(a) * .07, tie + .50 + R.uniform(-.02, .02)), R.uniform(.045, .07), SNOW(), 2, (1, 1, .5))
    b.blob((0, 0, tie + .535), .085, SNOW(), 3, (1, 1, .5))
    return b.done('Sol_sheaf')


def garland():
    b = Build(); W, sag, N = 2.6, .24, 92
    at = lambda t: Vector(((t - .5) * W, 0, -sag * (1 - (2 * t - 1) ** 2)))
    b.tube([at(k / 24) for k in range(25)], .011, WOOD(), 6)
    for k in range(N):
        t = (k + .5) / N; p = at(t); d = (at(min(1, t + .01)) - at(max(0, t - .01))).normalized(); ang = k * 2.4
        out = Vector((0, math.cos(ang), math.sin(ang))); fall = Vector((0, 0, -.25)); sx = -1 if t > .5 else 1
        sprig(b, p, d * .75 * sx + out + fall, .125 + .03 * R.random(), needles=13, w=.0105, nl=.062)
    for k in range(9):   # rowan berries in bunches, a cone between
        t = (k + 1) / 10
        if k == 4: continue
        p = at(t) + Vector((0, -.06, -.035))
        if k % 2 == 0:
            for j in range(9): b.blob(p + Vector((R.uniform(-.034, .034), R.uniform(-.025, .012), R.uniform(-.034, .028))), .0125, BERRY(), 2, rough=.04)
        else:
            for row in range(6):
                for j in range(6): a = math.tau * (j + .5 * (row % 2)) / 6; rr = .024 * math.sin((row + 1.2) / 7.2 * math.pi) + .004; q = p + Vector((math.cos(a) * rr, math.sin(a) * rr, .03 - row * .014)); b.leaf(q, q + Vector((math.cos(a) * .016, math.sin(a) * .016, .004)), .010, WOOD())
    b.bow(at(.5) + Vector((0, -.09, .0)), .15, RED())
    for k in range(14):   # snow that settled on top
        t = (k + .5) / 14; b.blob(at(t) + Vector((R.uniform(-.03, .03), R.uniform(-.01, .02), .062)), R.uniform(.03, .05), SNOW(), 2, (1.7, 1, .45))
    return b.done('Sol_garland')


def strawstar():
    b = Build(); c = Vector((0, 0, -.19)); r = .13
    for k in range(8):
        a = math.pi * k / 8; d = Vector((math.cos(a), 0, math.sin(a))); long = r if k % 2 == 0 else r * .74; off = Vector((0, (k - 3.5) * .0022, 0)); n = Vector((-d.z, 0, d.x))
        for q in (-1, 0, 1): b.tube([c + off - d * long * (1 - .10 * abs(q)) + n * q * .0085, c + off + n * q * .0025, c + off + d * long * (1 - .10 * abs(q)) + n * q * .0085], .0024, STRAW[(k + q) % 2](), 5)
        for sg in (-1, 1): p = c + off + d * sg * long * .62; b.tube([p + n * .012, p + Vector((0, -.006, 0)), p - n * .012, p + Vector((0, .006, 0)), p + n * .012], .0017, RED(), 4, False)
    b.tube([c + Vector((math.cos(t) * .017, -.011, math.sin(t) * .017)) for t in (math.tau * i / 12 for i in range(13))], .0035, RED(), 5, False)
    b.tube([c + Vector((0, 0, r * .96)), (0, 0, 0)], .0011, RED(), 4)
    return b.done('Sol_strawstar')


def candlearch():
    b = Build(); W, top = .46, .20
    b.add(*box((0, 0, .011), (W + .05, .085, .022)), PAINT())
    b.add(*box((0, 0, .028), (W - .01, .06, .012)), WOOD())
    pts = [Vector((-math.cos(math.pi * t / 20) * W * .46, 0, .034 + math.sin(math.pi * t / 20) * top)) for t in range(21)]
    for dy in (-.012, .012): b.tube([p + Vector((0, dy, 0)) for p in pts], .008, PAINT(), 8)
    for k in range(7):
        a = math.pi * (k + .6) / 8.2; p = Vector((-math.cos(a) * W * .46, 0, .034 + math.sin(a) * top))
        b.lathe([(.0005, -.004), (.013, -.002), (.017, .010), (.0145, .013), (.0005, .012)], WOOD(), 12, p)
        b.lathe([(.0075, .010), (.0075, .066), (.006, .069), (.0005, .067)], WAX(), 10, p); b.flame(p + Vector((0, 0, .070)), .030)
    for sx in (-1, 1): sprig(b, (sx * .02, -.02, .04), (sx, -.12, .16), .12, needles=14, w=.004, nl=.026)
    b.blob((0, -.024, .046), .0105, BERRY(), 2, rough=.03); b.blob((.016, -.026, .041), .009, BERRY(), 2, rough=.03); b.blob((-.015, -.026, .042), .009, BERRY(), 2, rough=.03)
    return b.done('Sol_candlearch')


def box(c, s):
    x, y, z = [q / 2 for q in s]; vs = [Vector(c) + Vector((i * x, j * y, k * z)) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    return vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def star():
    b = Build(); c = Vector((0, 0, 1.12)); ro, ri = .52, .215
    b.tube([(0, .03, -.35), (0, .03, 1.45)], .026, WOOD(), 8)
    for sx in (-1, 1): b.tube([(sx * .30, .03, -.30), (0, .03, .36)], .016, WOOD(), 6)
    P = [c + Vector((math.sin(math.tau * k / 10), 0, math.cos(math.tau * k / 10))) * (ro if k % 2 == 0 else ri) for k in range(10)]
    for k in range(5):   # five crossed laths, over and under, and the thin rim round the points
        p, q = P[2 * k], P[(2 * k + 4) % 10]; y = Vector((0, -.012 + .006 * k, 0)); d = (q - p).normalized(); n = Vector((-d.z, 0, d.x)) * .017
        h = Vector((0, .007, 0)); b.add([p + y + n - h, p + y - n - h, q + y - n - h, q + y + n - h, p + y + n + h, p + y - n + h, q + y - n + h, q + y + n + h], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], WOOD())
    glow = mat('SolBulb', (1, .80, .45), .4, 4)
    for k in range(10):
        a, q = P[k], P[(k + 1) % 10]; b.tube([a + Vector((0, -.03, 0)), q + Vector((0, -.03, 0))], .0045, mat('SolWire', (.12, .16, .12)), 5)
        for t in (0, 1 / 3, 2 / 3): b.lathe([(.0005, -.030), (.017, -.018), (.020, 0), (.014, .016), (.008, .024), (.0005, .025)], glow, 10, a.lerp(q, t) + Vector((0, -.042, -.012)))
    b.blob(c + Vector((0, 0, ro + .02)), .05, SNOW(), 2, (.9, .8, .6))
    for sx in (-1, 1): b.blob(c + Vector((sx * .39, 0, .175)), .06, SNOW(), 2, (1.6, .5, .4))
    return b.done('Sol_star')


made = [icelantern(), sheaf(), garland(), strawstar(), candlearch(), star()]
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01
    sc.render.resolution_x, sc.render.resolution_y = 640, 480
    for o in made:
        for q in made: q.hide_render = q != o
        bb = [Vector(v) for v in o.bound_box]; mid = sum(bb, Vector()) / 8; size = max(o.dimensions.x, o.dimensions.z * 1.33)
        cam.location = mid + Vector((.35, -1.5, .45)).normalized() * size * 1.55; cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, o.name + '.png'); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for q in made: q.hide_render = False
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'solstice.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('SOLSTICE_OK', [(o.name, len(o.data.polygons), tuple(round(d, 2) for d in o.dimensions)) for o in made])
