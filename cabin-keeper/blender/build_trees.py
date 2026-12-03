"""
The forest's pines for Cabin Keeper, built bough by bough.

  blender.exe -b --factory-startup --python build_trees.py -- <out_dir> [--preview <preview_dir>]

Writes trees.glb (then run glb_to_json.js). Every tree is one top-level node holding ONE mesh (several materials), with its
origin at the foot of the trunk, Blender Z up. The game instances these (one InstancedMesh per tree kind and material), so
keep each tree a single object.

  Tree_pine1  a full, classic spruce (about 3.9 m)
  Tree_pine2  tall and slender (about 5.2 m)
  Tree_pine3  short, wide and heavy-boughed (about 3.4 m)
  Tree_pine4  an old tree: bare lower trunk, uneven boughs, a crooked top (about 4.6 m)
  Tree_yard1/2  yard pines with their lower boughs trimmed (the ones you fell): the trunk shows to about 1.2 m
  Tree_young  a young pine for the forest edge (about 1.6 m)
  Tree_far    a cheap silhouette for the far ring (tiers, not boughs)

The look: each tier is a ring of separate drooping boughs (a gabled ridge on top, a sawtooth fringe of needle clumps
along the lower edges, a darker underside), round a dark core so the tree never reads see-through. Snow lies on top of
the boughs as soft, lumpy strips that stop short of the tips and the edges, so green always shows round it. The trunk is
fluted, with streaky bark faces and a few roots flaring into the snow.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise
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

# a deep, cool spruce green with a touch of blue, slightly lighter new growth at the tips, a deep shadowed inside; bark in three tones
MATS = [mat(k, c, r) for k, c, r in [
    ('Needles', 0x1F3D2B, .95), ('NeedlesB', 0x23412B, .95), ('NeedlesTip', 0x2D4F36, .95), ('NeedlesDark', 0x112419, .95),
    ('TreeSnow', 0xEEF2F8, .9), ('TreeSnowShade', 0xD5DEEB, .9),
    ('Bark', 0x4A3222, .95), ('BarkDark', 0x35241A, .95), ('BarkLight', 0x5E4430, .95)]]
NEEDLES, NEEDLES_B, TIP, DARK, SNOW, SNOW_SH, BARK, BARK_D, BARK_L = range(9)

class Builder:
    """Collects quads/tris with a material index, then makes one flat-shaded object."""
    def __init__(self): self.bm = bmesh.new()
    def v(self, p): return self.bm.verts.new(tuple(p))
    def f(self, vs, m):
        try: face = self.bm.faces.new(vs)
        except ValueError: return None
        face.material_index = m; return face
    def finish(self, name):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        self.bm.to_mesh(me); self.bm.free()
        o = bpy.data.objects.new(name, me); coll().objects.link(o)
        for m in MATS: o.data.materials.append(m)
        for p in o.data.polygons: p.use_smooth = False
        return o

def trunk(B, rnd, h, r0, r1, lean=(0, 0), sides=7, rings=5, roots=4, bare_from=0.0):
    """A fluted, slightly wandering trunk with streaky bark and roots flaring into the ground."""
    ring = []
    for i in range(rings + 1):
        t = i / rings; z = t * h
        rr = r0 + (r1 - r0) * t
        rr *= 1 + .35 * max(0, .18 - t) / .18          # the flare at the foot
        cx = lean[0] * t * t * h + (noise.noise(Vector((t * 3, 1.7, 0))) * .03)
        cy = lean[1] * t * t * h + (noise.noise(Vector((2.3, t * 3, 0))) * .03)
        row = []
        for k in range(sides):
            a = k / sides * 2 * math.pi + i * .21
            f = 1 + (.12 if k % 2 else -.05) + (rnd.random() - .5) * .06   # flutes
            row.append(B.v((cx + math.cos(a) * rr * f, cy + math.sin(a) * rr * f, z - (.03 if i == 0 else 0))))
        ring.append(row)
    for i in range(rings):
        for k in range(sides):
            j = (k + 1) % sides
            m = BARK_D if (k * 3 + i) % 5 == 0 else BARK_L if (k + i * 2) % 7 == 0 else BARK
            B.f((ring[i][k], ring[i][j], ring[i + 1][j], ring[i + 1][k]), m)
    tip = B.v((lean[0] * h, lean[1] * h, h + .05))
    for k in range(sides): B.f((ring[-1][k], ring[-1][(k + 1) % sides], tip), BARK_D)
    # roots: low wedges running out from the flutes and diving into the snow
    for q in range(roots):
        a = q / roots * 2 * math.pi + rnd.random() * .8; L = r0 * (2.1 + rnd.random() * 1.2); w = r0 * .38
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        p0 = d * r0 * .6 + Vector((0, 0, r0 * 1.3)); p1 = d * L + Vector((0, 0, -.04))
        top = B.v(p0); l0 = B.v(d * r0 * .7 + s * w + Vector((0, 0, -.02))); r_0 = B.v(d * r0 * .7 - s * w + Vector((0, 0, -.02)))
        mid = B.v(d * (r0 + L) * .5 + Vector((0, 0, r0 * .35))); end = B.v(p1)
        B.f((top, l0, mid), BARK); B.f((top, mid, r_0), BARK_D); B.f((l0, end, mid), BARK_D); B.f((mid, end, r_0), BARK)

def bough(B, rnd, a, z, L, w, droop, lift=.18, stations=5, snow=1.0, tipcol=True, fringe=True):
    """One drooping bough from the trunk out along angle a: a gabled ridge, a sawtooth fringe of needle clumps
    on its lower edges, a dark underside, and a soft strip of snow on top that stops short of its edges and tip."""
    d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-math.sin(a), math.cos(a), 0))
    def c(t):   # the centre line: out, up a little, then down to the tip
        return d * (.04 + L * t) + Vector((0, 0, z + L * (lift * t - droop * t * t)))
    def wid(t): return w * (math.sin(math.pi * min(1, t ** .75)) ** .8) + .015
    ridge, left, right, under = [], [], [], []
    for i in range(stations + 1):
        t = i / stations; p = c(t); ww = wid(t) * (1 + (rnd.random() - .5) * .2)
        if i == stations: ww = .0
        sag = ww * .55                                     # the edges hang lower than the ridge
        jag = (.06 if i % 2 else -.02) * L * (1 if fringe else 0) * (1 - t * .5)   # needle clumps: alternately longer and shorter
        ridge.append(B.v(p + Vector((0, 0, .035 * (1 - t)))))
        left.append(B.v(p + s * ww - Vector((0, 0, sag + jag))))
        right.append(B.v(p - s * ww - Vector((0, 0, sag + (.06 * L * (1 - t * .5) if fringe and i % 2 == 0 and i else 0)))))
        under.append(B.v(p - Vector((0, 0, ww * .25 + .02))))
    for i in range(stations):
        t = (i + .5) / stations
        top = TIP if (tipcol and t > .72) else (NEEDLES_B if rnd.random() < .35 else NEEDLES)
        B.f((ridge[i], left[i], left[i + 1], ridge[i + 1]), top)
        B.f((ridge[i], ridge[i + 1], right[i + 1], right[i]), top)
        B.f((left[i], under[i], under[i + 1], left[i + 1]), DARK)
        B.f((right[i], right[i + 1], under[i + 1], under[i]), DARK)
    B.f((ridge[0], right[0], under[0], left[0]), DARK)
    # snow: settled along the ridge, thickest in the middle of the bough, gone before the tip
    if snow <= 0: return
    t0, t1 = .1 + rnd.random() * .1, .7 + rnd.random() * .14 * min(1, snow)
    n = 4; rows = []
    for i in range(n + 1):
        t = t0 + (t1 - t0) * i / n; p = c(t) + Vector((0, 0, .035 * (1 - t)))
        ww = wid(t) * (.7 + rnd.random() * .14) * min(1, snow + .25)
        k = math.sin(math.pi * i / n)                     # thin at both ends of the strip
        th = (.025 + .045 * k) * snow * (.8 + rnd.random() * .4)
        ww *= .55 + .45 * k
        sl = ww * .55 * .7                                  # follow the ridge's slope down to the sides
        rows.append([B.v(p + s * ww - Vector((0, 0, sl + .004))), B.v(p + s * ww * .5 + Vector((0, 0, th * .7 - sl * .45))),
                     B.v(p + Vector((0, 0, th))), B.v(p - s * ww * .5 + Vector((0, 0, th * .7 - sl * .45))),
                     B.v(p - s * ww - Vector((0, 0, sl + .004)))])
    for i in range(n):
        for k in range(4):
            B.f((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]), SNOW if k in (1, 2) else SNOW_SH)
    for row, rev in ((rows[0], False), (rows[-1], True)):
        cap = B.v(sum((v.co for v in row), Vector()) / 5 - Vector((0, 0, .01)))
        for k in range(4): B.f((row[k], cap, row[k + 1]) if not rev else (row[k + 1], cap, row[k]), SNOW_SH)

def core(B, z0, z1, r, sides=8):
    """The dark inside of the crown, so you never see sky straight through the tree."""
    ring = [B.v((math.cos(k / sides * 2 * math.pi) * r, math.sin(k / sides * 2 * math.pi) * r, z0)) for k in range(sides)]
    tip = B.v((0, 0, z1))
    for k in range(sides): B.f((ring[k], ring[(k + 1) % sides], tip), DARK)
    bot = B.v((0, 0, z0 - .05))
    for k in range(sides): B.f((ring[(k + 1) % sides], ring[k], bot), DARK)

def leader(B, rnd, z, h, lean=(0, 0)):
    """The very top: a narrow spire of needles with a little cap of snow."""
    sides = 6; r = .11
    base = [B.v((math.cos(k / sides * 6.283) * r, math.sin(k / sides * 6.283) * r, z)) for k in range(sides)]
    mid = [B.v((lean[0] * .4 + math.cos(k / sides * 6.283 + .5) * r * .45, lean[1] * .4 + math.sin(k / sides * 6.283 + .5) * r * .45, z + h * .55)) for k in range(sides)]
    tip = B.v((lean[0], lean[1], z + h))
    for k in range(sides):
        j = (k + 1) % sides
        B.f((base[k], base[j], mid[j], mid[k]), NEEDLES if k % 2 else TIP)
        B.f((mid[k], mid[j], tip), SNOW if k % 3 == 0 else TIP)

def pine(name, seed, height, width, tiers, per, droop=.45, lean=(0, 0), bare=0.0, snow=1.0, gaps=0.0, trunk_r=.15, top_tilt=(0, 0), young=False):
    rnd = random.Random(seed); B = Builder()
    crown0 = height * (.16 + bare)                          # where the lowest boughs start
    trunk(B, rnd, height * .82, trunk_r, trunk_r * .3, lean=lean, roots=0 if young else 4)
    core(B, crown0 - .05, height * .92, width * .3)
    for i in range(tiers):
        t = i / max(1, tiers - 1)
        z = crown0 + (height * .88 - crown0) * (t ** .92) + (rnd.random() - .5) * .06
        reach = width * (1 - t) ** .85 * (1 + (rnd.random() - .5) * .14) + .12
        n = max(4, round(per * (1 - t * .45)))
        off = rnd.random() * 6.283
        for k in range(n):
            if gaps and rnd.random() < gaps * (1 - t): continue   # an old tree has lost a few boughs low down
            a = off + k / n * 6.283 + (rnd.random() - .5) * .45
            L = reach * (.82 + rnd.random() * .3)
            zz = z + (rnd.random() - .5) * .08 - (k % 2) * (height - crown0) / tiers * .38   # boughs alternate up and down a little
            ox, oy = lean[0] * (zz / height) ** 2 * height, lean[1] * (zz / height) ** 2 * height
            B0 = len(B.bm.verts)
            bough(B, rnd, a, zz, L, w=L * (.5 + rnd.random() * .12), droop=droop * (.8 + rnd.random() * .4) * (1 - t * .25),
                  lift=.06 + t * .14, stations=4 if young else 5, snow=snow * (.55 + rnd.random() * .55) * (1 - t * .25))
            if ox or oy:
                for v in list(B.bm.verts)[B0:]: v.co.x += ox; v.co.y += oy
    leader(B, rnd, height * .88, height * .085, lean=(lean[0] * height + top_tilt[0], lean[1] * height + top_tilt[1]))
    return B.finish(name)

def far_pine(name, seed, height=4.2, width=1.5, tiers=5):
    """The far ring: jagged tiers with snow on their shoulders, a few dozen faces each."""
    rnd = random.Random(seed); B = Builder()
    trunk(B, rnd, height * .3, .13, .1, sides=5, rings=1, roots=0)
    for i in range(tiers):
        t = i / (tiers - 1); z = height * (.15 + .7 * t); r = width * (1 - t * .8); h = height * .3 * (1 - t * .35)
        n = 7; apex = B.v((0, 0, z + h)); ring, mid = [], []
        for k in range(2 * n):
            a = k / (2 * n) * 6.283 + i * .9; rr = r * (1 if k % 2 == 0 else .72)
            ring.append(B.v((math.cos(a) * rr, math.sin(a) * rr, z - (.18 if k % 2 == 0 else 0))))
            mid.append(B.v((math.cos(a) * rr * .55, math.sin(a) * rr * .55, z + h * .45)))
        for k in range(2 * n):
            j = (k + 1) % (2 * n)
            B.f((apex, mid[k], mid[j]), SNOW if rnd.random() < .7 else SNOW_SH)
            B.f((mid[k], ring[k], ring[j], mid[j]), NEEDLES if k % 3 else NEEDLES_B)
        B.f(ring[::-1], DARK)
    return B.finish(name)

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def place(o, x, name):
    r = item(name, x); o.location.x = x; parent_keep(o, r); return o

TREES = [
    ('Tree_pine1', lambda n: pine(n, 11, 3.9, 1.45, 9, 10, droop=.62)),
    ('Tree_pine2', lambda n: pine(n, 23, 5.2, 1.15, 12, 9, droop=.58, lean=(.012, -.01))),
    ('Tree_pine3', lambda n: pine(n, 37, 3.4, 1.7, 8, 11, droop=.72, snow=1.15, trunk_r=.17)),
    ('Tree_pine4', lambda n: pine(n, 41, 4.6, 1.35, 10, 9, droop=.66, bare=.12, gaps=.35, lean=(.03, .015), snow=.85, top_tilt=(.12, -.05))),
    # the yard pines you fell for firewood: the keeper has trimmed their lower boughs, so the trunk shows where the axe bites
    ('Tree_yard1', lambda n: pine(n, 71, 4.0, 1.4, 8, 10, droop=.5, bare=.2)),
    ('Tree_yard2', lambda n: pine(n, 83, 3.6, 1.55, 7, 10, droop=.55, bare=.22, snow=1.1, lean=(-.015, .01))),
    ('Tree_young', lambda n: pine(n, 53, 1.6, .7, 5, 7, droop=.45, trunk_r=.06, young=True, snow=.8)),
    ('Tree_far',   lambda n: far_pine(n, 61)),
]
for i, (name, make) in enumerate(TREES):
    o = make(name + 'Mesh'); place(o, i * 4.0, name)
    print(name, len(o.data.polygons), 'faces')

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 1400; sc.render.resolution_y = 560
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.10, 0.12, 0.18)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 35
    cam.location = (10, -19, 3.2); cam.rotation_euler = (Vector((10, 0, 2.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'trees_all.png'); bpy.ops.render.render(write_still=True)
    sc.render.resolution_x = 700; sc.render.resolution_y = 700; cam.data.lens = 50
    cam.location = (0 + 1.6, -2.6, 2.6); cam.rotation_euler = (Vector((0, 0, 2.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'trees_close.png'); bpy.ops.render.render(write_still=True)

for rt in roots: rt.location = (0, 0, 0)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'trees.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('trees: %d' % len(roots))
