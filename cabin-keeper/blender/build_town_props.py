"""
What the town's people hold while they're busy (godot/scripts/town_hold.gd), life size.

  blender.exe -b --factory-startup --python build_town_props.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/town_props.glb (default godot/assets/models). Every point below is written in the game's own axes (Y up, Z
away from whoever holds it, X to their left); G() turns it for Blender. Top-level nodes:
  Item_icerod     an ice-fishing rod, its origin in the cork grip, the blank along +Z: reel, guides, the line along them.
                  `Tip` is where the line leaves it; `Float` is the red and white float (the game hangs it on the line)
  Item_knitting   a striped scarf on two needles, its origin between the hands: it hangs, then lies on the lap. Parts: Scarf,
                  NeedleL, NeedleR (the hand that works moves it), Yarn (the ball on the right thigh and the strand up)
  Item_paperbag   a kraft shopping bag hanging from its twisted handles, its origin at their top, wide along Z
"""
import bpy, math, os, random, sys
from mathutils import Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
rnd = random.Random(7)
PI, TAU = math.pi, math.tau
def G(p): return Vector((p[0], -p[2], p[1]))


def mat(name, hexc, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    c = [((hexc >> s) & 255) / 255 for s in (16, 8, 0)]
    c = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c]
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    m.diffuse_color = (*c, 1)
    return m


class Mesh:
    """Parts gathered into one mesh, a surface per material."""
    def __init__(self): self.v, self.f, self.m, self.mats = [], [], [], []
    def add(self, vs, fs, m):
        n = len(self.v); self.v += [G(p) for p in vs]
        if m not in self.mats: self.mats.append(m)
        for f in fs: self.f.append(tuple(n + i for i in f)); self.m.append(self.mats.index(m))
    def tube(self, pts, r, m, seg=8, caps=True):
        """Round along a path; `r` one radius or one per point."""
        pts = [Vector(p) for p in pts]; n = len(pts); vs, fs = [], []
        up = None
        for i, p in enumerate(pts):
            t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
            a = (up - t * up.dot(t)) if up else t.orthogonal()
            a.normalize(); up = a; b = t.cross(a)
            rr = r[i] if isinstance(r, (list, tuple)) else r
            vs += [p + (a * math.cos(k * TAU / seg) + b * math.sin(k * TAU / seg)) * rr for k in range(seg)]
        for i in range(n - 1):
            for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
        if caps: fs += [tuple(range(seg))[::-1], tuple((n - 1) * seg + k for k in range(seg))]
        self.add(vs, fs, m)
    def ring(self, c, axis, R, r, m, seg=20, ring=6, frac=1.0, start=0.0):
        """A torus (or part of one) round `axis`."""
        axis = Vector(axis).normalized(); a = axis.orthogonal().normalized(); b = axis.cross(a); c = Vector(c)
        n = seg if frac >= 1 else seg + 1; vs, fs = [], []
        for i in range(n):
            t = start + i / seg * TAU * frac; d = a * math.cos(t) + b * math.sin(t)
            for k in range(ring):
                q = k / ring * TAU; vs.append(c + d * (R + r * math.cos(q)) + axis * r * math.sin(q))
        for i in range(seg):
            j = (i + 1) % n
            for k in range(ring): fs.append((i * ring + k, j * ring + k, j * ring + (k + 1) % ring, i * ring + (k + 1) % ring))
        self.add(vs, fs, m)
    def ball(self, c, r, m, seg=16, rings=10, sc=(1, 1, 1), part=None):
        """A sphere round Y; `part` (lo, hi): only that share of its height, 0 the bottom."""
        lo, hi = part or (0, 1); vs, fs = [], []
        for i in range(rings + 1):
            a = PI * (lo + (hi - lo) * i / rings)
            for k in range(seg):
                q = k / seg * TAU; vs.append((c[0] + r * sc[0] * math.sin(a) * math.cos(q), c[1] - r * sc[1] * math.cos(a), c[2] + r * sc[2] * math.sin(a) * math.sin(q)))
        for i in range(rings):
            for k in range(seg): fs.append((i * seg + k, (i + 1) * seg + k, (i + 1) * seg + (k + 1) % seg, i * seg + (k + 1) % seg))
        self.add(vs, fs, m)
    def out(self, name, parent, at=(0, 0, 0), smooth=40):
        me = bpy.data.meshes.new(name); me.from_pydata([v - G(at) for v in self.v], [], self.f)
        for m in self.mats: me.materials.append(m)
        for p, i in zip(me.polygons, self.m): p.material_index = i
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.remove_doubles(threshold=1e-6); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth)); o.select_set(False)
        o.parent = parent; o.location = G(at)
        return o


def item(name, parent=None, at=(0, 0, 0)):
    o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o); o.parent = parent; o.location = G(at); return o


# ---------------------------------------------------------------- the ice rod
CORK, CORKD, GRAPH = mat('RodCork', 0xC39A68, .85), mat('RodCorkDark', 0x7E5A38, .85), mat('RodBlank', 0x2F4A44, .35)
STEEL, REEL, WRAP, LINE = mat('RodSteel', 0xB4B8BC, .3, .6), mat('RodReel', 0x33373C, .4, .3), mat('RodWrap', 0xB5432F, .5), mat('RodLine', 0xE6E9EA, .4)
RED, WHITE = mat('FloatRed', 0xC63A2C, .35), mat('FloatWhite', 0xF2EEE4, .4)
rod = item('Item_icerod')
M = Mesh()
def bend(z): return .00, -.030 * max(0, (z - .10) / .54) ** 2.2   # the tip droops a little
def at(z, dy=0.0): return (0, bend(z)[1] + dy, z)
# the grip: turned cork, fuller in the palm, a darker ring at each end, a rubber butt
M.tube([at(z) for z in (-.094, -.090, -.080, -.074)], [.009, .0135, .0145, .013], REEL, 16)
for i in range(7):   # cork discs, each a hair proud of its joints
    z0 = -.074 + i * .022; r = .0118 + .0028 * math.sin(PI * (i + .5) / 7)
    M.tube([at(z0), at(z0 + .0015), at(z0 + .0205), at(z0 + .022)], [r - .0007, r, r, r - .0007], CORKD if i in (0, 6) else CORK, 18)
M.tube([at(z) for z in (.080, .084, .094, .100)], [.0105, .0095, .0062, .0045], REEL, 14)   # the winding check
# the blank, its wraps and guides
zs = [.098 + .542 * i / 16 for i in range(17)]
M.tube([at(z) for z in zs], [.0042 - .0028 * i / 16 for i in range(17)], GRAPH, 10)
GD = [(.205, .0105), (.325, .0080), (.435, .0062), (.535, .0050), (.638, .0040)]
for z, R in GD:
    rr = .0042 - .0028 * (z - .098) / .542
    M.tube([at(z - .010), at(z - .008), at(z + .008), at(z + .010)], [rr, rr + .0012, rr + .0012, rr], WRAP, 10)
    M.ring(at(z, -rr - R - .0016), (0, 0, 1), R, .0011, STEEL, 18, 6)
    for sx in (-1, 1): M.tube([at(z - .006, -rr * .6), (sx * R * .75, bend(z)[1] - rr - R * .6, z)], .0009, STEEL, 5)
# the reel under the grip's front: a foot, a spool of line between two flanges, a crank with a knob
RZ, RY = .060, -.047
M.tube([(0, -.010, RZ - .022), (0, -.0145, RZ - .012), (0, -.0145, RZ + .012), (0, -.010, RZ + .022)], [.002, .0035, .0035, .002], REEL, 8)
M.tube([(0, -.013, RZ), (0, RY + .020, RZ)], [.0042, .0052], REEL, 10)
M.tube([(-.013, RY, RZ), (-.012, RY, RZ), (-.0095, RY, RZ), (-.009, RY, RZ), (.009, RY, RZ), (.0095, RY, RZ), (.012, RY, RZ), (.013, RY, RZ)],
       [.022, .0245, .0245, .0165, .0165, .0245, .0245, .022], REEL, 24)
for i in range(6): M.ring((-.0072 + i * .0029, RY, RZ), (1, 0, 0), .0166, .0015, LINE, 22, 5)
M.tube([(-.013, RY, RZ), (-.019, RY, RZ)], .0042, STEEL, 10)
M.tube([(-.0185, RY - .001, RZ - .004), (-.0195, RY - .016, RZ + .012), (-.0195, RY - .022, RZ + .020)], .0024, STEEL, 8)
M.tube([(-.019, RY - .022, RZ + .020), (-.023, RY - .022, RZ + .020), (-.033, RY - .022, RZ + .020), (-.036, RY - .022, RZ + .020)], [.003, .0058, .0062, .004], CORKD, 12)
# the line from the spool through the guides
M.tube([(0, RY + .0175, RZ + .004)] + [at(z, -(.0042 - .0028 * (z - .098) / .542) - R - .0016 - R * .6) for z, R in GD], .0007, LINE, 4)
M.out('Rod', rod, smooth=35)
TIP = at(.638, -.0014 - .0040 - .0016 - .0030)
item('Tip', rod, TIP)
F = Mesh()
F.ball((0, 0, 0), .017, RED, 18, 7, part=(.5, 1)); F.ball((0, 0, 0), .017, WHITE, 18, 7, part=(0, .5))
F.ring((0, 0, 0), (0, 1, 0), .0171, .0011, REEL, 24, 6)
F.tube([(0, .016, 0), (0, .030, 0), (0, .032, 0)], [.0026, .0022, .001], RED, 8); F.tube([(0, -.016, 0), (0, -.024, 0)], [.0024, .0014], RED, 8)
F.out('Float', rod, at=(0, 0, 0)).location = G((TIP[0], TIP[1] - .12, TIP[2]))

# ---------------------------------------------------------------- the knitting
WOOD, TIPW = mat('NeedleWood', 0xD2AE78, .45), mat('NeedleKnob', 0xA8483A, .5)
WA, WB, WC = mat('WoolTeal', 0x5C8A8C, 1.0), mat('WoolCream', 0xEFE4CE, 1.0), mat('WoolRust', 0xC06A44, 1.0)
kn = item('Item_knitting')
def needle(name, a, b):
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); N = Mesh()
    N.tube([a, b - d * .016, b - d * .006, b], [.0038, .0038, .0024, .0006], WOOD, 12)
    N.ball(a - d * .003, .0078, TIPW, 14, 9)
    return N.out(name, kn, at=tuple(a))
LA, LB = Vector((.172, -.006, -.030)), Vector((-.066, .010, .016))      # from the left hand's end to its point
needle('NeedleL', LA, LB)
needle('NeedleR', (-.172, -.004, -.030), (.052, .0235, .020))
# the scarf: stocking stitch, columns of Vs, hung from the left needle, then along the lap
COLS, ROWS, W = 9, 30, .118
PATH = [(0, .000), (-.04, .006), (-.08, .012), (-.118, .022), (-.146, .038), (-.166, .060), (-.175, .088), (-.176, .112), (-.180, .136), (-.194, .156), (-.218, .166), (-.246, .168)]
def along(u):
    """Catmull-Rom down PATH: (y, z) and the outward normal."""
    f = u * (len(PATH) - 1); i = min(int(f), len(PATH) - 2); t = f - i
    P = [Vector(PATH[max(0, min(len(PATH) - 1, i + k))]) for k in (-1, 0, 1, 2)]
    q = .5 * (2 * P[1] + (P[2] - P[0]) * t + (2 * P[0] - 5 * P[1] + 4 * P[2] - P[3]) * t * t + (3 * P[1] - P[0] - 3 * P[2] + P[3]) * t ** 3)
    d = .5 * ((P[2] - P[0]) + 2 * (2 * P[0] - 5 * P[1] + 4 * P[2] - P[3]) * t + 3 * (3 * P[1] - P[0] - 3 * P[2] + P[3]) * t * t)
    d.normalize(); return q, Vector((d.y, -d.x))
NX, NR = COLS * 6, ROWS * 4
S = Mesh(); vs, base = [], []
for side in (1, -1):
    for r in range(NR + 1):
        u = r / NR; q, nn = along(u)
        for c in range(NX + 1):
            x = c / NX; col = x * COLS; fr = col - math.floor(col) if c < NX else 1.0
            leg = abs(fr - .5) * 2                                           # 0 in a stitch's middle, 1 between two columns
            v_ = math.sin(TAU * (u * ROWS + leg * .55))                      # each stitch a V
            h = .0020 + .0016 * math.sqrt(max(0, 1 - (2 * abs(leg - .5)) ** 2)) + .0009 * v_
            edge = min(1, min(x, 1 - x) * 14, (1 - u) * ROWS * .7 + .25); h *= edge ** .5
            wide = W * (1 + .05 * math.sin(u * 5 + 1) + .03 * noise.noise(Vector((u * 6, side, 0))) * 0)
            wave = .004 * math.sin(x * 7 + u * 9) * min(1, u * 2)                # it doesn't hang dead flat
            top = LA.lerp(LB, ((LA.x - (x - .5) * wide + .006) / (LA.x - LB.x)))  # the first rows follow the needle
            k = max(0, 1 - u * 5)
            y = q.x + nn.x * (h * side + wave) + (top.y - .0055) * k; z = q.y + nn.y * (h * side + wave) + top.z * k
            vs.append(((x - .5) * wide - .006, y, z))
at_ = lambda s, r, c: s * (NR + 1) * (NX + 1) + r * (NX + 1) + c
fs = {WA: [], WB: [], WC: []}
for r in range(NR):
    row = r // 4; m = (WB if 4 <= row % 12 < 6 else WC if row % 12 in (8, 9) else WA)
    for c in range(NX):
        for s in (0, 1): fs[m].append((at_(s, r, c), at_(s, r, c + 1), at_(s, r + 1, c + 1), at_(s, r + 1, c)))
    for c in (0, NX): fs[m].append((at_(0, r, c), at_(1, r, c), at_(1, r + 1, c), at_(0, r + 1, c)))
fs[WC] += [(at_(0, NR, c), at_(0, NR, c + 1), at_(1, NR, c + 1), at_(1, NR, c)) for c in range(NX)]
for m, f in fs.items():
    use = sorted({i for q in f for i in q}); ix = {i: k for k, i in enumerate(use)}
    S.add([vs[i] for i in use], [tuple(ix[i] for i in q) for q in f], m)
for c in range(COLS):   # the live stitches on the needle
    x = ((c + .5) / COLS - .5) * W - .006; p = LA.lerp(LB, (LA.x - x) / (LA.x - LB.x))
    S.ring(p, LB - LA, .0052, .0017, WA, 14, 6)
for c in range(COLS):   # a fringe at the cast-on end
    x = ((c + .5) / COLS - .5) * W - .006; y, z = PATH[-1]
    S.tube([(x, y + .002, z - .001), (x + rnd.uniform(-.002, .002), y - .014, z + .003), (x + rnd.uniform(-.004, .004), y - .030, z + .003)], [.0019, .0022, .0012], WB, 6)
S.out('Scarf', kn, smooth=60)
# the ball on the right thigh, wound in skeins, and the strand up to the right needle's point
Y = Mesh(); BC = Vector((-.104, -.146, .050)); R = .034
Y.ball(BC, R - .0022, WA, 20, 12)
for g in range(5):
    ax = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized(); sd = ax.orthogonal().normalized()
    for k in range(-4, 5):
        o = k * .0044; Y.ring(BC + ax * o + sd * .0006 * g, ax, math.sqrt(R * R - o * o) - .0022 + .0005 * (g % 3), .0023, WA, 30, 5)
st = [BC + Vector((.020, .024, .012)), BC + Vector((.040, .036, .030)), Vector((-.046, -.085, .062)), Vector((-.026, -.035, .052)), Vector((-.002, .006, .036)), Vector((.018, .0235, .021))]
pts = []
for i in range(len(st) - 1):
    P = [st[max(0, min(len(st) - 1, i + k))] for k in (-1, 0, 1, 2)]
    for j in range(5):
        t = j / 5; pts.append(.5 * (2 * P[1] + (P[2] - P[0]) * t + (2 * P[0] - 5 * P[1] + 4 * P[2] - P[3]) * t * t + (3 * P[1] - P[0] - 3 * P[2] + P[3]) * t ** 3))
Y.tube(pts + [st[-1]], .0016, WA, 6)
Y.out('Yarn', kn, smooth=60)

# ---------------------------------------------------------------- the shopping bag
KRAFT, KRAFTD, TWIST, TISSUE = mat('BagKraft', 0xB98D5E, .9), mat('BagKraftDark', 0x94693F, .9), mat('BagHandle', 0xA97B4C, .9), mat('BagTissue', 0xF3ECDD, .85)
bag = item('Item_paperbag')
B = Mesh(); TOP, BOT = -.088, -.325; HW, HD = .094, .050   # half width along Z, half depth along X
def outline(v, off=0.0):
    """The bag's section at height v (0 the bottom, 1 the rim): a square bottom, gussets pinched in toward the top."""
    g = .020 * v ** 1.4; puff = .0045 * math.sin(PI * min(1, v * 1.1)); n = 8; P = []
    hw, hd = HW - .004 * v - off, HD - .003 * v - off
    for k in range(n): P.append((hd + puff * math.sin(PI * k / n), -hw + 2 * hw * k / n))
    for k in range(n): t = k / n; P.append((hd - 2 * hd * t, hw - g * (1 - abs(2 * t - 1))))
    for k in range(n): P.append((-hd - puff * math.sin(PI * k / n), hw - 2 * hw * k / n))
    for k in range(n): t = k / n; P.append((-hd + 2 * hd * t, -hw + g * (1 - abs(2 * t - 1))))
    return P
def skin(levels, m):
    vs, fs = [], []; n = 32
    for v, off in levels:
        for k, (x, z) in enumerate(outline(v, off)):
            y = BOT + (TOP - BOT) * v
            w = .0016 * noise.noise(Vector((x * 38, y * 30, z * 38))) * math.sin(PI * min(1, v * 4)) if v < .93 else 0   # soft creases, none at the rim
            vs.append((x + math.copysign(w, x), y, z + w))
    for i in range(len(levels) - 1):
        for k in range(n): fs.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k))
    return vs, fs
vs, fs = skin([(0, .003), (.012, 0)] + [(.012 + .878 * i / 14, 0) for i in range(1, 15)], KRAFT)
B.add(vs, fs + [tuple(range(32))], KRAFT)
vs, fs = skin([(.885, -.0002), (.89, -.0016), (.995, -.0016), (1.0, -.0006), (.995, .0012), (.80, .0014)], KRAFTD)   # the rim, folded down outside and inside
B.add(vs, fs, KRAFTD)
# tissue paper out of the top, crumpled into points
n, mz = 10, 16; vs, fs = [], []
for i in range(n + 1):
    for j in range(mz + 1):
        a, b = i / n * 2 - 1, j / mz * 2 - 1; e = max(abs(a), abs(b)); ins = 1 - e
        pk = noise.noise(Vector((a * 1.5 + 4, b * 3.0, 1.7))) + .35 * noise.noise(Vector((a * 3.1, b * 6.2, 5.2)))
        y = TOP - .016 + min(1, ins * 2.6) ** .7 * (.026 + .026 * pk)
        vs.append((a * (HD - .006), y, b * (HW - .010 - .016 * (1 - abs(a)) * (e == abs(b)))))
for i in range(n):
    for j in range(mz): q = (i * (mz + 1) + j, i * (mz + 1) + j + 1, (i + 1) * (mz + 1) + j + 1, (i + 1) * (mz + 1) + j); fs += [q[:3], (q[0], q[2], q[3])]
T = Mesh(); T.add(vs, fs, TISSUE); T.out('Tissue', bag, smooth=18)
# two twisted paper handles, glued inside the rim on a patch, drawn together in the hand
for sx in (-1, 1):
    path = []
    for i in range(33):
        t = i / 32; a = PI * t; z = -.040 * math.cos(a) * (1 - .35 * math.sin(a)); up = math.sin(a) ** .62
        path.append(Vector((sx * ((HD - .0085) * (1 - up) + .0032 * up), TOP - .030 + (.114) * up, z)))
    for tw in (0, PI):
        pp = []
        for i, p in enumerate(path):
            t = (path[min(32, i + 1)] - path[max(0, i - 1)]).normalized(); a = Vector((1, 0, 0)); a = (a - t * a.dot(t)).normalized(); b = t.cross(a)
            q = tw + i * .95; pp.append(p + (a * math.cos(q) + b * math.sin(q)) * .0015)
        B.tube(pp, .0018, TWIST, 6)
B.out('Bag', bag, smooth=28)

roots = [rod, kn, bag]
for r in roots: print('PROP', r.name, [round(sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in r.children if o.type == 'MESH'])
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True); sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 640; sc.world = bpy.data.worlds.new('W'); sc.world.color = (.16, .13, .12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 60; cam.data.clip_start = .01
    for r, nm, eye, tg in [(rod, 'rod', (-.55, .25, -.25), (0, -.03, .28)), (rod, 'rod_reel', (-.18, .06, -.06), (0, -.02, .04)), (kn, 'knit_front', (.12, .18, .55), (0, -.08, .04)),
                           (kn, 'knit_her', (-.04, .36, -.30), (0, -.06, .05)), (bag, 'bag', (.55, .12, .45), (0, -.2, 0)), (bag, 'bag_top', (.25, .25, .25), (0, -.1, 0))]:
        for o in roots:
            for c in o.children: c.hide_render = o is not r
        cam.location = G(eye); cam.rotation_euler = (G(tg) - G(eye)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, nm + '.png'); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'town_props.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('TOWN_PROPS_OK', len(roots))
