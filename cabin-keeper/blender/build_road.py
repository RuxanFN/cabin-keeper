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
  Road_terrainfar  terrain more than 26 m from the road (no collider in the game)
  Road_fence, Road_bridge*, Road_creekice   the lookout's log fence, the timber bridge, the frozen creek under it
  PropAt_<kind>_<n>     empties where mountain_road.gd plants roadside.glb (build_roadside.py) and 1.0 props, facing +Z (Godot);
                        pond<name> are 1.0 pond.gltf Pond_<name> (shore reeds, stones), cover<name> 1.0 Prop_<name> (verge grass, branches)
Also writes <out_dir>/road_vista.glb: Vista_lake, Vista_ridge0..3 (a ring of far ridgelines round the whole drive, rock and snow),
Vista_ridgeP (beat 4's closer postcard ridge), Vista_fog0..2 (fog bands between the layers); the game hazes these itself.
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
# About 580 m: with the driveway and the street about a minute at the car's speed. One thing to look at every 10-15 s
# (WORLD_DESIGN.md, "The road"): the pine woods, the valley lookout, the snowman / hare / bridge / shrine stretch, the ridge
# with the layered peaks, then the first cabins at the town's edge.
CTRL = [(3, 52, 0), (3, 60, 0), (3, 80, .4), (5, 100, 1.2), (12, 122, 2.2), (24, 144, 3.4), (30, 168, 4.4), (30, 194, 5.2),
        (24, 218, 6.0), (10, 236, 6.8), (-6, 254, 7.4), (-14, 276, 7.6), (-14, 300, 7.8), (-8, 324, 8.2), (6, 344, 8.8),
        (26, 358, 9.6), (50, 366, 10.4), (74, 372, 11.0), (96, 384, 11.4), (108, 404, 11.6), (110, 430, 11.4), (106, 456, 11.0),
        (100, 482, 10.6), (98, 508, 10.4), (98, 534, 10.4), (98, 546, 10.4)]
# the beats, in metres along the road
LOOK = (112.0, 160.0)    # the valley lookout: a pull-out on the left, a log fence, a bench, the frozen lake and a far village below
STEEL = (194.0, 234.0)   # a guardrail on the left over a drop, a snowman beside it
SNOWMAN_S, HARE_S, SHRINE_S = 206.0, 232.0, 300.0
BRIDGE_S, BRIDGE_HALF = 260.0, 6.5   # a timber bridge over a frozen creek
CABINS = [(488, 12.0, 'cabinA'), (503, -12.5, 'cabinB'), (522, 11.0, 'cabinB'), (540, -11.5, 'cabinA'), (556, 13.0, 'cabinA')]
BASIN, FLOOR, BASIN_R = (80.0, 166.0), -19.0, 62.0   # the valley below the lookout: its centre, the lake's height, its rim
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
def wL(s): return 2.8 + 3.0 * sm(LOOK[0] - 10, LOOK[0], s) * sm(LOOK[1] + 10, LOOK[1], s)   # the lookout's pull-out
RAIL = [LOOK, STEEL]   # stretches with a drop on the left (the lookout's is the valley)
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
    for r, (a, b) in enumerate(zip(rows[:-1], rows[1:])):
        if skip and skip(S[s0 + r]) and skip(S[s0 + r + 1]): continue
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
def on_bridge(s): return abs(s - BRIDGE_S) < BRIDGE_HALF   # the bridge's deck replaces the road there
objs.append(sweep('Road_surface', lambda i: [(-wL(S[i]), 0), (wR(S[i]), 0)], PACK, skip=on_bridge))
# wheel tracks (dark slush where cars have been)
for sd in (-1, 1):
    objs.append(sweep('Road_tracks', lambda i, sd=sd: [(sd * .95 - .27, .012), (sd * .95 + .27, .012)], SLUSH, 0, len(S) - 12, skip=on_bridge))
# centre dashes and parking lines
def dashes():
    v, f = [], []
    def quad(a, b, c, d): v.extend([a, b, c, d]); n = len(v); f.append((n - 4, n - 3, n - 2, n - 1))
    for i in range(0, len(S) - 3, 4):
        if i < 14 or i > len(S) - 18 or abs(S[i] - BRIDGE_S) < BRIDGE_HALF + 2: continue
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
    objs.append(sweep('Road_berm', bprof, SNOW, skip=lambda s: abs(s - BRIDGE_S) < BRIDGE_HALF + 1))

# ------------------------------------------------------------ terrain
FC = C[::4]
BI = int(BRIDGE_S)
def creek_z(x): return C[BI, 1] + 2.5 * math.sin((x - C[BI, 0]) * .07) + 1.5 * math.sin((x - C[BI, 0]) * .19)
CREEK_D = 2.3   # the creek's frozen bed this far below the banks, about 3 m wide at the bottom
def creek_cut(x, z): return CREEK_D * float(sm(5.0, 1.5, abs(z - creek_z(x))))
# wind drifts: long low mounds, gentle on the windward side and steep in the lee, laid along the wind (from the west-southwest)
drng = random.Random(31)
WD = (.8, .6)
DR = np.array([(drng.uniform(C[:, 0].min() - 60, C[:, 0].max() + 60), drng.uniform(SEAM + 8, C[:, 1].max() + 60),
                drng.uniform(6, 14), drng.uniform(2.5, 5), drng.uniform(.45, 1.25)) for _ in range(190)])
def drift(x, z):
    dx, dz = x - DR[:, 0], z - DR[:, 1]
    u = dx * WD[0] + dz * WD[1]; v = -dx * WD[1] + dz * WD[0]
    wu = np.where(u < 0, DR[:, 2], DR[:, 2] * .35)
    return float((DR[:, 4] * np.exp(-(u / wu) ** 2 - (v / DR[:, 3]) ** 2)).max())
def height_at(x, z):
    d2 = (C[:, 0] - x) ** 2 + (C[:, 1] - z) ** 2
    i = int(np.argmin(d2)); d = math.sqrt(d2[i])
    lat = (x - C[i, 0]) * R[i, 0] + (z - C[i, 1]) * R[i, 1]    # + right of travel
    h = C[i, 2] - .08
    s = S[i]
    edge = wR(s) + 2.6 if lat > 0 else wL(s) + 2.6
    if abs(lat) <= edge and d < edge + 1: return h - creek_cut(x, z), lat, i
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
    out_h += drift(x, z) * float(sm(3, 9, out)) * float(sm(5, 9, abs(z - creek_z(x)))) * float(sm(10, 20, town_dist(x, z)))
    bw = float(sm(BASIN_R, 30, math.hypot(x - BASIN[0], z - BASIN[1]))) * float(sm(0, 3, out))
    out_h = out_h * (1 - bw) + FLOOR * bw   # the valley: a bowl down to the frozen lake, flat inside 30 m
    td = town_dist(x, z)
    if td < 10:   # level with the street's snowy ground (its top at y .12) round the town
        out_h = out_h * sm(0, 10, td) + (TH + (.105 if td > 0 else .06)) * (1 - sm(0, 10, td))   # under the street's edge: low enough not to z-fight
    ys = float(sm(SEAM, SEAM + 24, z))
    return yard_h(x, z) * (1 - ys) + out_h * ys - creek_cut(x, z), lat, i
xs0, xs1 = -70.0, math.ceil(max(C[:, 0].max() + 70, BASIN[0] + BASIN_R + 14) / 2) * 2
zs0, zs1 = SEAM, C[:, 1].max() + 70
GR = 2.0
nx, nz = int((xs1 - xs0) / GR) + 1, int((zs1 - zs0) / GR) + 1
hv = np.zeros((nx, nz)); dv = np.zeros((nx, nz)); verts = []
for i in range(nx):
    for j in range(nz):
        x, z = xs0 + i * GR, zs0 + j * GR
        h, _lat, k = height_at(x, z); hv[i, j] = h; dv[i, j] = math.hypot(x - C[k, 0], z - C[k, 1])
        verts.append(B(x, z, h))
faces, far = [], []
NEAR = 26.0   # terrain this close to the road gets a collider (Road_terrain); the rest is Road_terrainfar, looks only
for i in range(nx - 1):
    for j in range(nz - 1):
        lx, lz = town_local(xs0 + (i + .5) * GR, zs0 + (j + .5) * GR)
        if abs(lx) < 20 - 2.5 and abs(lz) < 15.8 - 2.5: continue   # the street has its own ground; ours runs on under its edge (no seam)
        a, b, c, d = i * nz + j, (i + 1) * nz + j, (i + 1) * nz + j + 1, i * nz + j + 1
        # blender y = -gz, so +j runs toward -y: wind (a, d, c, b) to face up
        (faces if min(dv[i, j], dv[i + 1, j], dv[i, j + 1], dv[i + 1, j + 1]) < NEAR else far).append((a, d, c, b))
for nm, fl in (('Road_terrain', faces), ('Road_terrainfar', far)):
    me = bpy.data.meshes.new(nm); me.from_pydata(verts, [], fl); me.update()
    terr = bpy.data.objects.new(nm, me); coll().objects.link(terr); me.materials.append(ground)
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
STEELM, POSTW, SIGNW, CAP = mat('GuardSteel', 0xB5B9BF, .45), mat('GuardPost', 0x6E5238, .8), mat('SignBoard', 0xEFE3C8, .7), SNOW
rv, rf, pv, pf, cv, cf = [], [], [], [], [], []
LAT = 3.45
for a, b in [STEEL]:
    for i in range(int(a), int(b)):
        p0 = C[i, :2] - R[i] * LAT; p1 = C[i + 1, :2] - R[i + 1] * LAT
        c = Vector(B((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, (C[i, 2] + C[i + 1, 2]) / 2 + .62))
        d = Vector(B(p1[0], p1[1], C[i + 1, 2])) - Vector(B(p0[0], p0[1], C[i, 2]))
        obox(rv, rf, c, d, (.05, d.length + .02, .26))                           # W-beam
        obox(cv, cf, c + Vector((0, 0, .15)), d, (.12, d.length, .04))              # snow along the top
        if i % 3 == 0:
            ph = C[i, 2] + .35
            obox(pv, pf, B(p0[0] + R[i, 0] * -.07, p0[1] + R[i, 1] * -.07, ph), d, (.12, .12, 1.0))
objs += [mesh_of('Road_rail', rv, rf, STEELM), mesh_of('Road_posts', pv, pf, POSTW), mesh_of('Road_railsnow', cv, cf, SNOW)]
# signposts at each end: a post and two boards
sv, sf, bv, bf = [], [], [], []
for s, lab in ((10, 'in'), (LEN - 10, 'out')):
    i = int(s); g = C[i, :2] + R[i] * (wR(S[i]) + 1.6); h = C[i, 2] - .05
    d = Vector((T[i, 0], -T[i, 1], 0))
    obox(sv, sf, B(g[0], g[1], h + 1.1), d, (.1, .1, 2.2))
    for k, y in enumerate((1.9, 1.45)):
        obox(bv, bf, B(g[0], g[1], h + y), d, (.04, .9, .3))
objs += [mesh_of('Road_signpost', sv, sf, POSTW), mesh_of('Road_signboard', bv, bf, SIGNW)]

# ------------------------------------------------------------ the beats: lookout fence, the bridge and its creek, the valley's lake, far ridges
def join_all(parts, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    for p in o.data.polygons: p.use_smooth = False
    return o
def at(s, lat, dz=0.0):   # a point beside the road, in Blender space (between the 1 m samples)
    i = min(int(s), len(S) - 2); f = s - i
    c = C[i] * (1 - f) + C[i + 1] * f; r = R[i] * (1 - f) + R[i + 1] * f; r /= np.linalg.norm(r)
    g = c[:2] + r * lat; return Vector(B(g[0], g[1], c[2] + dz))
LOG, LOGD, STONE, ICE = mat('FenceLog', 0x7A5A3C, .85), mat('FenceLogDark', 0x5E4430, .9), mat('BridgeStone', 0x8C8A8E, .9), mat('CreekIce', 0x86ABC6, .2)
PLANK, PLANKD = mat('BridgePlank', 0x8A6844, .85), mat('BridgePlankDark', 0x6F5236, .88)
# lookout: a split-log fence along the pull-out's edge, posts with snow caps
fence, fsnow = [], []
lo, hi = int(LOOK[0]) - 4, int(LOOK[1]) + 4
posts = list(range(lo, hi + 1, 3))
def fl(s): return -(wL(s) + .55)
for k, s in enumerate(posts):
    p = at(s, fl(s), -.1)
    fence.append(turned('FencePost', p, p + Vector((0, 0, 1.18)), [(0, .085), (.92, .085), (1, .06)], LOG if k % 2 else LOGD, seg=7, smooth=False))
    fsnow.append(ico('FenceCap', .1, p + Vector((0, 0, 1.17)), SNOW, scale=(1, 1, .45), sub=1))
    if k:
        q = at(posts[k - 1], fl(posts[k - 1]), -.1)
        for y, r in ((.55, .06), (.98, .07)):
            fence.append(turned('FenceRail', q + Vector((0, 0, y)), p + Vector((0, 0, y)), [(0, r), (1, r * .9)], LOGD if k % 2 else LOG, seg=6, smooth=False))
        a, b = q + Vector((0, 0, 1.07)), p + Vector((0, 0, 1.07))
        fsnow.append(turned('FenceRailSnow', a, b, [(0, .05), (.5, .065), (1, .05)], SNOW, seg=5, smooth=False))
objs += [join_all(fence, 'Road_fence'), join_all(fsnow, 'Road_fencesnow')]
# the bridge: plank deck flush with the road, three stringers, a trestle in the creek, stone abutments, a post-and-rail parapet
bridge, bsnow, bstone = [], [], []
s0, s1 = BRIDGE_S - BRIDGE_HALF, BRIDGE_S + BRIDGE_HALF
bi = int(BRIDGE_S); fwd = Vector((T[bi, 0], -T[bi, 1], 0)); W = 3.5
prng = random.Random(3)
n = int((s1 - s0) / .32)
for k in range(n):
    s = s0 + (k + .5) * (s1 - s0) / n
    c = at(s, 0, -.06 + prng.uniform(-.008, .008))
    bridge.append(box('Plank', (W * 2 - prng.uniform(0, .18), .29, .12), c, PLANK if prng.random() < .6 else PLANKD, rot=(0, 0, math.atan2(-T[int(s), 0], -T[int(s), 1]) + prng.uniform(-.02, .02))))
for lat in (-2.6, -.9, .9, 2.6):   # stringers under the deck
    a, b = at(s0 - .6, lat, -.32), at(s1 + .6, lat, -.32)
    bridge.append(turned('Stringer', a, b, [(0, .17), (1, .17)], LOGD, seg=6, smooth=False))
bed = C[bi, 2] - CREEK_D - .08
for lat in (-2.9, -1.0, 1.0, 2.9):   # the trestle in the creek
    top = at(BRIDGE_S, lat, -.45)
    bridge.append(turned('TrestlePost', Vector((top.x, top.y, bed - .3)), top, [(0, .15), (1, .13)], LOG, seg=7, smooth=False))
a, b = at(BRIDGE_S, -3.1, -.62), at(BRIDGE_S, 3.1, -.62)
bridge.append(turned('TrestleCap', a, b, [(0, .14), (1, .14)], LOGD, seg=6, smooth=False))
a, b = at(BRIDGE_S, -2.9, -.7), at(BRIDGE_S, 2.9, -.7)
bridge.append(turned('TrestleBrace', Vector((a.x, a.y, bed + .1)), b, [(0, .08), (1, .08)], LOG, seg=5, smooth=False))
bridge.append(turned('TrestleBrace', Vector((b.x, b.y, bed + .1)), a, [(0, .08), (1, .08)], LOG, seg=5, smooth=False))
for se in (s0 - .2, s1 + .2):   # stone abutments: stacked blocks down the banks
    for row in range(4):
        for lat in np.arange(-3.4, 3.5, .85):
            c = at(se, lat + (row % 2) * .42 - .21, -.42 - row * .42)
            bstone.append(box('Stone', (.8 - prng.uniform(0, .12), .55, .4), c, STONE, rot=(0, 0, math.atan2(-T[bi, 0], -T[bi, 1]) + prng.uniform(-.05, .05)), bevel=.05))
for sd in (-1, 1):   # parapet: posts, a top and a middle rail, snow along the top
    ps = list(np.arange(s0, s1 + .01, (s1 - s0) / 5))
    for k, s in enumerate(ps):
        p = at(s, sd * (W - .1), -.1)
        bridge.append(box('RailPost', (.16, .16, 1.15), p + Vector((0, 0, .57)), LOGD, rot=(0, 0, math.atan2(-T[int(s), 0], -T[int(s), 1])), bevel=.02))
        bsnow.append(ico('PostCap', .12, p + Vector((0, 0, 1.16)), SNOW, scale=(1, 1, .4), sub=1))
    for y, r in ((1.02, .07), (.55, .05)):
        bridge.append(turned('Rail', at(s0 - .2, sd * (W - .1), y - .1), at(s1 + .2, sd * (W - .1), y - .1), [(0, r), (1, r)], LOG, seg=6, smooth=False))
    bsnow.append(turned('RailSnow', at(s0 - .2, sd * (W - .1), 1.0), at(s1 + .2, sd * (W - .1), 1.0), [(0, .05), (.15, .07), (.5, .08), (.85, .07), (1, .05)], SNOW, seg=6, smooth=False))
    for k in range(6):   # snow banked along the kerb where the plough left it
        s = s0 + .8 + k * (s1 - s0 - 1.6) / 5
        bsnow.append(ico('DeckDrift', .32, at(s, sd * (W - .45), -.02), SNOW, scale=(1.1, 1.8, .42), sub=1, rot=(0, 0, math.atan2(-T[bi, 0], -T[bi, 1]))))
objs += [join_all(bridge, 'Road_bridge'), join_all(bsnow, 'Road_bridgesnow'), join_all(bstone, 'Road_bridgestone')]
# the creek: a ribbon of ice in its bed, narrowing to nothing at both ends
cv_, cf_ = [], []
xs_ = np.arange(xs0 + 4, 56, 2.0)
for k, x in enumerate(xs_):
    z = creek_z(x); h = height_at(x, z)[0] + .06
    w = 1.6 * float(sm(xs0 + 4, xs0 + 30, x)) * float(sm(56, 30, x)) + .05
    dzdx = (creek_z(x + .5) - creek_z(x - .5))
    nrm = np.array([-dzdx, 1.0]); nrm /= np.linalg.norm(nrm)
    for sd in (-1, 1):
        cv_.append(B(x + nrm[0] * w * sd, z + nrm[1] * w * sd, h))
    if k: cf_.append((2 * k - 2, 2 * k - 1, 2 * k + 1, 2 * k))
def face_up(o):
    for p in o.data.polygons:
        if p.normal.z < 0: p.flip()
    o.data.update(); return o
objs.append(face_up(mesh_of('Road_creekice', cv_, cf_, ICE)))

# the vista (road_vista.glb, no colliders; mountain_road.gd hazes it itself so the night fog does not swallow it):
# the frozen lake in the valley, layered ridges with snow caps far round the north and east, and fog bands between them
vista = []
lv, lf = [(B(*BASIN, FLOOR + .07))], []
for k in range(28):
    a = k / 28 * math.tau; r = 23 + 2.5 * math.sin(a * 3 + 1) + 1.5 * math.sin(a * 5)
    lv.append(B(BASIN[0] + math.sin(a) * r, BASIN[1] + math.cos(a) * r, FLOOR + .07))
for k in range(28): lf.append((0, 1 + (k + 1) % 28, 1 + k))
vista.append(face_up(mesh_of('Vista_lake', lv, lf, mat('LakeIce', 0x6F98B8, .2))))
# the shore: a pale rim of shelf ice, then a low bank of snow lapping over the lake's edge
sv, sf = [], []
for k in range(28):
    a = k / 28 * math.tau; r = 23 + 2.5 * math.sin(a * 3 + 1) + 1.5 * math.sin(a * 5)
    for (dr, dy) in ((-1.6, .085), (-.2, .1), (.9, .32), (2.6, .2), (4.5, .02)):
        sv.append(B(BASIN[0] + math.sin(a) * (r + dr), BASIN[1] + math.cos(a) * (r + dr), FLOOR + dy))
    for dr in (10, 18, 28, 38):   # then the valley floor out past the village, just over the terrain: hazed like the lake, so
        x_, z_ = BASIN[0] + math.sin(a) * (r + dr), BASIN[1] + math.cos(a) * (r + dr)   # the cabins stand on snow, not in fog
        sv.append(B(x_, z_, min(max(FLOOR + .02, height_at(x_, z_)[0] + .12), FLOOR + 1.2)))   # up the walls it sinks: fog there
SR = 9
sm_ = []
for k in range(28):
    k2 = (k + 1) % 28
    for row in range(SR - 1):
        sf.append((k * SR + row, k2 * SR + row, k2 * SR + row + 1, k * SR + row + 1)); sm_.append(0 if row == 0 else 1)
shore = face_up(mesh_of('Vista_shore', sv, sf, mat('ShoreIce', 0xB9D0E2, .3)))
shore.data.materials.append(ground)
for p_, m_ in zip(shore.data.polygons, sm_): p_.material_index = m_
vista.append(shore)
# Far mountains: a ring of layered ridgelines round the whole drive (road and town) plus the closer postcard ridge for beat 4.
# Each crest is midpoint displacement (fractal: shoulders, sub-summits, cols, long ridges) plus 2-4 skewed massifs per layer
# (one steep face, one long ridge). Each column is a face of seven rows from a buried foot to the crest; summits push spurs
# out toward the viewer and cols cut back, so every peak has a lit and a shaded flank (vista.gdshader's toon facets). One row
# sits on the jagged snow line (gullies dip it), snow above, rock below. Near layers darker and finer, far ones paler.
def crest(n, rough, rr, closed):
    L = max(1, math.ceil(math.log2(max(n - 1, 2)))); m = 2 ** L + 1
    v = [0.0] * m; v[0] = rr.uniform(.3, .6); v[-1] = v[0] if closed else rr.uniform(.3, .6)
    step, amp = m - 1, 1.0
    while step > 1:
        half = step // 2
        for i in range(half, m - 1, step):
            v[i] = (v[i - half] + v[i + half]) / 2 + rr.uniform(-1, 1) * amp * .5
        step, amp = half, amp * rough
    lo, hi = min(v), max(v)
    return [float(np.interp(k / (n - 1) * (m - 1), range(m), [(x - lo) / (hi - lo + 1e-6) for x in v])) for k in range(n)]
def ridge_layer(name, ctr, rad, a0, a1, step, H, seed, rock, snow, closed, rough=.55, massifs=3):
    rr = random.Random(seed)
    angs = np.arange(a0, a1 + .001, step)[:-1] if closed else np.arange(a0, a1 + .001, step)
    n = len(angs); span = a1 - a0
    fr = crest(n, rough, rr, closed)
    sn = crest(n, .7, rr, closed)                                   # the snow line's own wander (correlated, no saw)
    gl = [0.0] * n                                                  # gullies and couloirs: V-shaped dips 2-4 columns wide
    for _ in range(max(3, n // 25)):
        c, w, dep = rr.randrange(n), rr.randint(2, 4), rr.uniform(.5, 1.0)
        for j in range(-w, w + 1):
            if closed or 0 <= c + j < n: gl[(c + j) % n] = max(gl[(c + j) % n], dep * (1 - abs(j) / (w + 1)))
    bumps = [(rr.uniform(a0, a1), rr.uniform(.6, 1.0), rr.uniform(5, 16) * span / 360 * (2 if not closed else 1) + 6, rr.uniform(14, 34))
             for _ in range(massifs)]
    hs, hns = [], []
    for k, a in enumerate(angs):
        hm = 0.0
        for (c, hb, wsteep, wlong) in bumps:
            d = (a - c + 180) % 360 - 180 if closed else a - c
            w = wsteep if (d < 0) == (hb > .8) else wlong          # one steep face, one long ridge
            hm = max(hm, hb * math.exp(-(d / w) ** 2))
        hn = .14 + .3 * fr[k] + .8 * hm
        taper = 1.0 if closed else float(sm(a0, a0 + 25, a)) * float(sm(a1, a1 - 25, a))
        hs.append(H * hn * taper - 12 * (1 - taper)); hns.append(hn)
    # spurs: a summit sends a ridge down toward the viewer, a col or couloir cuts back into the face. That splits every peak
    # into a lit flank and a shaded one (the shader's toon facets), which is what makes it read as a mountain, not a cone.
    W = 4
    def at(i): return hs[i % n] if closed else hs[min(max(i, 0), n - 1)]
    spur = []
    for k in range(n):
        avg = sum(at(k + j) for j in range(-W, W + 1)) / (2 * W + 1)
        spur.append(max(-1.0, min(1.0, (hs[k] - avg) / (H * .12))) - .6 * gl[k])
    # rows from the face's foot to the crest, one of them exactly on the snow line so its edge is one clean jagged line
    TS = (0.0, .4, .75, 1.0, 1.5, 2.0)                              # under 1: rock rows (fractions of the snow line), over: snow
    SL = TS.index(1.0)
    vs = []
    for k, a in enumerate(angs):
        h, hn = hs[k], hns[k]
        a_ = math.radians(a + rr.uniform(-.25, .25) * step)
        dx, dz = math.sin(a_), math.cos(a_)
        r_c = rad + H * .6 * hn                                    # higher crests sit further back, so slopes lean away
        vs.append(B(ctr[0] + dx * (rad - H * .25), ctr[1] + dz * (rad - H * .25), -140))
        ex = 1.5 - .8 * spur[k]                                    # spurs bulge toward the viewer, couloirs hollow back
        ys = h - H * (.2 + .2 * sn[k] + .1 * gl[k]) * hn if h > H * .22 else h
        ts = max(.05, min(.95, ((ys + 25) / (h + 25)) ** (1 / ex))) if h > -20 else .9
        for j, f in enumerate(TS):
            t = ts * f if f <= 1 else ts + (1 - ts) * (f - 1)
            y = -25 + (h + 25) * t ** ex
            if 0 < j < len(TS) - 1 and j != SL: y += rr.uniform(-.04, .04) * H * hn   # a little break-up so no two facets match
            r_ = rad + (r_c - rad) * t
            vs.append(B(ctr[0] + dx * r_, ctr[1] + dz * r_, y))
    C = len(TS) + 1
    faces, fm = [], []
    cols = n if closed else n - 1
    for k in range(cols):
        k2 = (k + 1) % n
        for row in range(C - 1):
            q = (k * C + row, k * C + row + 1, k2 * C + row + 1, k2 * C + row)
            snowy = row > SL                                        # (lone snowfields lower down read as stray flakes)
            tris = ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if (k + row) % 2 else ((q[0], q[1], q[3]), (q[1], q[2], q[3]))
            for tri in tris:
                faces.append(tri); fm.append(1 if snowy else 0)
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(rock); me.materials.append(snow)
    for p, m_ in zip(me.polygons, fm): p.material_index = m_; p.use_smooth = False
    return o
RW = (50.0, 330.0)   # the ring's centre: between the inn, the road and the town
RING = [(520, 170, .9, 11, 0x3F4B62, 0xEEF3FA, .6), (760, 280, 1.2, 12, 0x56637C, 0xE8EEF6, .56),
        (1050, 400, 1.8, 13, 0x707E98, 0xE2E9F3, .52), (1450, 560, 2.5, 14, 0x8E9CB4, 0xDDE6F1, .48)]
for li, (rad, H, step, seed, rc, sc, rough) in enumerate(RING):
    vista.append(ridge_layer('Vista_ridge%d' % li, RW, rad, 0, 360, step, H, seed, mat('RidgeRock%d' % li, rc, .95), mat('RidgeSnow%d' % li, sc, .9), True, rough, 7))
vista.append(ridge_layer('Vista_ridgeP', (90.0, 400.0), 430, 40, 140, .6, 230, 21, mat('RidgeRockP', 0x3A465C, .95), mat('RidgeSnowP', 0xF2F6FB, .9), False, .6, 3))
FOGM = mat('FogBand', 0xD8E0EC, .9)
for bi_, (rad, y0, y1) in enumerate(((640, -60, 60), (900, -40, 110), (1250, -20, 170))):
    vs, fs = [], []
    angs = np.arange(0, 360, 4)
    for k, a in enumerate(angs):
        a_ = math.radians(a)
        for y in (y0, y1): vs.append(B(RW[0] + math.sin(a_) * rad, RW[1] + math.cos(a_) * rad, y))
        k2 = (k + 1) % len(angs); fs.append((2 * k, 2 * k2, 2 * k2 + 1, 2 * k + 1))
    vista.append(mesh_of('Vista_fog%d' % bi_, vs, fs, FOGM))

# props beside the road (mountain_road.gd plants them): PropAt_<kind>_<n>, facing the empty's +Z in Godot
nprop = {}
def prop_at(kind, x, z, face, y=None, sc=1.0):
    n = nprop.get(kind, 0); nprop[kind] = n + 1
    if y is None: y = min(height_at(x + dx, z + dz)[0] for dx, dz in ((0, 0), (-1, -1), (1, -1), (-1, 1), (1, 1))) - .04
    e = empty('PropAt_%s_%d' % (kind, n), B(x, z, y)); e.rotation_euler = (0, 0, math.atan2(face[0], face[1])); e.scale = (sc, sc, sc)
    return e
def road_prop(kind, s, lat, face, dz=-.06, sc=1.0):
    i = int(s); g = C[i, :2] + R[i] * lat; f = face(i)
    return prop_at(kind, g[0], g[1], f, C[i, 2] + dz, sc)
road_prop('bench', 134, -(wL(134) - .45), lambda i: -R[i])
road_prop('bench', 144, -(wL(144) - .45), lambda i: -R[i])
road_prop('snowman', SNOWMAN_S, -4.5, lambda i: R[i] * .8 - T[i] * .6, dz=-.08)
road_prop('hare', HARE_S, 6.5, lambda i: -R[i], dz=-.08)
road_prop('shrine', SHRINE_S, 4.9, lambda i: -R[i] * .85 - T[i] * .5, dz=-.08)
for k, (dx, dz, kind) in enumerate(((-6.5, -4.5, 'boulder1'), (7.2, 4.0, 'boulder3'), (-8.5, 5.0, 'boulder2'), (9.0, -3.8, 'boulder2'))):
    x = C[bi, 0] + dx; z = creek_z(x) + dz
    prop_at(kind, x, z, (math.sin(k * 2.1), math.cos(k * 2.1)))
for s, lat, kind in ((LOOK[0] - 6, -6.0, 'boulder3'), (LOOK[1] + 5, -6.2, 'boulder1')):
    i = int(s); g = C[i, :2] + R[i] * lat; prop_at(kind, g[0], g[1], (T[i, 0], T[i, 1]))
for s, lat, kind in CABINS:
    i = int(s); g = C[i, :2] + R[i] * lat; f = -R[i] * np.sign(lat)
    prop_at(kind, g[0], g[1], f)
for s in (LEN - 22, LEN - 6):
    road_prop('lamp', s, -4.3, lambda i: R[i], dz=-.04)
# the far village on the valley's east shore, facing the lake
for k, (a, r, kind) in enumerate(((48, 31, 'vcabinA'), (62, 35, 'vcabinB'), (76, 30, 'vcabinA'), (90, 34, 'vcabinB'), (104, 30, 'vcabinA'),
                                   (118, 34, 'vcabinB'), (68, 44, 'vcabinA'), (97, 45, 'vcabinA'), (83, 52, 'vcabinB'))):
    a_ = math.radians(a); x, z = BASIN[0] + math.sin(a_) * r, BASIN[1] + math.cos(a_) * r
    prop_at(kind, x, z, (-math.sin(a_), -math.cos(a_)))

# granite outcrops on the hillsides (roadside.glb Road_outcropA/B/C): crags (B) where the road runs along a drop, scatters
# (C) on the banks; a few on the valley's far slope. Never on the road's shoulder, the creek or the lake.
orng = random.Random(23)
spots = [(e.location.x, -e.location.y) for e in bpy.data.objects if e.name.startswith('PropAt_')]
def clear_at(x, z, r): return all(math.hypot(x - a, z - b) > r for a, b in spots)
placed = 0
for _ in range(3000):
    if placed >= 46: break
    s_ = orng.uniform(14, LEN - 45); i = int(s_); side = orng.choice((-1, 1)); lat = side * (wR(s_) if side > 0 else wL(s_)) + side * orng.uniform(9, 48)
    g = C[i, :2] + R[i] * lat; x, z = float(g[0]), float(g[1])
    h, lat2, j = height_at(x, z)
    sc = orng.uniform(.8, 1.5)
    if math.hypot(x - C[j, 0], z - C[j, 1]) < max(wL(S[j]), wR(S[j])) + 8 + 3 * sc or z < SEAM + 12 or town_dist(x, z) < 22: continue
    bd = math.hypot(x - BASIN[0], z - BASIN[1])
    if bd < 34 or abs(z - creek_z(x)) < 7 or not clear_at(x, z, 10): continue
    if lat2 < 0 and LOOK[0] - 20 < S[j] < LOOK[1] + 20: continue   # keep the lookout's view open
    kind = 'outcropB' if (lat2 < 0 and railw(S[j]) > .3) or orng.random() < .25 else orng.choice(('outcropA', 'outcropA', 'outcropC'))
    y = min(height_at(x + dx * sc, z + dz * sc)[0] for dx, dz in ((0, 0), (-2, -1.5), (2, -1.5), (-2, 1.5), (2, 1.5))) - .05
    prop_at(kind, x, z, (orng.uniform(-1, 1), orng.uniform(-1, 1)), y, sc); spots.append((x, z)); placed += 1
for a in (130, 155, 180, 205, 230):   # the valley's far slope, round from the village (the road runs past its west side)
    a_ = math.radians(a + orng.uniform(-8, 8)); r = orng.uniform(36, 52); x, z = BASIN[0] + math.sin(a_) * r, BASIN[1] + math.cos(a_) * r
    j = height_at(x, z)[2]
    if math.hypot(x - C[j, 0], z - C[j, 1]) < 25: continue
    prop_at(orng.choice(('outcropA', 'outcropB')), x, z, (-math.sin(a_), -math.cos(a_)), None, orng.uniform(1.2, 2.0))
# reeds and stones on the lake shore and the creek banks (1.0 pond.gltf), dry grass and branches poking through the road's verges (1.0's
# holly shrub read as bare green boxes at the roadside)
for k in range(14):
    a_ = math.radians(k * 360 / 14 + orng.uniform(-9, 9)); r = orng.uniform(22.5, 25.5)
    x, z = BASIN[0] + math.sin(a_) * r, BASIN[1] + math.cos(a_) * r
    prop_at('pond' + orng.choice(('reedsA', 'reedsB', 'reedsA', 'stone1', 'stone2')), x, z, (orng.uniform(-1, 1), orng.uniform(-1, 1)), FLOOR + .02, orng.uniform(1.0, 1.6))
for dx in (-16, -11, -7, 7, 12, 17, 23):
    x = C[bi, 0] + dx + orng.uniform(-1, 1); zc = creek_z(x); z = zc + orng.choice((-1, 1)) * orng.uniform(2.6, 3.4)
    if not clear_at(x, z, 2.5): continue
    prop_at('pond' + orng.choice(('reedsA', 'reedsB')), x, z, (orng.uniform(-1, 1), orng.uniform(-1, 1)), height_at(x, z)[0] - .05, orng.uniform(.9, 1.3))
for _ in range(600):
    if sum(1 for e in bpy.data.objects if e.name.startswith('PropAt_cover')) >= 70: break
    s_ = orng.uniform(8, LEN - 12); i = int(s_); side = orng.choice((-1, 1))
    if side < 0 and railw(s_) > .01: continue
    lat = side * ((wR(s_) if side > 0 else wL(s_)) + orng.uniform(3.2, 9)); g = C[i, :2] + R[i] * lat; x, z = float(g[0]), float(g[1])
    if abs(z - creek_z(x)) < 4 or town_dist(x, z) < 4 or z < SEAM + 6 or not clear_at(x, z, 3): continue
    prop_at('cover' + orng.choice(('grassA', 'grassA', 'grassB', 'grassB', 'grassB', 'branch')), x, z, (orng.uniform(-1, 1), orng.uniform(-1, 1)),
            height_at(x, z)[0] - .06, orng.uniform(.8, 1.3))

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
CAB = [tuple(C[int(s_), :2] + R[int(s_)] * l_) + (8,) for s_, l_, _k in CABINS] + [
    (e.location.x, -e.location.y, 3.5 * e.scale.x if '_outcrop' in e.name else 8) for e in bpy.data.objects
    if e.name.startswith('PropAt_') and not e.name.startswith(('PropAt_cover', 'PropAt_pond'))]
def grove(x, z): return math.sin(x * .045 + 1.3) * math.sin(z * .05 + .4) + .5 * math.sin(x * .11 - z * .07 + 2.0)
for _ in range(20000):
    if count >= 1100: break
    if rng.random() < .7:   # most within sight of the road (the fog hides the rest)
        s_ = rng.uniform(0, LEN); i_ = int(s_); g = C[i_, :2] + R[i_] * rng.choice((-1, 1)) * rng.uniform(6.5, 55)
        x, z = float(g[0]), float(g[1])
        if not (xs0 + 6 < x < xs1 - 6 and zs0 + 6 < z < zs1 - 6): continue
    else:
        x, z = rng.uniform(xs0 + 6, xs1 - 6), rng.uniform(zs0 + 6, zs1 - 6)
    h, lat, i = height_at(x, z)
    d = math.hypot(x - C[i, 0], z - C[i, 1])
    if d < 6.5: continue
    if z < SEAM + 10 or town_dist(x, z) < 6: continue   # the inn's own woods (forest.gd) and the town
    if lat < 0 and railw(S[i]) > .01 and d < 10: continue
    if math.hypot(x - BASIN[0], z - BASIN[1]) < 31 or abs(z - creek_z(x)) < 5 or any(math.hypot(x - cx, z - cz) < cr for cx, cz, cr in CAB): continue
    if rng.random() < .85 * float(sm(450, 540, S[i])): continue   # the woods thin out toward the town
    woods = S[i] < 100   # beat 1 is deep woods; past it, groves and clearings
    if not woods and rng.random() > .2 + .8 * float(sm(-.5, .5, grove(x, z))): continue
    # keep the trees thinner right at the road and not on top of one another
    if any(math.hypot(x - tx, z - tz) < (3.2 if woods else 3.8) for tx, tz in treespots): continue
    treespots.append((x, z))
    e = empty('TreeAt_%d_%03d' % (rng.randint(1, 4), count), B(x, z, h - .05))
    sc = rng.uniform(.4, .7) if rng.random() < .2 else rng.uniform(.8, 1.45)   # a fifth are young trees
    e.rotation_euler = (0, 0, rng.uniform(0, 6.28)); e.scale = (sc, sc, sc * rng.uniform(.92, 1.1))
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
bpy.ops.object.select_all(action='DESELECT')
for o in vista: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_vista.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('ROAD_OK')
