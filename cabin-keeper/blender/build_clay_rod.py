"""
Grandma Ada's fishing rod in clay (Christian, 2026-12-24): chunky and hand-pressed like the townsfolk, with a reel that turns and a shaft that bends.

  blender.exe -b --factory-startup --python build_clay_rod.py [-- --out <dir>]

Writes clay_rod.glb (default godot/assets/models): `Item_rod`, its grip at the origin, the rod along +Z, the reel on the +Y side (it hangs
below the rod when you fish) and the crank on -X, the left hand's. rod_anim.gd moves it:
  RodCork, RodReel   the grip; the seat with the reel's fixed back. Hands seats the right mitten on RodCork, toward RodBlank.
  ReelSpin           the spool, its front plate and the crank, its origin on the axle: it turns round X. `ReelKnob` (its child) is the knob's middle.
  RodBlank, RodLine  the shaft with its guides, and the line strung through them. Shape keys `Bend` (toward the reel) and `Side` (+X).
  RodTip             where the cast line starts; RodTipBend and RodTipSide are where it is with either shape key at 1.
"""
import bmesh, bpy, math, os, sys
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
CORK, CORK_D, CANE, CANE_D, WALNUT, WALNUT_D = 0xDDB07A, 0x8A5A38, 0xD8A658, 0x9A6630, 0x7C4A2A, 0x4E2C18
SILK, TRIM, BRASS, TEAL, TEAL_D, CREAM, RUBBER = 0x982F2C, 0xEBCB86, 0xCF9C42, 0x2F6E70, 0x1F4C50, 0xEFE3C8, 0x3A2A22

Z0, Z1, JOINT = .30, 1.25, .735               # the shaft's foot, its tip, the ferrule
GUIDES = [(.47, .0185), (.655, .0155), (.835, .013), (1.0, .011), (1.14, .0095)]   # height, ring radius
REEL = Vector((0, .094, .256))
ARM = Vector((0, .031, .029))                 # hub to knob, across the axle
KNOB_X = -.056                                # the knob's middle, out from the reel's
BEND, BEND_FROM = 1.3, .36                    # rad the tip has turned at 1, and where the shaft starts to give
def blank_r(z): return .0150 - (z - Z0) / (Z1 - Z0) * .0085
def lift(z, r): return blank_r(z) + r + .004   # a guide's middle, off the shaft's


def cork(c):
    def g(z): t = (z + .03) / .23; return .0245 + .0045 * math.sin(pi * min(1, max(0, t) * 1.1)) + .0035 * max(0, (t - .82) / .18) ** 2
    c.lathe([(0, -.070), (.017, -.069), (.024, -.062), (.0265, -.050), (.0255, -.038), (0, -.036)], RUBBER, r=.0025)
    c.torus((0, 0, -.034), .0225, .0045, BRASS)
    n = 9; h = .226 / n
    for i in range(n):
        a = -.030 + i * h; m = a + h / 2; dark = i in (1, n - 2)
        c.lathe([(0, a + .0022), (g(a) - .0035, a + .0022), (g(m) - .0012, m), (g(a + h) - .0035, a + h - .0022), (0, a + h - .0022)],
                CORK_D if dark else lumpy(CORK, 0xA8743F, .75, 330), r=.0025, k=.0012)
def shaft(c):
    def cane(x, y, z):   # honey cane: long soft grain and a darker knuckle here and there
        t = np.arctan2(y, x); k = sum(bump(z, q, .007) for q in (.405, .56, .69, .785, .92, 1.075, 1.19))
        return mix(paint(len(x), CANE), CANE_D, .28 * ss(np.sin(t * 5 + 2.2 * np.sin(z * 17)), .1, 1) + .55 * k)
    def body(x, y, z):
        r = .0150 - (z - Z0) / (Z1 - Z0) * .0085; k = sum(bump(z, q, .006) for q in (.405, .56, .69, .785, .92, 1.075, 1.19))
        return smax(np.hypot(x, y) - r - .0011 * k, np.abs(z - (Z0 + Z1) / 2) - (Z1 - Z0) / 2, .003)
    c.P(body, cane, (-.018, .018, -.018, .018, Z0, Z1), .0015)
    c.lathe([(0, .296), (.0185, .296), (.0205, .303), (.0175, .312), (.0150, .322), (0, .322)], BRASS, r=.002)   # the winding check
    def wrap(z, half):   # silk wound round it, a gold thread at each end
        r = blank_r(z)
        for i in range(max(2, round(half / .0026))):
            n = max(2, round(half / .0026)); c.torus((0, 0, z - half + (i + .5) * 2 * half / n), r + .0004, .0023, SILK, k=.0010)
        for s in (-1, 1): c.torus((0, 0, z + s * (half + .0014)), r + .0002, .0019, TRIM, k=.0008)
    wrap(.338, .009); wrap(.372, .005)
    c.lathe([(0, JOINT - .030), (blank_r(JOINT) + .0022, JOINT - .029), (blank_r(JOINT) + .0022, JOINT - .006), (blank_r(JOINT) + .0042, JOINT - .004), (blank_r(JOINT) + .0042, JOINT + .004), (blank_r(JOINT) + .0016, JOINT + .006), (blank_r(JOINT) + .0014, JOINT + .024), (0, JOINT + .025)], BRASS, r=.0012)
    for z, r in GUIDES:
        y, w = lift(z, r), .0021 + r * .055
        c.torus((0, y, z), r, w, BRASS, k=.001)
        c.ball((0, blank_r(z) + .001, z), (.0034, .0052, .014), BRASS, k=.003)   # (fills the pocket between the feet, which baked black)
        for s in (-1, 1):
            c.rod((0, blank_r(z) - .001, z + s * .021), (0, y - r * .62, z + s * .001), .0024, BRASS, k=.002)
            wrap(z + s * .021, .0065)
    c.torus((0, blank_r(Z1) + .006, Z1 - .004), .0068, .0026, BRASS, k=.0015)   # the tip ring
    c.lathe([(0, Z1 - .024), (.0082, Z1 - .024), (.0082, Z1 - .004), (.0060, Z1 + .001), (0, Z1 + .001)], BRASS, r=.0014); wrap(Z1 - .040, .009)
def frame(c):   # the walnut seat between two brass hoods, the foot, and the back plate the spool turns against
    c.lathe([(0, .206), (.0200, .206), (.0225, .225), (.0215, .252), (.0220, .280), (.0190, .298), (0, .298)], grain(WALNUT, WALNUT_D, 2, 420, .7), r=.0015)
    for a, b in ((.198, .222), (.278, .300)):
        c.lathe([(0, a), (.0235, a), (.0255, a + .004), (.0245, (a + b) / 2), (.0255, b - .004), (.0225, b), (0, b)], BRASS, r=.002)
    x, y, z = REEL
    c.rod((0, .021, z - .036), (0, .021, z + .036), .0085, BRASS, k=.005)
    c.box((0, .036, z - .013), (.017, .034, .026), BRASS, .005, k=.006)
    c.box((.013, .046, z - .014), (.032, .012, .028), BRASS, .005, k=.005)
    with c.at((REEL.x + .021, y, z), ay=90):
        c.lathe([(0, .001), (.053, .001), (.056, .004), (.053, .008), (0, .010)], TEAL, r=.002)
        c.torus((0, 0, .0045), .0555, .0042, BRASS)
        c.torus((0, 0, .0095), .030, .0022, TEAL_D, k=.002)
        c.ball((0, 0, .010), (.013, .013, .006), BRASS)
        for i in range(6): a = i * tau / 6; c.ball((.043 * math.cos(a), .043 * math.sin(a), .0095), (.0042, .0042, .0028), BRASS, k=.001)
def spin(c):   # built round the axle, x along it
    def drum(x, y, z): return smax(np.hypot(y, z) - .0425 - .0011 * np.sin(x / .0052 * tau), np.abs(x) - .0165, .002)
    c.P(drum, lambda x, y, z: mix(paint(len(x), CREAM), 0xB89A68, .75 * ss(-np.sin(x / .0052 * tau + .25 * np.sin(np.arctan2(y, z) * 3)), -.1, 1)), (-.0165, .0165, -.045, .045, -.045, .045), .001)
    def plate(x, y, z):
        q = np.hypot(y, z); t = (np.arctan2(z, y) + pi / 7) % (tau / 7) - pi / 7   # seven holes pressed through it
        return smax(smax(q - .0525, np.abs(x + .0205) - .0042, .003), .0068 - np.hypot(q * np.cos(t) - .0335, q * np.sin(t)), .003)
    c.P(plate, lumpy(TEAL, TEAL_D, .35, 90), (-.025, -.016, -.053, .053, -.053, .053), .0015)
    c.torus((-.0205, 0, 0), .0525, .0044, BRASS, axis=0)
    c.ball((-.026, 0, 0), (.0085, .0145, .0145), BRASS)
    k = Vector((-.032, ARM.y, ARM.z)); b = -ARM * .62
    c.line([(-.032, b.y, b.z), (-.0345, 0, 0), tuple(k)], .0058, BRASS, n=4)
    c.ball((-.032, b.y, b.z), (.0062, .0095, .0095), BRASS)
    with c.at((k.x, k.y, k.z), ay=-90):   # z now runs out along -X
        c.lathe([(0, 0), (.0072, 0), (.0066, .007), (.0095, .014), (.0125, .026), (.0128, .034), (.0095, .043), (0, .045)], SILK, r=.0015)
        c.torus((0, 0, .0065), .0072, .0020, TRIM, k=.001); c.ball((0, 0, .0455), (.0048, .0048, .0026), BRASS, k=.001)


def bent(p, side):   # where a point of the shaft goes with the shape key at 1: a bend that grows toward the tip, the length kept
    if p.z <= BEND_FROM: return p.copy()
    n = 60; L = p.z - BEND_FROM; full = Z1 - BEND_FROM; o = z = 0.0
    for i in range(n): t = BEND * ((i + .5) / n * L / full) ** 1.5; o += math.sin(t) * L / n; z += math.cos(t) * L / n
    t = BEND * (L / full) ** 1.5
    if side: return Vector((o + p.x * math.cos(t), p.y, BEND_FROM + z - p.x * math.sin(t)))
    return Vector((p.x, o + p.y * math.cos(t), BEND_FROM + z - p.y * math.sin(t)))
def keys(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data)   # rows of points up the shaft, or the thinned clay would bend in flats
    z = BEND_FROM
    while z < Z1: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1), dist=1e-5); z += .03
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(ob.data); bm.free()
    ob.shape_key_add(name='Basis')
    for n, s in (('Bend', False), ('Side', True)):
        k = ob.shape_key_add(name=n); k.value = 0
        for v in ob.data.vertices: k.data[v.index].co = bent(v.co, s)
def strung(root):   # the line from the spool through every guide to the tip
    z, r = GUIDES[0]; v = Vector((lift(z, r) - REEL.y, z - REEL.z)); a = math.atan2(v.y, v.x) + math.acos(.0425 / v.length)   # it leaves the spool at a tangent, on the rod's side
    pts = [Vector((0, REEL.y + .0425 * math.cos(a), REEL.z + .0425 * math.sin(a)))] + [Vector((0, lift(z, r), z)) for z, r in GUIDES] + [Vector((0, blank_r(Z1) + .006, Z1 - .002))]
    fine = [a.lerp(b, i / 6) for a, b in zip(pts, pts[1:]) for i in range(6)] + [pts[-1]]
    vs = [p + Vector((math.cos(i * tau / 5), math.sin(i * tau / 5), 0)) * .0011 for p in fine for i in range(5)]
    me = bpy.data.meshes.new('RodLine'); me.from_pydata(vs, [], [(5 * j + i, 5 * j + (i + 1) % 5, 5 * j + 5 + (i + 1) % 5, 5 * j + 5 + i) for j in range(len(fine) - 1) for i in range(5)]); me.shade_smooth(); me.uv_layers.new()   # (Godot wants UVs for its tangents)
    m = bpy.data.materials.new('Line'); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(0xEDE6D6), 1); b.inputs['Roughness'].default_value = .5; me.materials.append(m)
    o = bpy.data.objects.new('RodLine', me); bpy.context.collection.objects.link(o); keys(o); o.parent = root; return pts[-1]


bpy.ops.wm.read_factory_settings(use_empty=True)
his, tris = [], []
for name, f, vox, n in (('RodCork', cork, .0011, 5000), ('RodBlank', shaft, .0011, 15000), ('RodReel', frame, .0011, 7000), ('ReelSpin', spin, .0011, 9000)):
    c = Clay(name, vox, n); f(c); o = sculpt(c); his.append(o); tris.append(n); print('sculpted', name, len(o.data.polygons), flush=True)
low = {o.name: o['low'] for o in his}
los = bake(his, tris, 1024, 'Rod')
def empty(name, at, parent):
    e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = at; e.parent = parent; return e
root = empty('Item_rod', (0, 0, 0), None)
for name, o in los.items():
    for v in o.data.vertices: v.co.z += low[name]   # sculpt() stands a prop on the ground: back to its own origin
    o.name = o.data.name = name; o.parent = root
los['ReelSpin'].location = REEL; empty('ReelKnob', (KNOB_X, ARM.y, ARM.z), los['ReelSpin'])
keys(los['RodBlank']); tip = strung(root)
empty('RodTip', tip, root); empty('RodTipBend', bent(tip, False), root); empty('RodTipSide', bent(tip, True), root)
for o in los.values(): print(o.name, len(o.data.polygons), 'triangles', [round(v, 3) for v in o.dimensions])
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_rod.glb'), export_format='GLB', use_selection=True, export_yup=True, export_morph=True, export_morph_normal=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('ROD OK')
