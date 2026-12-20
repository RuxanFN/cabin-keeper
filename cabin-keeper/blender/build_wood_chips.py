"""
What the axe knocks out of a yard pine in the Godot 2.0 game (godot/scripts/wood_chips.gd), about life size.

  blender.exe -b --factory-startup --python build_wood_chips.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/wood_chips.glb (default godot/assets/models). One mesh each, its middle at the origin, its flat side down, its
length along X; the grain and the tones are vertex colours (linear) on one material:
  Chip0..3      felling chips: a thick slab of sapwood split along the grain, thin and torn at one end, dished; 1 and 3 keep their bark
  Splinter0..1  long thin slivers
  Bark0..1      flakes of bark, reddish inside
  Twig0..1      broken bough ends with their needles, for when the whole pine lands
"""
import bpy, math, os, random, sys
from mathutils import Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
rnd = random.Random(5)
SAP, LATE, HEART, BARK, INNER, NEEDLE, NEEDLE2, WOODY = [Vector(c) for c in (   # sRGB, as trunk_cut.gdshader's wood
    (.93, .80, .58), (.74, .50, .28), (.84, .60, .38), (.24, .15, .11), (.50, .25, .15), (.12, .23, .13), (.19, .32, .17), (.33, .22, .15))]
M = bpy.data.materials.new('Chip'); M.use_nodes = True
bs = next(n for n in M.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); bs.inputs['Roughness'].default_value = .8
vc = M.node_tree.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Color'
M.node_tree.links.new(vc.outputs['Color'], bs.inputs['Base Color'])


def obj(name, vs, fs, cols):
    """cols: one sRGB colour per face."""
    mid = sum((Vector(v) for v in vs), Vector()) / len(vs)
    me = bpy.data.meshes.new(name); me.from_pydata([Vector(v) - mid for v in vs], [], fs); me.materials.append(M)
    a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
    for p, c in zip(me.polygons, cols):
        for li in p.loop_indices: a.data[li].color = (*[max(0, q) ** 2.2 for q in c], 1)
    me.color_attributes.active_color = a; me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


def slab(name, L, W, H, bark=False, bow=.15, seed=0, inner=None):
    """A piece split along the grain: NX stations down its length, NY strips of grain across; each strip tears off at its own length."""
    NX, NY = 9, 9; vs, fs, cs = [], [], []
    tear = [(.78 + .30 * rnd.random(), .02 + .10 * rnd.random()) for _ in range(NY + 1)]
    for top in (1, 0):
        for i in range(NX + 1):
            for j in range(NY + 1):
                u, v = i / NX, j / NY * 2 - 1
                x = L * (tear[j][1] + (tear[j][0] - tear[j][1]) * u)
                wide = W * (.62 + .38 * math.sin(math.pi * min(1, u * .8 + .22)))
                thick = H * (1 - u) ** .55 * (1 - .35 * v * v) + .0009
                z = -bow * L * (4 * (u - .5) ** 2 - 1) * .25 + .10 * W * v * v
                rough = noise.noise(Vector((x * 60, v * 4 + seed, top))) * .0011
                vs.append((x, v * wide * .5 + noise.noise(Vector((x * 25, seed, 3))) * .003, z + (thick if top else 0) + rough))
    n = (NX + 1) * (NY + 1); at = lambda t, i, j: (0 if t else n) + i * (NY + 1) + j
    for i in range(NX):
        for j in range(NY):
            ring = .5 + .5 * math.sin(j * 2.3 + seed); tone = SAP.lerp(LATE, .62 * ring ** 2) * (.93 + .12 * rnd.random())
            if inner: tone = SAP.lerp(HEART, inner).lerp(LATE, .5 * ring ** 2)
            fs.append((at(1, i, j), at(1, i + 1, j), at(1, i + 1, j + 1), at(1, i, j + 1)))
            cs.append((BARK if (i + j) % 3 else BARK.lerp(INNER, .35)) * (.8 + .4 * rnd.random()) if bark else tone)
            fs.append((at(0, i, j), at(0, i, j + 1), at(0, i + 1, j + 1), at(0, i + 1, j))); cs.append(tone * .96)
    for i in range(NX):
        for j, a in ((0, 1), (NY, 0)):
            q = (at(1, i, j), at(0, i, j), at(0, i + 1, j), at(1, i + 1, j)); fs.append(q if a else q[::-1]); cs.append(SAP * .9)
    for j in range(NY):
        fs.append((at(1, 0, j), at(1, 0, j + 1), at(0, 0, j + 1), at(0, 0, j))); cs.append(LATE.lerp(SAP, .6) * (.9 + .15 * (j % 2)))   # the axe's clean face
        fs.append((at(1, NX, j), at(0, NX, j), at(0, NX, j + 1), at(1, NX, j + 1))); cs.append(SAP)
    return obj(name, vs, fs, cs)


def twig(name, L, seed):
    r = random.Random(seed); vs, fs, cs = [], [], []
    spine = [Vector((L * t / 6, .010 * math.sin(t * .9 + seed), .006 * math.sin(t * 1.3))) for t in range(7)]
    for t, p in enumerate(spine):
        w = .0042 * (1 - t / 8)
        vs += [p + Vector((0, math.cos(a), math.sin(a))) * w for a in (q * math.tau / 5 for q in range(5))]
    for t in range(6):
        for q in range(5): fs.append((t * 5 + q, t * 5 + (q + 1) % 5, t * 5 + 5 + (q + 1) % 5, t * 5 + 5 + q)); cs.append(WOODY)
    fs.append((4, 3, 2, 1, 0)); cs.append(SAP)   # the fresh break
    for k in range(120):
        t = .8 + 5.2 * k / 119; i = min(5, int(t)); p = spine[i].lerp(spine[i + 1], t - i)
        a = r.uniform(0, math.tau); d = Vector((r.uniform(.5, 1.0), math.cos(a), math.sin(a) * .75)).normalized()
        long = r.uniform(.026, .040) * (1 - .25 * t / 6); s = d.cross(Vector((.3, .2, 1))).normalized() * .0013; u = d.cross(s).normalized() * .0011
        b = len(vs); vs += [p + s, p - s * .5 + u, p - s * .5 - u, p + d * long]
        for f in ((0, 1, 3), (1, 2, 3), (2, 0, 3)): fs.append(tuple(b + q for q in f)); cs.append(NEEDLE.lerp(NEEDLE2, r.random()))
    return obj(name, vs, fs, cs)


made = [slab('Chip0', .075, .042, .013, seed=1), slab('Chip1', .060, .050, .012, bark=True, bow=.22, seed=2), slab('Chip2', .048, .034, .010, bow=.3, seed=3, inner=.8),
        slab('Chip3', .088, .036, .011, bark=True, bow=.1, seed=4), slab('Splinter0', .095, .009, .005, bow=.12, seed=5), slab('Splinter1', .070, .006, .004, bow=.25, seed=6),
        slab('Bark0', .050, .040, .006, bark=True, bow=.35, seed=7, inner=1.0), slab('Bark1', .036, .028, .005, bark=True, bow=.2, seed=8, inner=1.0),
        twig('Twig0', .17, 1), twig('Twig1', .12, 4)]
for o in made:
    assert .02 < max(o.dimensions) < .25 and len(o.data.polygons) < 600, (o.name, tuple(o.dimensions), len(o.data.polygons))
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 1200, 560
    for k, o in enumerate(made): o.location = ((k % 5) * .15, -(k // 5) * .15, 0)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01
    mid = Vector((.30, -.075, 0)); cam.location = mid + Vector((0, -.55, .75)); cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'chips.png'); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for o in made: o.location = (0, 0, 0)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'wood_chips.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('CHIPS_OK', [(o.name, len(o.data.polygons)) for o in made])
