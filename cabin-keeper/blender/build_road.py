"""
The mountain road for the Godot 2.0 spike (godot/): a short winding snowy road with a slope, plowed berms, a guardrail
over the drop on the left, signposts, pines (placement only: the trees are the 1.0 Tree_pine1..4) and a parking
pull-in at each end.

  blender.exe -b --factory-startup --python build_road.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/mountain_road.glb. Metres; Blender Z up (glTF turns +Z into Godot's up and -Y into Godot's +Z).
The road centreline is defined below in Godot coordinates (x, z, height) and converted.

  Road_surface / Road_tracks / Road_marks   packed snow, the two dark wheel tracks, centre dashes and the parking bays
  Road_berm        plowed snow along the edges (not over the drop)
  Road_terrain     snowy hillside: flat under the road, rising on the right, dropping away on the left by the guardrail
  Road_rail, Road_posts, Road_signs
  RoadPt_000...    empties along the centreline every 2 m (Godot reads the path from these: checks and autopilot)
  ParkStart / ParkEnd   empties at the parking spots (right of the road)
  TreeAt_<kind>_<n>     empties where the pines go (kind 1..4); the game plants Tree_pine<kind> there
"""
import bpy, math, os, sys, random
import numpy as np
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
bpy.ops.wm.read_factory_settings(use_empty=True)

# ------------------------------------------------------------ the centreline (Godot x, z, height), start at the origin heading -Z
# In the mountain inn's own space (the cabin at the origin facing +Z): the road carries straight on from the end of the inn's
# driveway (build_inn_yard.py: x 3, z 52), so the inn, the road and the town are one world with no seams (godot/WORLD_DESIGN.md).
CTRL = [(3, 52, 0), (3, 60, 0), (3, 80, .4), (5, 100, 1.2), (15, 120, 2.2), (33, 134, 3.4), (55, 140, 4.4), (75, 152, 5.0),
        (87, 172, 5.6), (87, 194, 6.6), (75, 214, 7.4), (59, 226, 7.6), (53, 246, 7.4), (53, 266, 7.0), (53, 274, 7.0)]
SEAM = 56.0   # the inn yard's terrain ends here (build_inn_yard.py ZT1); this terrain starts here with the same heights
def catmull(p, n):
    out = []
    P = [p[0]] + p + [p[-1]]
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * ((2 * P[i][c]) + (-P[i - 1][c] + P[i + 1][c]) * t + (2 * P[i - 1][c] - 5 * P[i][c] + 4 * P[i + 1][c] - P[i + 2][c]) * t * t
                                   + (-P[i - 1][c] + 3 * P[i][c] - 3 * P[i + 1][c] + P[i + 2][c]) * t ** 3) for c in range(3)))
    out.append(p[-1]); return out
dense = np.array(catmull(CTRL, 24))
# resample to 1 m spacing
seg = np.linalg.norm(np.diff(dense[:, :2], axis=0), axis=1); cum = np.concatenate([[0], np.cumsum(seg)])
LEN = cum[-1]
S = np.arange(0, LEN, 1.0)
C = np.stack([np.interp(S, cum, dense[:, c]) for c in range(3)], axis=1)   # gx, gz, h
LEN = S[-1]
T = np.gradient(C[:, :2], axis=0); T /= np.linalg.norm(T, axis=1)[:, None]    # unit tangent in Godot x, z
R = np.stack([-T[:, 1], T[:, 0]], axis=1)                                      # right of travel in Godot x, z (heading -Z: right = +X)
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
PAD = 3.2
def wR(s): return 2.8 + PAD * (sm(34, 10, s) + sm(LEN - 34, LEN - 10, s))   # pull-in on the right at both ends
def wL(s): return 2.8 + 0 * s
RAIL = [(62, 112), (146, 196)]   # stretches with the guardrail and the drop
def railw(s): return max(float(sm(a - 4, a + 3, s) * sm(b + 4, b - 3, s)) for a, b in RAIL)

def B(gx, gz, h): return (float(gx), float(-gz), float(h))   # Godot point -> Blender

# the town street (build_town.py Town_street: 40 m along its X, ground out to +-15.8) carries on from the road's end
TE = C[-1, :2] + T[-1] * 20.0          # the street's centre: its west end (local x -20) meets the end of the road
TH = float(C[-1, 2])                   # the street's asphalt top is at its local y 0
TROT = math.atan2(-T[-1, 1], T[-1, 0])  # Godot rotation about Y that turns the street's +X into the road's heading
def town_local(x, z):
    d = np.array([x, z]) - TE
    return float(d @ T[-1]), float(d @ np.array([-T[-1, 1], T[-1, 0]]))   # street x along the road, street z across
def town_dist(x, z):
    lx, lz = town_local(x, z)
    return math.hypot(max(abs(lx) - 20.0, 0), max(abs(lz) - 15.8, 0))

# the inn yard's ground (build_inn_yard.py ground_h, same numbers): this terrain blends into it at the seam
YDX, YDW, YZ0, YZ1, YBAY = 3.0, 5.5, 12.5, 52.0, (7.5, 17.5)
def _rd(x, z, x0, x1, z0, z1): return math.hypot(max(x0 - x, 0, x - x1), max(z0 - z, 0, z - z1))
def yard_h(x, z):
    d = min(_rd(x, z, -16, 16, -14, 14), _rd(x, z, YDX - YDW / 2 - 2.6, YDX + YDW / 2 + 2.6, YZ0 - 3, YZ1 + 20),
            _rd(x, z, YBAY[0] - 3, YBAY[0] + 3, YBAY[1] - 4.5, YBAY[1] + 4.5))
    wob = .5 * math.sin(x * .17 + z * .09) + .35 * math.sin(z * .21 - x * .13) + .25 * math.sin(x * .41 + z * .37)
    return -.06 + float(sm(0, 7, d)) * (.45 + wob * float(sm(1, 9, d))) + .05 * d

def sweep(name, prof, m, s0=0, s1=None, skip=None):
    """prof(i) -> list of (lateral, dz) left to right at sample i. Returns a mesh object of the strip."""
    s1 = len(S) if s1 is None else s1
    verts, faces = [], []
    rows = []
    for i in range(s0, s1):
        row = []
        for lat, dz in prof(i):
            g = C[i, :2] + R[i] * lat
            verts.append(B(g[0], g[1], C[i, 2] + dz)); row.append(len(verts) - 1)
        rows.append(row)
    for a, b in zip(rows[:-1], rows[1:]):
        for k in range(len(a) - 1):
            faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o

SNOW, PACK, SLUSH, DASH = mat('Snow', 0xEEF2F8, .9), mat('RoadSnow', 0xDCE1E8, .92), mat('RoadSlush', 0x9A9CA4, .95), mat('RoadDash', 0xE2B15A, .7)
ground = mat('HillSnow', 0xE6EBF3, .95)
objs = []
# surface: packed snow, edge to edge
objs.append(sweep('Road_surface', lambda i: [(-wL(S[i]), 0), (wR(S[i]), 0)], PACK))
# wheel tracks (dark slush where cars have been)
for sd in (-1, 1):
    objs.append(sweep('Road_tracks', lambda i, sd=sd: [(sd * .95 - .27, .012), (sd * .95 + .27, .012)], SLUSH, 0, len(S) - 12))
# centre dashes and parking lines
def dashes():
    v, f = [], []
    def quad(a, b, c, d): v.extend([a, b, c, d]); n = len(v); f.append((n - 4, n - 3, n - 2, n - 1))
    for i in range(0, len(S) - 3, 4):
        if i < 14 or i > len(S) - 18: continue
        if True:
            pa = [C[i, :2] + R[i] * (-.07), C[i, :2] + R[i] * .07, C[i + 2, :2] + R[i + 2] * .07, C[i + 2, :2] + R[i + 2] * (-.07)]
            quad(*[B(p[0], p[1], C[i + k // 2 * 2, 2] + .018) for k, p in enumerate(pa)])
    me = bpy.data.meshes.new('Road_marks'); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new('Road_marks', me); coll().objects.link(o); o.data.materials.append(DASH); return o
objs.append(dashes())
# berms: a rounded plowed ridge along each edge
BERM = [(0, -.05), (.3, .22), (.8, .5), (1.3, .36), (1.8, .0)]
for sd in (-1, 1):
    def bprof(i, sd=sd):
        w = (wR(S[i]) if sd > 0 else wL(S[i])) + .15
        k = 1 - (railw(S[i]) if sd < 0 else 0)
        return [(sd * (w + o), dz * k - .05 * (1 - k)) for o, dz in (BERM if sd > 0 else BERM[::-1])]
    objs.append(sweep('Road_berm', bprof, SNOW))

# ------------------------------------------------------------ terrain
FC = C[::4]
def height_at(x, z):
    d2 = (C[:, 0] - x) ** 2 + (C[:, 1] - z) ** 2
    i = int(np.argmin(d2)); d = math.sqrt(d2[i])
    lat = (x - C[i, 0]) * R[i, 0] + (z - C[i, 1]) * R[i, 1]    # + right of travel
    h = C[i, 2] - .08
    s = S[i]
    edge = wR(s) + 2.6 if lat > 0 else wL(s) + 2.6
    if abs(lat) <= edge and d < edge + 1: return h, lat, i
    out = abs(lat) - edge
    wob = .55 * math.sin(x * .09 + z * .05) * sm(2, 12, out) + .35 * math.sin(z * .13 - x * .07) * sm(2, 12, out)
    hill = .35 * sm(0, 3, out) + .09 * out + wob
    if lat < 0:
        w = railw(s)
        drop = -min(out, 6) * .55 + .03 * max(out - 6, 0)
        hill = hill * (1 - w * sm(30, 16, d)) + drop * w * sm(30, 16, d)
    # far from the road the nearest-sample height jumps between road sections: blend to a smooth field instead
    w = np.exp(-(((FC[:, 0] - x) ** 2 + (FC[:, 1] - z) ** 2) / (2 * 16 ** 2)))
    field = float((w * FC[:, 2]).sum() / w.sum()) + .35 + .09 * out + wob
    k = float(sm(6, 18, out))
    out_h = (h + hill) * (1 - k) + field * k
    td = town_dist(x, z)
    if td < 10:   # level with the street's snowy ground (its top at y .12) round the town
        out_h = out_h * sm(0, 10, td) + (TH + .1) * (1 - sm(0, 10, td))
    ys = float(sm(SEAM, SEAM + 24, z))
    return yard_h(x, z) * (1 - ys) + out_h * ys, lat, i
xs0, xs1 = -70.0, math.ceil((C[:, 0].max() + 70) / 2) * 2
zs0, zs1 = SEAM, C[:, 1].max() + 70
GR = 2.0
nx, nz = int((xs1 - xs0) / GR) + 1, int((zs1 - zs0) / GR) + 1
hv = np.zeros((nx, nz)); verts = []
for i in range(nx):
    for j in range(nz):
        x, z = xs0 + i * GR, zs0 + j * GR
        h = height_at(x, z)[0]; hv[i, j] = h
        verts.append(B(x, z, h))
faces = []
for i in range(nx - 1):
    for j in range(nz - 1):
        if town_dist(xs0 + (i + .5) * GR, zs0 + (j + .5) * GR) <= 0: continue   # the street has its own ground
        a, b, c, d = i * nz + j, (i + 1) * nz + j, (i + 1) * nz + j + 1, i * nz + j + 1
        # blender y = -gz, so +j runs toward -y: wind (a, d, c, b) to face up
        faces.append((a, d, c, b))
me = bpy.data.meshes.new('Road_terrain'); me.from_pydata(verts, [], faces); me.update()
terr = bpy.data.objects.new('Road_terrain', me); coll().objects.link(terr); me.materials.append(ground)
objs.append(terr)

# ------------------------------------------------------------ guardrail, posts, signs: oriented boxes merged into one mesh each
def obox(v, f, c, fwd, size, up=(0, 0, 1)):
    fwd = Vector(fwd).normalized(); up = Vector(up); right = fwd.cross(up).normalized(); up2 = right.cross(fwd)
    sx, sy, sz = size   # across, along, up
    pts = []
    for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        pts.append(Vector(c) + right * (a * sx / 2) + fwd * (b * sy / 2) + up2 * (cc * sz / 2))
    n = len(v); v.extend(tuple(p) for p in pts)
    f.extend([(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)])
def mesh_of(name, v, f, m):
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
STEEL, POSTW, SIGNW, CAP = mat('GuardSteel', 0xB5B9BF, .45), mat('GuardPost', 0x6E5238, .8), mat('SignBoard', 0xEFE3C8, .7), SNOW
rv, rf, pv, pf, cv, cf = [], [], [], [], [], []
LAT = 3.45
for a, b in RAIL:
    for i in range(a, b):
        p0 = C[i, :2] - R[i] * LAT; p1 = C[i + 1, :2] - R[i + 1] * LAT
        c = Vector(B((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, (C[i, 2] + C[i + 1, 2]) / 2 + .62))
        d = Vector(B(p1[0], p1[1], C[i + 1, 2])) - Vector(B(p0[0], p0[1], C[i, 2]))
        obox(rv, rf, c, d, (.05, d.length + .02, .26))                           # W-beam
        obox(cv, cf, c + Vector((0, 0, .15)), d, (.12, d.length, .04))              # snow along the top
        if i % 3 == 0:
            ph = C[i, 2] + .35
            obox(pv, pf, B(p0[0] + R[i, 0] * -.07, p0[1] + R[i, 1] * -.07, ph), d, (.12, .12, 1.0))
objs += [mesh_of('Road_rail', rv, rf, STEEL), mesh_of('Road_posts', pv, pf, POSTW), mesh_of('Road_railsnow', cv, cf, SNOW)]
# signposts at each end: a post and two boards
sv, sf, bv, bf = [], [], [], []
for s, lab in ((10, 'in'), (LEN - 10, 'out')):
    i = int(s); g = C[i, :2] + R[i] * (wR(S[i]) + 1.6); h = C[i, 2] - .05
    d = Vector((T[i, 0], -T[i, 1], 0))
    obox(sv, sf, B(g[0], g[1], h + 1.1), d, (.1, .1, 2.2))
    for k, y in enumerate((1.9, 1.45)):
        obox(bv, bf, B(g[0], g[1], h + y), d, (.04, .9, .3))
objs += [mesh_of('Road_signpost', sv, sf, POSTW), mesh_of('Road_signboard', bv, bf, SIGNW)]

# ------------------------------------------------------------ empties: path, parking, trees
for i in range(0, len(S), 2):
    empty('RoadPt_%03d' % i, B(C[i, 0], C[i, 1], C[i, 2]))
def park(name, s):
    i = int(s); g = C[i, :2] + R[i] * (2.8 + PAD / 2 + .55); e = empty(name, B(g[0], g[1], C[i, 2]))
    return e
park('ParkStart', 9); park('ParkEnd', LEN - 9)
te = empty('TownAt', B(TE[0], TE[1], TH)); te.rotation_euler = (0, 0, TROT)   # where the town street goes (world.gd)
# bay lines round each spot
mv, mf = [], []
for s in (9, LEN - 9):
    i = int(s); ctr = C[i, :2] + R[i] * (2.8 + PAD / 2 + .55)
    for (la, al, sz) in ((-1.15, 0, (.08, 5.0)), (1.15, 0, (.08, 5.0)), (0, -2.5, (2.4, .08)), (0, 2.5, (2.4, .08))):
        p = ctr + R[i] * la + T[i] * al
        obox(mv, mf, B(p[0], p[1], C[i, 2] + .02), Vector((T[i, 0], -T[i, 1], 0)), (sz[0], sz[1], .02))
objs.append(mesh_of('Road_bays', mv, mf, mat('BayLine', 0xEFE3C8, .7)))
rng = random.Random(7)
treespots = []
count = 0
for _ in range(2600):
    if count >= 260: break
    x, z = rng.uniform(xs0 + 6, xs1 - 6), rng.uniform(zs0 + 6, zs1 - 6)
    h, lat, i = height_at(x, z)
    d = math.hypot(x - C[i, 0], z - C[i, 1])
    if d < 6.5: continue
    if z < SEAM + 10 or town_dist(x, z) < 6: continue   # the inn's own woods (forest.gd) and the town
    if lat < 0 and railw(S[i]) > .01 and d < 10: continue
    # keep the trees thinner right at the road and not on top of one another
    if any(math.hypot(x - tx, z - tz) < 4.0 for tx, tz in treespots): continue
    treespots.append((x, z))
    e = empty('TreeAt_%d_%03d' % (rng.randint(1, 4), count), B(x, z, h - .05))
    e.rotation_euler = (0, 0, rng.uniform(0, 6.28)); sc = rng.uniform(.8, 1.3); e.scale = (sc, sc, sc)
    count += 1
print('trees', count, 'len', LEN)

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'
    sc.render.resolution_x, sc.render.resolution_y = 900, 600
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.3, 0.35, 0.45)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
    mid = Vector(B(C[:, 0].mean(), C[:, 1].mean(), 4))
    cam.location = mid + Vector((260, -120, 120)); cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'road_overview.png'); bpy.ops.render.render(write_still=True)

bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
for o in bpy.data.objects:
    if o.type == 'EMPTY': o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'mountain_road.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('ROAD_OK')
