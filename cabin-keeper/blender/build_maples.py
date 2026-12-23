"""
Maplewood's maples in clay (2.0 only; Christian, 2026-12-22: "remodel the maplewood trees, every variant including the big one"): a hand-rolled trunk
with a flared foot and burls, forking limbs, and a crown of thick clay maple leaves laid like shingles over plump clumps, snow pillows on the clumps.

  blender.exe -b --factory-startup --python build_maples.py -- <out_dir> [--preview <file prefix>]

Writes road_maples.glb (godot/assets/models). Each tree is an empty with one mesh, <name>Mesh, its origin at the foot of the trunk; colours are in the
"Color" vertex colour. Materials: Bark, MapleLeaves, TreeSnow (Pines.maple_leaves lights the leaves). MapleLitter_1..3 are the fallen leaves
maple_litter.gd strews on the snow.

  Maple_1      a tall red maple (about 7.4 m)
  Maple_2      an orange one, broader (about 7 m)
  Maple_3      red, orange and gold mixed, a little smaller (about 6.4 m)
  Maple_grand  the old giant on the cul-de-sac's island (about 13.5 m), seven limbs from a root-flared trunk
"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_shop import *
ARGS = sys.argv[sys.argv.index('--') + 1:]; DST = ARGS[0]; PREV = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)
PAL = {'red': (0xC4261C, 0xDC3A26, 0xA31C17, 0xE0552A), 'orange': (0xEE7428, 0xF08E34, 0xE05A22, 0xF4A040), 'mixed': (0xC9301F, 0xEE7428, 0xF08E34, 0xF2B347, 0xB3221A)}
DEEP = {'red': 0x96201A, 'orange': 0xC05A20, 'mixed': 0xAE3A1E}
# one leaf: five pointed lobes and a stalk, thick in the middle like a pressed pat of clay; its stalk end on 0, lying in x-y, its face up
OUTL = [(0, .02), (.13, .10), (.36, .04), (.30, .22), (.50, .40), (.27, .46), (.26, .66), (.12, .62), (0, .98), (-.12, .62), (-.26, .66), (-.27, .46), (-.50, .40), (-.30, .22), (-.36, .04), (-.13, .10)]
def leaf_mesh(fold=.10, thick=.05):
    n = len(OUTL); mid = [(0, .36, thick + .05)]; rim = [(x, y, -fold * abs(x) * 1.6 - .12 * max(y - .6, 0)) for x, y in OUTL]
    V = mid + rim; F = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]; return np.array(V), F
LV, LF = leaf_mesh()

class Tree:
    def __init__(s): s.V, s.F, s.C, s.M, s.n = [], [], [], [], 0
    def add(s, V, F, C, m): V = np.asarray(V, float); s.V.append(V); s.F += [tuple(s.n + i for i in f) for f in F]; s.C.append(np.asarray(C, float)); s.M += [m] * len(F); s.n += len(V)
    def out(s, name):
        o = mesh_of(name, np.concatenate(s.V), s.F); me = o.data; a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); c = np.ones((s.n, 4), np.float32); c[:, :3] = np.concatenate(s.C); a.data.foreach_set('color', c.ravel())
        for m in MATS: me.materials.append(m)
        me.polygons.foreach_set('material_index', s.M); o.data.shade_smooth(); return o
def cmat(name, rough):
    m, b = principled(name, 0xFFFFFF, rough); v = m.node_tree.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Color'; m.node_tree.links.new(v.outputs['Color'], b.inputs['Base Color']); return m
MATS = [cmat('Bark', .85), cmat('MapleLeaves', .72), cmat('TreeSnow', .8)]
def dense(o, S, low, tris):   # a sculpted part, thinned, as arrays in metres with its colours
    cut_ = o.modifiers.new('d', 'DECIMATE'); cut_.ratio = min(1, tris / 2 / len(o.data.polygons)); cut_.use_collapse_triangulate = True; only(o); bpy.ops.object.modifier_apply(modifier='d')
    me = o.data; v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) * S; v[:, 2] += low; c = np.empty(len(me.vertices) * 4); me.color_attributes['Col'].data.foreach_get('color', c); F = [tuple(p.vertices) for p in me.polygons]; bpy.data.objects.remove(o); return v, F, c.reshape(-1, 4)[:, :3]
def bark(x, y, z): return mix(mix(paint(len(x), 0x6A5748), 0x3E3128, .75 * ss(np.sin(np.arctan2(y, x) * 9 + 2.2 * np.sin(z * 2.1) + x * 3), -.1, .9)), 0x8A7868, .4 * ss(noise(x, y, z, 6), .2, .9))

def maple(name, seed, H, spread, pal, limbs, leaves, size, girth, clumps, trunk_h=.27, roots=0, btris=2600):
    rnd = random.Random(seed); T = Tree(); S = H / 3.2; c = Big(name, S, .0062, btris); fh = H * trunk_h; r0 = .034 * H * girth; ends = []
    L = [(0, 0, -.25), (.02 * H * .3, 0, fh * .35), (-.015 * H * .3, .01, fh * .7), (0, 0, fh)]
    c.line([tuple(v) for v in L], r0 * 1.12, bark, r0 * .92, k=.06 * S, n=4)
    for i in range(roots or 5):   # the flared foot
        a = i / (roots or 5) * tau + rnd.uniform(-.25, .25); R = r0 * (2.1 if roots else 1.75); c.line([(math.cos(a) * r0 * .3, math.sin(a) * r0 * .3, r0 * 2.0), (math.cos(a) * r0 * 1.0, math.sin(a) * r0 * 1.0, r0 * .7), (math.cos(a) * R, math.sin(a) * R, -.12)], r0 * .5, bark, r0 * .26, k=.09 * S, n=3)
    for _ in range(3): a = rnd.uniform(0, tau); c.ball((math.cos(a) * r0 * .95, math.sin(a) * r0 * .95, fh * rnd.uniform(.35, .85)), r0 * .34, bark, .05 * S)   # burls
    for i in range(limbs):
        a = i / limbs * tau + rnd.uniform(-.2, .2) + seed; out = spread * H * rnd.uniform(.30, .37); up = H * (.50 + .20 * ((i * .618) % 1))
        p = [(0, 0, fh * .93), (math.cos(a) * out * .30, math.sin(a) * out * .30, fh + (up - fh) * .34), (math.cos(a + .12) * out * .68, math.sin(a + .12) * out * .68, fh + (up - fh) * .72), (math.cos(a + .1) * out, math.sin(a + .1) * out, up)]
        c.line(p, r0 * .62, bark, r0 * .24, k=.05 * S, n=4); ends.append(p[3]); q = p[2]
        for g in (-1, 1): e = (q[0] + math.cos(a + g * .95) * out * .5, q[1] + math.sin(a + g * .95) * out * .5, q[2] + H * rnd.uniform(.05, .13)); c.line([q, ((q[0] + e[0]) / 2, (q[1] + e[1]) / 2, q[2] + H * .015), e], r0 * .30, bark, r0 * .14, k=.03 * S, n=3); ends.append(e)
    lead = (rnd.uniform(-.03, .03) * H, rnd.uniform(-.03, .03) * H, H * .74); c.line([(0, 0, fh * .9), (lead[0] * .3, lead[1], H * .5), lead], r0 * .6, bark, r0 * .2, k=.05 * S, n=4); ends.append(lead)
    o = sculpt(c); v, F, C = dense(o, S, o['low'] * S, btris); T.add(v, F, C, 0)
    # the crown: plump clumps over the limbs' ends, the crown's dome filled between them
    CR = H * .60; cen = np.array((0, 0, H * .66)); ax = np.array((spread * H * .50, spread * H * .50, H * .30)); K = [(np.array(e) + (0, 0, H * .02), H * rnd.uniform(.105, .135)) for e in ends]
    while len(K) < clumps:
        d = np.array([rnd.gauss(0, 1) for _ in range(3)]); d /= np.linalg.norm(d)
        if d[2] < -.42: continue
        p = cen + d * ax * rnd.uniform(.45, .84); r = H * rnd.uniform(.095, .145)
        if min(np.linalg.norm(p - q) for q, _ in K) > .062 * H: K.append((p, r))
    core = Big(name + 'Core', S, .010, 1500 if clumps < 40 else 3400)
    for p, r in K: core.P(lambda x, y, z, p=p, r=r: ell(x, y, z, p, (r * .86, r * .86, r * .72)), DEEP[pal], (p[0] - r, p[0] + r, p[1] - r, p[1] + r, p[2] - r, p[2] + r), .05 * S)
    o = sculpt(core); v, F, C = dense(o, S, o['low'] * S, core.tris); shade_ = .55 + .45 * ss(v[:, 2], cen[2] - ax[2], cen[2] + ax[2]); T.add(v, F, C * shade_[:, None], 1)
    # leaves in rows round every clump, tips hanging down and out, each row over the one below; none inside a neighbour
    P = np.array([p for p, _ in K]); Rr = np.array([r for _, r in K]); per = leaves / sum(r * r for r in Rr); got = 0
    for i, (p, r) in enumerate(K):
        n = int(per * r * r * 1.75)
        for j in range(n):
            t = (j + .5) / n; ph = j * 2.39996 + i; cz = 1 - 1.93 * t; sr = math.sqrt(max(0, 1 - cz * cz)); d = np.array((sr * math.cos(ph), sr * math.sin(ph), cz)); q = p + d * (r, r, r * .86) * rnd.uniform(.90, 1.05)
            if any(np.sum(((q - P[m]) / (Rr[m] * .93)) ** 2) < 1 for m in range(len(K)) if m != i): continue
            nn = d * (1, 1, 1.25); nn /= np.linalg.norm(nn); dn = np.array((0, 0, -1.0)) + d * .35 + np.array([rnd.uniform(-.45, .45) for _ in range(3)]); y = dn - nn * dn.dot(nn); y /= max(np.linalg.norm(y), 1e-6); nn = nn + y * -.38; nn /= np.linalg.norm(nn); y = y - nn * y.dot(nn); y /= np.linalg.norm(y); x = np.cross(y, nn)
            z_ = size * rnd.uniform(.78, 1.2); vv = q + (LV[:, :1] * x + (LV[:, 1:2] - .25) * y + LV[:, 2:] * nn) * z_
            h = rgb(rnd.choice(PAL[pal])); k = (.70 + .34 * ss(np.array(q[2]), cen[2] - ax[2], cen[2] + ax[2])) * rnd.uniform(.9, 1.08); cc = np.tile(h * k, (len(LV), 1)); cc[0] = np.minimum(cc[0] * 1.14, 1); cc[1] *= .7; T.add(vv, LF, cc, 1); got += 1
    # snow on the clumps that see the sky
    sn = Big(name + 'Snow', S, .0088, 1500 if clumps < 40 else 3000); k_ = 0
    for i, (p, r) in enumerate(K):
        if any(m != i and P[m][2] > p[2] and math.hypot(*(P[m] - p)[:2]) < Rr[m] * .62 for m in range(len(K))) or (i * 7 + seed) % 5 == 0: continue
        a, b = r * rnd.uniform(.72, .88), r * rnd.uniform(.66, .82); zt = p[2] + r * .80; sn.P(lambda x, y, z, p=p, a=a, b=b, zt=zt, r=r: ell(x, y, z, (p[0], p[1], zt - .16 * r), (a, b, r * .40)) - .10 * r * noise(x, y, z, 4.5 / r), 0xF1F5FA, (p[0] - a * 1.2, p[0] + a * 1.2, p[1] - b * 1.2, p[1] + b * 1.2, zt - r * .7, zt + r * .45), .03 * S); k_ += 1
    if k_: o = sculpt(sn); v, F, C = dense(o, S, o['low'] * S, sn.tris); T.add(v, F, C, 2)
    o = T.out(name + 'Mesh'); print('%-12s %6d triangles, %d leaves, top %.1f m, %.1f m wide' % (name, sum(len(f) - 2 for f in T.F), got, o.dimensions.z, o.dimensions.x), flush=True); return o

KINDS = [('Maple_1', 3, 7.2, .92, 'red', 4, 900, .54, 1.0, 24), ('Maple_2', 17, 6.7, 1.12, 'orange', 5, 880, .54, 1.05, 25), ('Maple_3', 29, 6.1, 1.0, 'mixed', 4, 800, .50, 1.0, 22),
         ('Maple_grand', 41, 12.6, 1.18, 'mixed', 7, 3300, .82, 1.12, 64, .23, 7, 6500)]
roots = []
for K in KINDS:
    if '--only' in ARGS and K[0] not in ARGS[ARGS.index('--only') + 1].split(','): continue
    o = maple(*K); e = bpy.data.objects.new(K[0], None); bpy.context.collection.objects.link(e); o.parent = e; roots += [e, o]
    assert (5 < o.dimensions.z < 9.5 and len(o.data.polygons) < 24000) if K[0] != 'Maple_grand' else (10 < o.dimensions.z < 16 and len(o.data.polygons) < 70000), K[0]
for i, h in enumerate((0xC4261C, 0xEE7428, 0xF0A03A)):   # fallen leaves, lying nearly flat, a little curled
    T = Tree(); v = LV.copy(); v[:, 1] -= .4; v[1:, 2] = .02 + .10 * np.abs(v[1:, 0]) ** 1.5 * (1 + i * .4) + .05 * np.maximum(v[1:, 1], 0); v[0, 2] = .045; c_ = np.tile(rgb(h), (len(v), 1)); c_[0] *= 1.1; c_[1] *= .6; T.add(v, LF, c_, 1)
    o = T.out('MapleLitter_%dMesh' % (i + 1)); e = bpy.data.objects.new('MapleLitter_%d' % (i + 1), None); bpy.context.collection.objects.link(e); o.parent = e; roots += [e, o]
if PREV:
    x = 0
    for e in roots[::2]: e.location.x = x + (5 if 'grand' in e.name else 0); x += 8 if 'grand' not in e.name else 0
    for o in roots[1::2]: o.data.color_attributes['Color'].name = 'Col'
    preview([], [], PREV, {'row': ((8, -17, 3.2), (8.5, 0, 3.6)), 'grand': ((29, -21, 3), (29, 0, 6.2)), 'near': ((-2.5, -5.2, 1.7), (0, 0, 4.4))}); sys.exit()
only(*roots); bpy.ops.export_scene.gltf(filepath=os.path.join(DST, 'road_maples.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('MAPLES_OK')
