"""
The fishing spot behind the cabin: the dock, its lantern, and what lies round the shore.

  blender.exe -b --factory-startup --python build_pond.py -- <out_dir> [--preview <preview_dir>]

Writes pond.glb (then run glb_to_json.js). Every prop is a top-level node built round its own origin, Blender Z up
(+Z is the game's up, -Y the game's +Z).

  Pond_dock2   the dock. Origin at the shore end, centred; it runs out along +Y (the game's -Z) for 1.8 m, deck top at
               0.19 m, 0.95 m wide. Same footprint as the old Pond_dock, so the walking and fishing spots are unchanged.
               "DockLamp" (child empty) marks where the lantern's light goes (at the far right corner, on its pole).
               Lantern glass uses the material "LanternGlass" and the flame "LanternFlame" (the game makes them glow).
  Pond_stone1..3  shore stones half under snow.
  Pond_reedsA / Pond_reedsB  frozen reeds: dry cattails with snow on their heads, broken stems; a short grass tuft.
  Pond_stump   a sawn stump to sit by the brazier, its top cleared where someone sits.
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

M = {k: mat(k, c, r) for k, (c, r) in {
    # weathered, silvering boards: three tones, each with a darker grain streak
    'PlankA': (0x7E5F43, .95), 'PlankB': (0x8C6B4B, .95), 'PlankC': (0x6F5239, .95),
    'GrainA': (0x67492F, .95), 'GrainB': (0x765539, .95), 'GrainC': (0x5A402A, .95), 'PlankEnd': (0x9A7A58, .95),
    'Beam': (0x4E3727, .95), 'BeamDark': (0x3A2819, .95), 'Iron': (0x2B2826, .55), 'Rope': (0xA88C62, .9),
    'Snow': (0xEEF2F8, .9), 'SnowShade': (0xD5DEEB, .9), 'IceFrost': (0xC9DCE8, .35),
    'Rock': (0x7A7F88, .95), 'RockD': (0x5B6069, .95), 'RockL': (0x8E939B, .95),
    'Reed': (0xB39A62, .9), 'ReedD': (0x7E6A42, .9), 'ReedFrost': (0xD9DDD6, .8), 'Cattail': (0x5A3A22, 1.0),
    'Bark': (0x4A3222, .95), 'BarkDark': (0x35241A, .95), 'Heart': (0xB9905F, .9), 'Ring': (0x9C7449, .9),
    'LanternIron': (0x24201D, .5), 'LanternGlass': (0xFFD9A0, .2), 'LanternFlame': (0xFFE6A0, .3),
}.items()}
MLIST = list(M.values()); MI = {k: i for i, k in enumerate(M)}

class Builder:
    """Faces with a material each, made into one flat-shaded object."""
    def __init__(self): self.bm = bmesh.new()
    def v(self, p): return self.bm.verts.new(tuple(p))
    def f(self, vs, m):
        try: face = self.bm.faces.new(vs)
        except ValueError: return None
        face.material_index = MI[m]; return face
    def box(self, c, size, m, rot=0.0, top=None, ends=None, tilt=(0, 0)):
        """An oriented box (yaw rot, small tilt); top/ends override the top and end faces' material."""
        cx, cy, cz = c; sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
        cr, sr = math.cos(rot), math.sin(rot)
        def P(x, y, z):
            z2 = z + x * tilt[0] + y * tilt[1]
            return self.v((cx + x * cr - y * sr, cy + x * sr + y * cr, cz + z2))
        v = [P(x, y, z) for z in (-sz, sz) for y in (-sy, sy) for x in (-sx, sx)]
        self.f((v[2], v[3], v[1], v[0]), m)
        self.f((v[4], v[5], v[7], v[6]), top or m)
        self.f((v[0], v[1], v[5], v[4]), m); self.f((v[3], v[2], v[6], v[7]), m)
        self.f((v[2], v[0], v[4], v[6]), ends or m); self.f((v[1], v[3], v[7], v[5]), ends or m)
    def prism(self, a, b, r, m, sides=7, jit=0.0, rnd=None, cap=None, r1=None):
        """A many-sided post from a to b."""
        a, b = Vector(a), Vector(b); d = (b - a).normalized(); u = d.orthogonal().normalized(); w = d.cross(u)
        rings = []
        for p, rr in ((a, r), (b, r1 if r1 else r)):
            rings.append([self.v(p + (u * math.cos(k / sides * 6.283) + w * math.sin(k / sides * 6.283)) * rr * (1 + ((rnd.random() - .5) * jit if rnd else 0))) for k in range(sides)])
        for k in range(sides):
            j = (k + 1) % sides; self.f((rings[0][k], rings[0][j], rings[1][j], rings[1][k]), m if k % 3 else ('BeamDark' if m == 'Beam' else m))
        self.f(rings[1], cap or m); self.f(rings[0][::-1], m)
        return rings
    def finish(self, name, parent=None):
        # only the materials it uses, so the game gets only the primitives it needs
        used = sorted({f.material_index for f in self.bm.faces}); remap = {old: i for i, old in enumerate(used)}
        for f in self.bm.faces: f.material_index = remap[f.material_index]
        me = bpy.data.meshes.new(name)
        for i in used: me.materials.append(MLIST[i])
        self.bm.to_mesh(me); self.bm.free()
        o = bpy.data.objects.new(name, me); coll().objects.link(o)
        for p in o.data.polygons: p.use_smooth = False
        if parent: parent_keep(o, parent)
        return o

def lump_strip(B, pts, widths, heights, mat_top='Snow', mat_side='SnowShade', side=Vector((1, 0, 0)), drape=0.0, rnd=None):
    """Snow lying along a line: a soft ridge whose width and height follow the lists; zero width leaves a gap."""
    rows = []
    for p, w, h in zip(pts, widths, heights):
        p = Vector(p)
        if w <= 0: rows.append(None); continue
        rows.append([B.v(p - side * w - Vector((0, 0, .004))), B.v(p - side * w * .45 + Vector((0, 0, h * .8))), B.v(p + Vector((0, 0, h))),
                     B.v(p + side * w * .5 + Vector((0, 0, h * .7))), B.v(p + side * (w + drape * .4) - Vector((0, 0, drape)))])
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        if a is None or b is None:
            row, rev = (a, False) if a else (b, True)
            if row is None: continue
            cap = B.v(sum((v.co for v in row), Vector()) / 5 + Vector((0, (.03 if not rev else -.03), -.005)))
            for k in range(4): B.f((row[k], row[k + 1], cap) if not rev else (row[k + 1], row[k], cap), mat_side)
            continue
        for k in range(4): B.f((a[k], b[k], b[k + 1], a[k + 1]), mat_top if k in (1, 2) else mat_side)

def lumpy(name, r, loc, m, squash=1.0, amp=.12, freq=2.0, seed=0.0, sub=2, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object; o.name = name
    for v in o.data.vertices:
        d = v.co.normalized()
        n = noise.noise(d * freq + Vector((seed, seed * 1.3, -seed))) * amp
        v.co = d * r * (1 + n); v.co.x *= scale[0]; v.co.y *= scale[1]; v.co.z *= scale[2] * squash
    o.location = loc; o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = False
    return o

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o

# ================================================================ the dock
X = 0.0; r = item('Pond_dock2', X); rnd = random.Random(5)
B = Builder()
L, TOP, W = 1.8, .19, .95
ROWS = (.02, .9, 1.74)
# posts: driven through the ice, the four corner ones standing proud of the deck
posts = []
for yy in ROWS:
    for s in (-1, 1):
        tall = yy != ROWS[1]
        h = TOP + (.12 if tall else -.03)
        px, py = X + s * .5 + (rnd.random() - .5) * .02, yy + (rnd.random() - .5) * .02
        B.prism((px, py, -.3), (px, py, h), .055, 'Beam', sides=8, jit=.08, rnd=rnd, cap='PlankEnd', r1=.05)
        posts.append((px, py, h, tall))
# headers across the posts, stringers along, and X braces between the rows on each side
for yy in ROWS: B.box((X, yy, .095), (1.08, .085, .07), 'Beam', top='BeamDark')
for s in (-1, 1): B.box((X + s * .36, L / 2, .125), (.075, L + .06, .08), 'Beam', top='BeamDark', ends='PlankEnd')
for s in (-1, 1):
    for a, b in ((ROWS[0], ROWS[1]), (ROWS[1], ROWS[2])):
        for z0, z1 in ((-.05, .07), (.07, -.05)):
            B.prism((X + s * .53, a + .04, z0), (X + s * .53, b - .04, z1), .016, 'BeamDark', sides=5)
# the deck: 11 boards with gaps, uneven ends, a little cupped and twisted, each with a darker grain streak; nails over the stringers
STEP = .162; n = int((L + .02) / STEP)
plank_ends = []
for i in range(n):
    yy = .06 + i * STEP; tone = 'ABC'[(i * 2 + (i // 3)) % 3]
    w = .145 + (rnd.random() - .5) * .012
    x0 = -W / 2 - .01 + (rnd.random() - .5) * .05; x1 = W / 2 + .01 + (rnd.random() - .5) * .05
    tw = (rnd.random() - .5) * .012                           # a slight twist along the board
    zc = TOP - .02 + (rnd.random() - .5) * .006
    # the board in four slices across its width (so the grain streak and the cupping can show) and five along it
    xs = [x0 + (x1 - x0) * k / 5 for k in range(6)]; ys = [-w / 2, -w / 4, w / 6, w / 2]
    g = rnd.randrange(3)                                       # which slice carries the grain streak
    top = [[B.v((X + x, yy + y, zc + .02 + (abs(y) / (w / 2)) ** 2 * .004 + y * tw * (x / .5))) for y in ys] for x in xs]
    for a in range(5):
        for b in range(3):
            B.f((top[a][b], top[a + 1][b], top[a + 1][b + 1], top[a][b + 1]), ('Grain' if b == g else 'Plank') + tone)
    # sides and ends
    sideL = [top[a][0] for a in range(6)]; sideR = [top[a][3] for a in range(6)]
    bL = [B.v((X + x, yy + ys[0], zc - .02)) for x in xs]; bR = [B.v((X + x, yy + ys[-1], zc - .02)) for x in xs]
    for a in range(5):
        B.f((bL[a], bL[a + 1], sideL[a + 1], sideL[a]), 'Grain' + tone)
        B.f((sideR[a], sideR[a + 1], bR[a + 1], bR[a]), 'Grain' + tone)
        B.f((bL[a + 1], bL[a], bR[a], bR[a + 1]), 'Grain' + tone)
    B.f([bR[0], top[0][3], top[0][2], top[0][1], top[0][0], bL[0]], 'PlankEnd')
    B.f([bL[5], top[5][0], top[5][1], top[5][2], top[5][3], bR[5]], 'PlankEnd')
    for s in (-1, 1):
        for d in (-.04, .04):
            B.box((X + s * .36 + (rnd.random() - .5) * .01, yy + d, zc + .022), (.012, .012, .006), 'Iron')
    plank_ends.append((yy, x0, x1, zc + .02))
# a cleat and a coil of rope near the end
B.box((X + .3, L - .1, TOP + .012), (.12, .03, .025), 'Iron')
dock = B.finish('DockBody', r)
put(torus('DockRope', .06, .012, (X + .28, L - .28, TOP + .012), M['Rope'], seg=18, ring=5), r)
put(torus('DockRope2', .045, .011, (X + .29, L - .29, TOP + .032), M['Rope'], seg=16, ring=5), r)

# snow: drifted along both edges and into the corners, round the posts and on their tops; the middle of the boards is
# trodden clear (and swept by the wind), so the wood always shows
S = Builder(); srnd = random.Random(9)
for s in (-1, 1):
    pts, ws, hs = [], [], []
    K = 26
    for k in range(K + 1):
        yy = -.02 + (L + .02) * k / K
        e = min([e for e in plank_ends if abs(e[0] - yy) < .09] or [plank_ends[0]], key=lambda e: abs(e[0] - yy))
        edge = e[2] if s > 0 else e[1]
        nse = noise.noise(Vector((yy * 4.1, s * 3.3, .5)))
        near_post = min(abs(yy - p) for p in (ROWS[0], ROWS[2]))
        w = .04 + .035 * nse + (.04 if near_post < .12 else 0)
        h = .014 + .012 * nse + (.016 if near_post < .12 else 0)
        if nse < -.12 and near_post > .16: w = 0                      # a gap where the wind scoured it
        pts.append((X + edge - s * w * .7, yy, TOP + .003)); ws.append(w); hs.append(h)
    lump_strip(S, pts, ws, hs, side=Vector((s, 0, 0)), drape=.035)
snow = S.finish('DockSnow', r)
for (px, py, h, tall) in posts:
    if tall: put(lumpy('DockPostSnow', .066, (px, py, h + .012), M['Snow'], squash=.42, amp=.18, seed=px * 3 + py), r)
    put(lumpy('DockIceCollar', .1, (px, py, .015), M['IceFrost'], squash=.25, amp=.25, freq=2.6, seed=px + py * 2), r)
# snow banked into the corners at the shore end, where the dock meets the bank
for s in (-1, 1):
    put(lumpy('DockCornerSnow', .085, (X + s * .43, .05, TOP + .0), M['Snow'], squash=.3, amp=.2, seed=s * 4.2, scale=(1.2, 1, 1)), r)

# the lantern: a crooked pole on the far right corner post, an arm, and a little iron lantern hanging from a hook
lp = Builder(); px, py = X + .5, ROWS[2] + .0
lp.prism((px + .045, py, TOP - .1), (px + .055, py + .01, 1.35), .022, 'Beam', sides=6, r1=.018)
lp.prism((px + .055, py + .01, 1.3), (px - .2, py + .06, 1.36), .016, 'Beam', sides=6)
lp.prism((px + .05, py, .45), (px + .055, py, .52), .03, 'Rope', sides=7)           # lashed to the post
lp.prism((px + .05, py, .62), (px + .055, py, .68), .03, 'Rope', sides=7)
lp.finish('LampPole', r)
hx, hy, hz = px - .17, py + .055, 1.34
lan = Builder()
lan.prism((hx, hy, hz), (hx, hy, hz - .07), .003, 'LanternIron', sides=4)                       # the hook
cz = hz - .17
lan.prism((hx, hy, cz - .07), (hx, hy, cz - .055), .05, 'LanternIron', sides=8)                 # base
lan.prism((hx, hy, cz - .055), (hx, hy, cz + .055), .038, 'LanternGlass', sides=8)              # glass
lan.prism((hx, hy, cz + .055), (hx, hy, cz + .075), .05, 'LanternIron', sides=8, r1=.03)        # cap
lan.prism((hx, hy, cz + .075), (hx, hy, cz + .1), .012, 'LanternIron', sides=6)
for k in range(4):                                                                               # the frame
    a = k * 1.5708 + .39
    lan.prism((hx + math.cos(a) * .043, hy + math.sin(a) * .043, cz - .055), (hx + math.cos(a) * .043, hy + math.sin(a) * .043, cz + .055), .005, 'LanternIron', sides=4)
lan.prism((hx, hy, cz - .04), (hx, hy, cz + .0), .008, 'LanternFlame', sides=5, r1=.002)
lan.finish('DockLantern', r)
empty('DockLamp', (hx, hy, cz), r)
put(lumpy('LampSnow', .04, (hx, hy, cz + .085), M['Snow'], squash=.4, amp=.15, seed=2), r)

# ================================================================ shore stones, half under snow
def stone(name, x, seed, size):
    rt = item(name, x); sr = random.Random(seed)
    rk = blob('StoneBody', [{'co': (x, 0, .05), 'r': .2, 'size': size}, {'co': (x + .09 * size[0], .04, .08), 'r': .11},
                            {'co': (x - .08 * size[0], -.05, .03), 'r': .12}], M['Rock'], res=.035, ratio=.3)
    paint(rk, [(M['RockD'], lambda c, n: c.z < .03 or n.z < -.3), (M['RockL'], lambda c, n: n.z > .5 and sr.random() < .4)])
    put(rk, rt)
    # the snow on top: the stone's own upward faces, lifted off it a little, so the cap follows its shoulders and stops
    # short on the sides (a wavy line, not a level one), and the rock shows round it
    bm = bmesh.new(); bm.from_mesh(rk.data); bm.normal_update()
    kill = [f for f in bm.faces if f.normal.z < .42 + noise.noise(f.calc_center_median() * 9 + Vector((seed, 0, 0))) * .25]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.normal_update()
    edge = {v for e in bm.edges if e.is_boundary for v in e.verts}
    for v in bm.verts:
        v.co += v.normal * (.006 if v in edge else .022 + noise.noise(v.co * 14) * .01) + Vector((0, 0, .004 if v in edge else .012))
    me = bpy.data.meshes.new('StoneSnow'); bm.to_mesh(me); bm.free()
    sn = bpy.data.objects.new('StoneSnow', me); coll().objects.link(sn); sn.matrix_world = rk.matrix_world.copy(); sn.data.materials.append(M['Snow'])
    for p in sn.data.polygons: p.use_smooth = False; p.material_index = 0
    put(sn, rt)
    for o in (rk, sn): o.location.z -= .03 * size[2]   # sunk into the ground a little: half under the snow
stone('Pond_stone1', 3.0, 11, (1.0, .8, .6))
stone('Pond_stone2', 4.0, 12, (.75, .65, .5))
stone('Pond_stone3', 5.0, 13, (1.3, .9, .45))

# ================================================================ frozen reeds
def tube(name, pts, r_of, m, seg=5):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.orthogonal().normalized(); b = t.cross(a); rr = r_of(i / (n - 1))
        for k in range(seg):
            ang = k / seg * 6.283; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = False
    return o
def reeds(name, x, seed, n, hmin, hmax, cattails=True):
    rt = item(name, x); rr = random.Random(seed)
    for k in range(n):
        a = rr.random() * 6.283; d = rr.random() * .13; bx, by = x + math.cos(a) * d, math.sin(a) * d
        h = hmin + rr.random() * (hmax - hmin); lx, ly = (rr.random() - .5) * .2, (rr.random() - .5) * .2
        broken = rr.random() < .25
        if broken:   # snapped part way up, the top hanging down
            hb = h * (.4 + rr.random() * .2)
            pts = [(bx, by, -.02), (bx + lx * .3, by + ly * .3, hb), (bx + lx * 1.6, by + ly * 1.6, hb - .03), (bx + lx * 2.2, by + ly * 2.2, hb - .16)]
        else:
            pts = [(bx, by, -.02), (bx + lx * .25, by + ly * .25, h * .45), (bx + lx * .7, by + ly * .7, h * .8), (bx + lx, by + ly, h)]
        put(tube('ReedStem', pts, lambda u: .0065 - u * .0035, M['Reed' if k % 3 else 'ReedD']), rt)
        top = Vector(pts[-1])
        if not broken and cattails and k % 3 == 0:
            ct = Vector(pts[-1]) - Vector((lx * .08, ly * .08, .05))
            put(tube('Cattail', [tuple(ct - Vector((0, 0, .045))), tuple(ct + Vector((0, 0, .045)))], lambda u: .016 if .1 < u < .9 else .011, M['Cattail'], seg=7), rt)
            put(lumpy('CattailSnow', .017, tuple(ct + Vector((0, 0, .05))), M['Snow'], squash=.6, amp=.2, seed=k), rt)
        elif not broken:
            put(tube('ReedTip', [tuple(top - Vector((lx * .06, ly * .06, .04))), tuple(top)], lambda u: .004 - u * .0035, M['ReedFrost']), rt)   # frosted tip
        if k % 2:   # a dry leaf curling over
            lf = [(bx, by, 0), (bx + lx * .8, by + ly * .8, h * .45), (bx + lx * 1.6, by + ly * 1.6, h * .52), (bx + lx * 2.2, by + ly * 2.2, h * .36)]
            put(tube('ReedLeaf', lf, lambda u: .006 * (1 - u * .8), M['ReedD' if k % 4 == 1 else 'Reed'], seg=3), rt)
    put(lumpy('ReedTuft', .14, (x, 0, -.03), M['Snow'], squash=.3, amp=.25, seed=seed, scale=(1.2, 1, 1)), rt)
reeds('Pond_reedsA', 6.0, 3, 13, .4, .78)
reeds('Pond_reedsB', 7.0, 8, 9, .18, .36, cattails=False)

# ================================================================ a stump to sit on by the brazier
x = 8.0; rt = item('Pond_stump', x); B = Builder(); sr = random.Random(4)
sides, H, R0 = 11, .38, .19
ring0 = [B.v((x + math.cos(k / sides * 6.283) * R0 * (1.25 + (.12 if k % 2 else 0)), math.sin(k / sides * 6.283) * R0 * (1.25 + (.12 if k % 2 else 0)), -.02)) for k in range(sides)]
ring1 = [B.v((x + math.cos(k / sides * 6.283) * R0 * (1 + (.06 if k % 2 else -.02)), math.sin(k / sides * 6.283) * R0 * (1 + (.06 if k % 2 else -.02)), H * .35)) for k in range(sides)]
ring2 = [B.v((x + math.cos(k / sides * 6.283) * R0 * (1 + (.06 if k % 2 else -.02)), math.sin(k / sides * 6.283) * R0 * (1 + (.06 if k % 2 else -.02)), H + (sr.random() - .5) * .02)) for k in range(sides)]
for k in range(sides):
    j = (k + 1) % sides
    B.f((ring0[k], ring0[j], ring1[j], ring1[k]), 'BarkDark' if k % 3 == 0 else 'Bark')
    B.f((ring1[k], ring1[j], ring2[j], ring2[k]), 'BarkDark' if k % 2 else 'Bark')
# the sawn top: rings of sapwood, growth rings, the heart
prev = ring2
for rr, m in ((.9, 'Ring'), (.62, 'Heart'), (.42, 'Ring'), (.2, 'Heart')):
    cur = [B.v((x + math.cos(k / sides * 6.283) * R0 * rr, math.sin(k / sides * 6.283) * R0 * rr, H + .002)) for k in range(sides)]
    for k in range(sides): B.f((prev[k], prev[(k + 1) % sides], cur[(k + 1) % sides], cur[k]), m)
    prev = cur
B.f(prev, 'Heart')
B.finish('StumpBody', rt)
# snow on the back half of the top only (someone sits here), and banked round its foot
put(lumpy('StumpSnow', .13, (x - .02, .09, H + .015), M['Snow'], squash=.3, amp=.2, seed=6, scale=(1.3, .7, 1)), rt)
put(lumpy('StumpDrift', .3, (x, .05, -.03), M['SnowShade'], squash=.25, amp=.22, seed=7, scale=(1.2, 1, 1)), rt)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.10, 0.12, 0.18)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 40
    bpy.context.view_layer.update()
    for rt, loc, tgt, res in ((roots[0], (2.2, -1.4, 1.5), (0, .9, .1), (900, 650)), (roots[0], (.0, 2.9, .5), (0, .9, .1), (900, 650))):
        sc.render.resolution_x, sc.render.resolution_y = res
        cam.location = loc; cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, 'dock_%d.png' % loc[1]); bpy.ops.render.render(write_still=True)
    sc.render.resolution_x, sc.render.resolution_y = 1200, 400
    cam.location = (5.0, -3.6, 1.1); cam.rotation_euler = (Vector((5.0, 0, .15)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    for o in bpy.data.objects: o.hide_render = o in roots[0].children_recursive
    sc.render.filepath = os.path.join(PREVIEW, 'shore.png'); bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects: o.hide_render = False

for rt in roots: rt.location = (0, 0, 0)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'pond.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('pond: %d props' % len(roots))
