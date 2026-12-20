"""
What a felled yard pine can shake loose in the Godot 2.0 yard (godot/scripts/felling.gd): an opened pinecone and an old bird's nest.

  blender.exe -b --factory-startup --python build_yard_finds.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/yard_finds.glb (default godot/assets/models). Each is one mesh, standing on z 0, a little over life size so it
reads in the snow from standing height:
  Find_cone   a cone on its side, its scales in the real golden-angle spiral, open at the base and shut toward the tip
  Find_nest   a bowl of woven twigs lined with moss and grass, one blue-grey feather, snow caught on its rim
"""
import bpy, math, os, random, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
rnd = random.Random(11)


def mat(name, hexa, rough=.9):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    lin = [(int(hexa[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
    b.inputs['Base Color'].default_value = (*lin, 1); b.inputs['Roughness'].default_value = rough
    m.diffuse_color = (*lin, 1)
    return m


M = [mat('ConeCore', '4A2C1B'), mat('ConeScale', '7A4B2B'), mat('ConeTip', 'B98A58'), mat('FindSnow', 'EEF3FA'),
     mat('TwigDark', '4B382A'), mat('Twig', '6E5640'), mat('TwigPale', '8F7656'), mat('NestMoss', '6A7440'), mat('NestGrass', 'B59C62'),
     mat('Feather', '6F8AA6', .6), mat('Quill', 'E4DCC8', .6)]
CORE, SCALE, TIP, SNOW, T0, T1, T2, MOSS, GRASS, FEATHER, QUILL = range(11)


class Build:
    def __init__(self): self.v, self.f, self.m = [], [], []

    def add(self, vs, fs, m):
        b = len(self.v); self.v += [Vector(p) for p in vs]
        for k, f in enumerate(fs): self.f.append([b + i for i in f]); self.m.append(m[k] if isinstance(m, list) else m)

    def tube(self, pts, r0, r1, m, seg=5):
        n = len(pts); vs, fs = [], []
        for i, p in enumerate(pts):
            t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
            a = t.cross(Vector((.13, .2, 1))).normalized(); b = t.cross(a); r = r0 + (r1 - r0) * i / (n - 1)
            vs += [p + (a * math.cos(q / seg * math.tau) + b * math.sin(q / seg * math.tau)) * r for q in range(seg)]
        for i in range(n - 1):
            fs += [(i * seg + q, i * seg + (q + 1) % seg, (i + 1) * seg + (q + 1) % seg, (i + 1) * seg + q) for q in range(seg)]
        fs += [tuple(range(seg))[::-1], tuple((n - 1) * seg + q for q in range(seg))]
        self.add(vs, fs, m)

    def lump(self, c, size, m):   # a soft flattened lump
        vs, fs = [], []
        for i in range(5):
            a = math.pi * (i + .5) / 5
            for q in range(8):
                w = 1 + rnd.uniform(-.12, .12)
                vs.append(c + Vector((math.sin(a) * math.cos(q / 8 * math.tau) * size[0] * w, math.sin(a) * math.sin(q / 8 * math.tau) * size[1] * w, math.cos(a) * size[2])))
        for i in range(4): fs += [(i * 8 + q, (i + 1) * 8 + q, (i + 1) * 8 + (q + 1) % 8, i * 8 + (q + 1) % 8) for q in range(8)]
        fs += [tuple(range(8)), tuple(32 + q for q in range(8))[::-1]]
        self.add(vs, fs, m)

    def done(self, name, turn=Matrix()):
        vs = [turn @ p for p in self.v]; low = min(p.z for p in vs)
        me = bpy.data.meshes.new(name); me.from_pydata([p - Vector((0, 0, low)) for p in vs], [], self.f)
        used = sorted(set(self.m))
        for k in used: me.materials.append(M[k])
        for p, k in zip(me.polygons, self.m): p.material_index = used.index(k)
        me.update()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        return o


# ---- the cone: base at z 0, tip up, laid on its side at the end
c = Build(); H = .15; N = 84
c.tube([Vector((0, 0, z)) for z in (-.012, 0, H * .5, H * .96)], .011, .005, CORE, 7)
for i in range(N):
    k = i / (N - 1); a = i * math.radians(137.508); z = H * (.02 + .93 * k ** .92)
    long = .050 * math.sin(math.pi * (.30 + .66 * k)) + .004                    # fattest a third of the way up
    lift = math.radians(8 + 62 * k ** 1.2 + rnd.uniform(-5, 5))                   # open at the base, shut at the tip
    wide = long * .46 + .003
    out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-out.y, out.x, 0)); up = Vector((0, 0, 1))
    d = out * math.cos(lift) + up * math.sin(lift); n = up * math.cos(lift) - out * math.sin(lift); o = out * .004 + up * z
    rows = [(0, .35, .0016, 0), (.45, .85, .0026, -.0015), (.80, 1.0, .0038, .0005), (1.0, .55, .0020, .005)]
    vs = []
    for t, w, thick, curl in rows:
        p = o + d * long * t + n * curl
        vs += [p - side * wide * w + n * thick * .3, p + n * thick, p + side * wide * w + n * thick * .3, p - n * thick]
    fs, ms = [], []
    for r in range(3):
        for q in range(4):
            fs.append((r * 4 + q, r * 4 + (q + 1) % 4, r * 4 + 4 + (q + 1) % 4, r * 4 + 4 + q)); ms.append(TIP if r == 2 else SCALE)
    fs.append((12, 13, 14, 15)); ms.append(TIP)
    c.add(vs, fs, ms)
cone = c.done('Find_cone', Matrix.Rotation(math.radians(82), 4, 'Y') @ Matrix.Rotation(.4, 4, 'Z'))

# ---- the nest
b = Build(); R = .115
for i in range(230):   # twigs laid round the bowl, each bending with it and poking out a little at its ends
    k = rnd.random(); a0 = rnd.uniform(0, math.tau); arc = rnd.uniform(.7, 1.7) * rnd.choice((-1, 1))
    z = .012 + k * .072; r = R * (.66 + .36 * math.sin(k * 1.75)) + rnd.uniform(-.012, .012); dz = rnd.uniform(-.02, .022)
    pts = []
    for s in range(6):
        t = s / 5; e = abs(t - .5) * 2
        rr = r + e ** 3 * rnd.uniform(.0, .028); a = a0 + arc * t
        pts.append(Vector((math.cos(a) * rr, math.sin(a) * rr, max(.004, z + dz * (t - .5) + math.sin(t * 9 + i) * .002))))
    w = rnd.uniform(.0016, .0034)
    b.tube(pts, w, w * .5, rnd.choice((T0, T0, T1, T1, T2)), 5)
for i in range(26):   # a few that stick out
    a = rnd.uniform(0, math.tau); p = Vector((math.cos(a) * R * .95, math.sin(a) * R * .95, rnd.uniform(.02, .08)))
    d = Vector((math.cos(a + rnd.uniform(-1.2, 1.2)), math.sin(a + rnd.uniform(-1.2, 1.2)), rnd.uniform(-.1, .5))).normalized()
    b.tube([p, p + d * .025, p + d * rnd.uniform(.04, .065) + Vector((0, 0, .006))], .0022, .001, rnd.choice((T0, T1)), 4)
vs, fs = [], []   # the bowl under the lining
for i in range(7):
    k = i / 6; r = R * .86 * math.sin(k * math.pi / 2) + .001; z = .020 + .052 * (1 - math.cos(k * math.pi / 2))
    vs += [Vector((math.cos(q / 22 * math.tau), math.sin(q / 22 * math.tau), 0)) * r + Vector((0, 0, z + rnd.uniform(-.003, .003))) for q in range(22)]
for i in range(6): fs += [(i * 22 + q, i * 22 + (q + 1) % 22, (i + 1) * 22 + (q + 1) % 22, (i + 1) * 22 + q) for q in range(22)]
b.add(vs, fs, [MOSS if rnd.random() < .45 else GRASS for _ in fs])
for i in range(90):   # dry grass round the inside
    a0 = rnd.uniform(0, math.tau); k = rnd.uniform(.35, 1); r = R * .84 * math.sin(k * math.pi / 2); z = .025 + .052 * (1 - math.cos(k * math.pi / 2))
    b.tube([Vector((math.cos(a0 + t * .9) * r, math.sin(a0 + t * .9) * r, z + .004 * math.sin(t * 3 + i))) for t in (0, .33, .66, 1)], .0014, .0007, GRASS if i % 3 else MOSS, 3)
q0, q1 = Vector((-.035, .01, .040)), Vector((.075, .045, .105))   # the feather, caught in the lining
ax = (q1 - q0).normalized(); sd = ax.cross(Vector((.2, -.5, 1))).normalized(); nn = sd.cross(ax)
spine = [q0.lerp(q1, t / 8) + nn * math.sin(t / 8 * math.pi) * .010 for t in range(9)]
b.tube(spine, .0012, .0004, QUILL, 4)
for s in (-1, 1):
    vs, fs = [], []
    for t in range(2, 9):
        w = .016 * math.sin(math.pi * min(1, (t - 1.4) / 7.4)) ** .7
        vs += [spine[t], spine[t] + sd * s * w + ax * .006 - nn * .003]
    for t in range(6): fs += [(t * 2, t * 2 + 1, t * 2 + 3, t * 2 + 2), (t * 2, t * 2 + 2, t * 2 + 3, t * 2 + 1)]
    b.add(vs, fs, FEATHER)
for a, s in ((.4, 1), (.75, .8), (1.15, .9), (3.6, .9), (4.0, .7)):   # snow caught on the rim
    b.lump(Vector((math.cos(a) * R, math.sin(a) * R, .088)), (.026 * s, .024 * s, .011 * s), SNOW)
nest = b.done('Find_nest')

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = sc.render.resolution_y = 560
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    for o in (cone, nest):
        cone.hide_render, nest.hide_render = o is not cone, o is not nest
        mid = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices); size = max(o.dimensions)
        cam.location = mid + Vector((.5, -1, .9)).normalized() * size * 2.1
        cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam.data.clip_start = .01
        sc.render.filepath = os.path.join(PREVIEW, o.name + '.png'); bpy.ops.render.render(write_still=True)
    cone.hide_render = nest.hide_render = False
    bpy.data.objects.remove(cam, do_unlink=True)

for o in (cone, nest):
    assert abs(min(v.co.z for v in o.data.vertices)) < 1e-5 and .1 < max(o.dimensions) < .4, (o.name, tuple(o.dimensions))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'yard_finds.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('FINDS_OK', [(o.name, len(o.data.polygons), tuple(round(d, 3) for d in o.dimensions)) for o in (cone, nest)])
