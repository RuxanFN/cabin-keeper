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
  Road_lane, Road_lanetracks*, Road_laneberm, LanePt_000...   the lane from the lookout down to the far village, its centreline every 2 m
  Road_terrainvalley  terrain near that lane and round the valley floor (has a collider: you can drive and walk down there)
  ParkStart / ParkEnd   empties at the parking spots (right of the road)
  TreeAt_<kind>_<n>     empties where the pines go (kind 1..4); the game plants Tree_pine<kind> there
  Road_terrainfar  terrain more than 26 m from the road (no collider in the game)
  Road_surface_<road>, Road_surface_pad<road><n>, Road_spurberm_*, Road_spurmarks, Road_spurstop, Road_spursignpost,
  Road_fingerboards, Look_stop* / Look_warn* / Look_sign*   the side roads (see 'side roads'), their turnarounds and signs
  Road_fence, Road_bridge*, Road_creekice   the lookout's log fence, the timber bridge, the frozen creek under it
  Road_surface_pass, Road_gallery, Road_galleryroof, Road_gallerystone, Look_gallerysnow, Look_galleryice, Look_gallerydate, PassPt_000..., PassView_0..2   the high pass road
                        (see 'the high pass'), its snow gallery, its centreline every 2 m and its two pull-outs and summit
  PropAt_<kind>_<n>     empties where mountain_road.gd plants roadside.glb (build_roadside.py) and 1.0 props, facing +Z (Godot);
                        pond<name> are 1.0 pond.gltf Pond_<name> (shore reeds, stones), cover<name> 1.0 Prop_<name> (verge grass, branches)
Also writes <out_dir>/road_vista.glb: Vista_lake (the mountains are build_ranges.py's),
Vista_fog0..2 (fog bands between the layers); the game hazes these itself.
"""
import bpy, json, math, os, sys, random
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
# driveway (build_inn_yard.py: x 3, z 52), so the inn, the road and the town are one world with no seams (docs/WORLD_DESIGN.md).
# About 580 m: with the driveway and the street about a minute at the car's speed. One thing to look at every 10-15 s
# (WORLD_DESIGN.md, "The road"): the pine woods, the valley lookout, the snowman / hare / bridge / shrine stretch, the ridge
# with the layered peaks, then the first cabins at the town's edge.
CTRL = [(3, 52, 0), (3, 60, 0), (3, 80, .4), (5, 100, 1.2), (12, 122, 2.2), (24, 144, 3.4), (30, 168, 4.4), (30, 194, 5.2),
        (24, 218, 6.0), (10, 236, 6.8), (-6, 254, 7.4), (-14, 276, 7.6), (-14, 300, 7.8), (-8, 324, 8.2), (6, 344, 8.8),
        (26, 358, 9.6), (50, 366, 10.4), (74, 372, 11.0), (96, 384, 11.4), (108, 404, 11.6), (110, 430, 11.4), (106, 456, 11.0),
        (100, 482, 10.6), (98, 508, 10.4), (98, 534, 10.4), (98, 546, 10.4)]
# the beats, in metres along the road
LANE_J = 166             # the village lane leaves the road's left side here, just past the lookout's fence (see 'the lane down')
LOOK = (112.0, 160.0)    # the valley lookout: a pull-out on the left, a log fence, a bench, the frozen lake and a far village below
STEEL = (194.0, 234.0)   # a guardrail on the left over a drop, a snowman beside it
SNOWMAN_S, HARE_S, SHRINE_S = 206.0, 232.0, 300.0
BRIDGE_S, BRIDGE_HALF = 260.0, 6.5   # a timber bridge over a frozen creek
# The way into town (docs/superpowers/specs/2026-12-28-town-entrance-design.md): the homes of build_townway.py, (s, their front wall's
# distance from the centreline, + right, key). A house's own +X runs back down the road on the right side and up it on the left.
WAY = [(476, -12.0, 'barn'), (490, 13.4, 'farm'), (497, -12.0, 'gold'), (510, 12.0, 'teal'), (528, 12.0, 'slate'), (541, -13.6, 'rose'), (546.5, 12.0, 'sage')]
WAY_GATE, WAY_STRINGS, WAY_YARD = 456, (501.5, 519.5, 536.5), (516.5, -12.5)   # the gate, the lights over the road, the fire ring in the open lot (s, lat)
# drives and paths trodden through the bank to a house: (s where it leaves the road, side, half its width, (s, lat) it runs on to)
WAY_DRIVES = [(476, -1, 3.6, [(476, -11.4)]), (497.5, 1, 1.5, [(497.6, 13), (497.2, 17.5)]), (489.2, 1, .75, [(489.25, 10.3)]), (505, -1, 1.5, [(505.1, -13), (504.8, -17)]),
              (498.35, -1, .7, [(498.35, -10.9)]), (516.5, 1, 1.5, [(516.6, 13), (516.3, 17.5)]), (511.35, 1, .7, [(511.35, 10.9)]), (523.05, 1, 1.7, [(523.05, 12.8)]), (527, 1, .7, [(527.05, 10.9)]),
              (516.5, -1, .8, [(516.5, -9.4)]), (549.5, -1, 1.5, [(549.5, -13), (549.2, -18)]), (541, -1, .7, [(541, -11.2)]), (548.05, 1, .7, [(548.05, 10.9)]), (554, 1, 1.4, [(554, 13), (554, 17)])]
def in_drive(s, sd, pad): return any(abs(s - q[0]) < q[2] + pad and sd == q[1] for q in WAY_DRIVES)
def way_bank(s, sd): return min((float(np.clip((abs(s - q[0]) - q[2] - .1) / 1.5, 0, 1)) for q in WAY_DRIVES if q[1] == sd), default=1.0)   # 0 in a drive's mouth, 1 where the bank is whole
BASIN, FLOOR, BASIN_R = (80.0, 166.0), -19.0, 62.0   # the valley below the lookout: its centre, the lake's height, its rim
# The lake's shore round BASIN, a = atan2(dx, dz): a round lake with a long arm south between the hills, room to take a boat out
# (Kevin, 2026-12-22). lake_sink.gd lake_r is the same curve; the water's shader reads its distances from Vista_lake's UVs.
ARM, ARM_W, ARM_L = 172.0, 19.0, 46.0   # degrees, degrees, metres
def lake_r(a):
    d = (math.degrees(a) - ARM + 180) % 360 - 180
    return 23 + 2.5 * math.sin(a * 3 + 1) + 1.5 * math.sin(a * 5) + ARM_L * math.exp(-(d / ARM_W) ** 2) * (1 + .07 * math.sin(a * 23))
_sa = np.arange(1440) / 1440 * math.tau; _sr = np.array([lake_r(q) for q in _sa])
SHORE = np.stack([BASIN[0] + np.sin(_sa) * _sr, BASIN[1] + np.cos(_sa) * _sr], 1)
def lake_d(x, z):   # metres outside the shore (negative on the water)
    d = float(np.sqrt(((SHORE - (x, z)) ** 2).sum(1).min())); u, v = x - BASIN[0], z - BASIN[1]
    return d if math.hypot(u, v) > lake_r(math.atan2(u, v)) else -d
MAIN_MOUTHS = [(110.0, 1), (330.0, -1), (385.0, 1), (280.0, 1)]   # (s, side) where the side roads leave the road (see 'side roads'); 280: the pass road
# the high pass (Kevin, 2026-12-13: "drive up a road into the mountains and sightsee"): a mountain west of the road, a broad
# flank with two peaks and a saddle between them. The pass road (SPUR_DEF 'pass') leaves the road's right at s 280 and climbs
# the flank in four switchback legs to a turnaround on the saddle, about 47 m over the road. All of it lies west of x -50,
# clear of the road, Pine Hollow and the creek's bridge.
def _bump(x, z, cx, cz, H, R0, R1):   # H at radius R1 and in, nothing past R0, a smoothstep between
    t = min(max((math.hypot(x - cx, z - cz) - R0) / (R1 - R0), 0.0), 1.0); return H * t * t * (3 - 2 * t)
PASS_SADDLE = (-215.0, 310.0)
def mount(x, z):   # metres the mountain adds to the ground here: the flank, up to the saddle
    return _bump(x, z, PASS_SADDLE[0], PASS_SADDLE[1], 27, 205, 25)
# its peaks (Kevin, 2026-12-13: "make the mountains match the other mountains"): not terrain bumps (smooth snow domes) but a
# ring of them like the far ones (build_ranges.py PASS): a horseshoe of rock and snow round the saddle's west side,
# PEAK_R out, from bearing PEAK_A[0] round to PEAK_A[1] (x = sin a, z = cos a), set on the flank; mountain_road.gd gives it a collider
PEAK_R, PEAK_A, PEAK_H = 125.0, (165.0, 375.0), 80.0
def in_peaks(x, z, pad=0.0):   # under the peaks' massif (its front rises from about PEAK_R - .45 PEAK_H out)
    a = math.degrees(math.atan2(x - PASS_SADDLE[0], z - PASS_SADDLE[1])) % 360
    if a < PEAK_A[0]: a += 360
    return PEAK_A[0] + 8 < a < PEAK_A[1] - 8 and math.hypot(x - PASS_SADDLE[0], z - PASS_SADDLE[1]) > PEAK_R - .45 * PEAK_H - pad
XW = -420.0   # the terrain's west edge (about the 470 m fog band round RW); it sinks into the haze before it
def west_fade(x, z):   # how far the ground has sunk toward the haze at the new terrain's west, north and south edges
    return max(float(sm(XW + 90, XW + 5, x)), float(sm(100, 58, z) * sm(-75, -110, x)), float(sm(560, 612, z) * sm(-75, -110, x)))
def in_mouth(s, sd, pad):   # s on the road is within pad m of a side road leaving its sd side
    return any(abs(s - sj) < pad and sd == sdj for sj, sdj in MAIN_MOUTHS)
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

# the town street (build_town.py Town_street: 40 m along its X, ground out to +-15.8) carries on from the road's end, and
# Maplewood Falls (town_map.py Town_ground) spreads from it: its ground covers street x -20..208, z -96..120 (TOWN_X, TOWN_Z)
TOWN_X, TOWN_Z = (-20.0, 208.0), (-96.0, 120.0)
TE = C[-1, :2] + T[-1] * 20.0          # the street's centre: its west end (local x -20) meets the end of the road
TH = float(C[-1, 2])                   # the street's asphalt top is at its local y 0
TROT = math.atan2(-T[-1, 1], T[-1, 0])  # Godot rotation about Y that turns the street's +X into the road's heading
def town_local(x, z):
    d = np.array([x, z]) - TE
    return float(d @ T[-1]), float(d @ np.array([-T[-1, 1], T[-1, 0]]))   # street x along the road, street z across
# Hollis Oil & Gas (build_town.py GAS_AT, GAS_GAP) stands on the right of the last straight, before the town's sign: its lot
# (street x, z) counts as town, so the ground levels off under it and trees, cabins and clutter keep clear; the berm stops there
GAS_PAD = ((-41.0, -22.0), (3.0, 28.0))
ARC_PAD = ((-44.0, -20.0), (-23.0, -3.0))   # Pixel Pines Arcade (town_map.py ARC_AT) across the road from it, on the left: its court meets the road
def town_dist(x, z):
    lx, lz = town_local(x, z)
    gp = min(math.hypot(max(P_[0][0] - lx, lx - P_[0][1], 0), max(P_[1][0] - lz, lz - P_[1][1], 0)) for P_ in (GAS_PAD, ARC_PAD))
    return min(gp, math.hypot(max(TOWN_X[0] - lx, lx - TOWN_X[1], 0), max(TOWN_Z[0] - lz, lz - TOWN_Z[1], 0)))

# the inn yard's ground (build_inn_yard.py ground_h, same numbers): this terrain blends into it at the seam
YDX, YDW, YZ0, YZ1, YBAY = 3.0, 5.5, 12.5, 52.0, (7.5, 17.5)
def _rd(x, z, x0, x1, z0, z1): return math.hypot(max(x0 - x, 0, x - x1), max(z0 - z, 0, z - z1))
def yard_h(x, z):
    d = min(_rd(x, z, -16, 16, -14, 14), _rd(x, z, YDX - YDW / 2 - 2.6, YDX + YDW / 2 + 2.6, YZ0 - 3, YZ1 + 20),
            _rd(x, z, YBAY[0] - 3, YBAY[0] + 3, YBAY[1] - 4.5, YBAY[1] + 4.5))
    wob = .5 * math.sin(x * .17 + z * .09) + .35 * math.sin(z * .21 - x * .13) + .25 * math.sin(x * .41 + z * .37)
    return -.06 + float(sm(0, 7, d)) * (.45 + wob * float(sm(1, 9, d))) + .05 * d

def mesh_of(name, v, f, m):
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
def vnoise(x, y, seed):   # smooth value noise on a unit lattice (numpy arrays in, 0..1 out)
    def h(i, j): return ((np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453) % 1.0)
    i, j = np.floor(x), np.floor(y); fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b, c, d = h(i, j), h(i + 1, j), h(i, j + 1), h(i + 1, j + 1)
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy
def lump(v, f, c, r, rng, flat=.6):   # a faceted snow chunk / rock: a jittered octahedron
    c = Vector(c); b = len(v)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, flat), (0, 0, -flat * .5)):
        v.append(tuple(c + Vector(d) * r * rng.uniform(.75, 1.25)))
    for a_, b_ in ((0, 2), (2, 1), (1, 3), (3, 0)):
        f.append((b + a_, b + b_, b + 4)); f.append((b + b_, b + a_, b + 5))
def sweep(name, prof, m, s0=0, s1=None, skip=None, uv=False, cl=None):
    """prof(i) -> list of (lateral, dz) left to right at sample i. Returns a mesh object of the strip.
    cl = (C, R, S) of another centreline (the village lane); the road's own by default."""
    C, R, S = cl or (globals()['C'], globals()['R'], globals()['S'])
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
    if uv:   # asphalt: the town's tile at its true scale (streets.py ASPH_TILE, 8 m both ways), counted from the town's middle so it runs on into the street; the lane's snow: v is the lateral position (snow_road.gdshader)
        lay = me.uv_layers.new(name='UVMap'); lats = [lat for i in range(s0, s1) for lat, _ in prof(i)]; ss = [S[i] for i in range(s0, s1) for _ in prof(i)]
        us = [(-lat / 8.0 if m is ASPH else min(1.0, max(0.0, (lat + 3.2) / 6.4))) for i in range(s0, s1) for lat, _ in prof(i)]
        for li, lp in enumerate(me.loops):
            k = lp.vertex_index; lay.data[li].uv = ((ss[k] - S[-1] - 20.0) / 8.0 if m is ASPH else ss[k] / 4.0, us[k])
    return o

SNOW, PACK, SLUSH, DASH = mat('Snow', 0xEEF2F8, .9), mat('RoadSnow', 0xC8CFDA, .92), mat('RoadSlush', 0x878B96, .95), mat('RoadDash', 0xC9B470, .75)
ground = mat('HillSnow', 0xE6EBF3, .95)
objs = []
# surface: plowed asphalt edge to edge (Kevin: "an actual road"). mountain_road.gd puts the town street's asphalt texture
# set on RoadAsphalt, so the road runs into the street without a seam.
def on_bridge(s): return abs(s - BRIDGE_S) < BRIDGE_HALF   # the bridge's deck replaces the road there
ASPH = mat('RoadAsphalt', 0x7A7E86, .85)
objs.append(sweep('Road_surface', lambda i: [(-wL(S[i]), 0), (-2.8, 0), (2.8, 0), (wR(S[i]), 0)], ASPH, skip=on_bridge, uv=True))
# lane paint like the town street's (build_town.py): clean yellow centre dashes 1.4 m every 2.9 m and solid white edge
# lines at +-2.72 m (Christian: the lines must be the same the whole way), phased so the dashes carry on into the street
# without a break; none across the bridge (its deck replaces the road) or the pull-outs
EDGE = mat('EdgeLine', 0xD8D5CC, .75)
def at(s, lat):   # Godot point s m along the centreline (S is every 1 m), lat m to the right, 1.8 cm over the asphalt
    i = min(int(s), len(S) - 2); f = s - i
    c = C[i] * (1 - f) + C[i + 1] * f; r = R[i] * (1 - f) + R[i + 1] * f
    return B(c[0] + r[0] * lat, c[1] + r[1] * lat, c[2] + .018)
def strip(v, f, s0, s1, l0, l1, step=.35):   # cut into short pieces so it follows the curves and the crown
    t = s0
    while t < s1 - 1e-6:
        t1 = min(t + step, s1); n = len(v); v += [at(t, l0), at(t, l1), at(t1, l1), at(t1, l0)]; f.append((n, n + 1, n + 2, n + 3)); t = t1
def paint():
    dv, df, ev, ef = [], [], [], []
    end = S[-1] - .05
    s0 = end + .05 - 2.1 - 2.9 * math.floor((end - 2.1 - 14.0) / 2.9)   # the street's first dash starts .8 m in (x -19.2)
    while s0 + 1.4 < end:
        if abs(s0 - BRIDGE_S) > BRIDGE_HALF + 2: strip(dv, df, s0, s0 + 1.4, -.06, .06)
        s0 += 2.9
    for sy, w in ((-1, wL), (1, wR)):
        t = 14.0
        while t < end:
            t1 = min(t + .5, end)
            if w(t) < 2.95 and w(t1) < 2.95 and abs(t - BRIDGE_S) > BRIDGE_HALF and not (sy < 0 and LANE_J - 3 < t < LANE_J + 10) and not in_mouth(t, sy, 7):
                strip(ev, ef, t, t1, sy * 2.72 - .05, sy * 2.72 + .05, step=.5)
            t = t1
    return [mesh_of('Road_marks', dv, df, DASH), mesh_of('Road_edgelines', ev, ef, EDGE)]
objs += paint()
# plowed snowbanks along each edge: lumpy, uneven (.4-.9 m), with loose chunks thrown off them; the inner foot stays at w + .15
def bank_h(s, sd): return .42 + .48 * float(vnoise(np.array(s / 7.0), np.array(sd * 3.1), 5)) + .1 * math.sin(s * 1.7 + sd)
BERM = [(0, -.05), (.3, .3), (.65, .78), (1.0, 1.0), (1.4, .7), (1.85, .22), (2.2, -.02)]
for sd in (-1, 1):
    def bprof(i, sd=sd):
        w = (wR(S[i]) if sd > 0 else wL(S[i])) + .15
        k = 1 - (railw(S[i]) if sd < 0 else 0)
        bh = bank_h(S[i], sd) * (0.0 if in_mouth(S[i], sd, 9.5) else 1.0 - max((float(sm(sj - 17, sj - 9.5, S[i]) * sm(sj + 17, sj + 9.5, S[i])) for sj, sdj in MAIN_MOUTHS if sdj == sd), default=0.0)) * way_bank(S[i], sd)   # sunk at a side road's mouth
        out = []
        for j, (o, dz) in enumerate(BERM if sd > 0 else BERM[::-1]):
            jit = .08 * math.sin(S[i] * 2.3 + j * 1.9 + sd) if 0 < j < len(BERM) - 1 else 0
            out.append((sd * (w + o), (dz * bh + jit) * k - .05 * (1 - k)))
        return out
    objs.append(sweep('Road_berm', bprof, SNOW, skip=lambda s, sd=sd: abs(s - BRIDGE_S) < BRIDGE_HALF + 1 or (sd < 0 and LANE_J - 7 < s < LANE_J + 13)
                       or (sd > 0 and LEN - 20.0 < s) or (sd < 0 and LEN - 26.0 < s) or in_mouth(s, sd, 9.5) or in_drive(s, sd, -.4)))   # the gas station's forecourt (GAS_PAD) and the arcade's court (ARC_PAD) meet the road there; side roads' mouths
cv_, cf_ = [], []
crng = random.Random(17)
for s in np.arange(4, LEN - 4, 1.3):
    i = int(s)
    for sd in (-1, 1):
        if on_bridge(s) or crng.random() < .45 or (sd < 0 and railw(s) > .3) or (sd < 0 and LANE_J - 8 < s < LANE_J + 14) or in_mouth(s, sd, 13) or (sd < 0 and LEN - 26.0 < s) or in_drive(s, sd, .6): continue   # none on the arcade's court
        w = (wR(s) if sd > 0 else wL(s)) + .15
        o = crng.choice((crng.uniform(.25, .45), crng.uniform(1.6, 2.4)))   # tumbled down the inside foot, or off the back
        g = C[i, :2] + R[i] * sd * (w + o); bh = bank_h(s, sd)
        y = C[i, 2] + (.02 if o < .5 else .1 * bh)
        lump(cv_, cf_, B(g[0], g[1], y + .05), crng.uniform(.08, .2), crng, .7)
objs.append(mesh_of('Look_chunks', cv_, cf_, SNOW))

# ------------------------------------------------------------ terrain
FC = C[::4]
BI = int(BRIDGE_S)
def creek_z(x): return C[BI, 1] + 2.5 * math.sin((x - C[BI, 0]) * .07) + 1.5 * math.sin((x - C[BI, 0]) * .19)
CREEK_D = 2.3   # the creek's frozen bed this far below the banks, about 3 m wide at the bottom
def creek_cut(x, z): return CREEK_D * float(sm(5.0, 1.5, abs(z - creek_z(x)))) * float(sm(-96, -72, x))   # it springs at the mountain's foot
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
# rock cuts: where the road is cut into the hillside on the right, a dark stacked-rock face with icicles off its lip
CUTS = [(46.0, 101.0), (170.0, 188.0), (318.0, 338.0), (462.0, 478.0)]   # the first runs on to Pine Hollow's mouth (s 110)
def cutk(s): return max(float(sm(a - 3.5, a + .5, s) * sm(b + 3.5, b - .5, s)) for a, b in CUTS)
def cutturn(s):   # how far a cut's face has turned back into the hill at its ends (0 along its middle, about 4.5 m at its tips)
    return max(4.5 * float(sm(a + 6, a - 3.5, s)) ** 1.6 + 4.5 * float(sm(b - 6, b + 3.5, s)) ** 1.6 if a - 4 < s < b + 4 else 0.0 for a, b in CUTS)
CUT_H = 3.2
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
    if lat > 0: hill += cutk(s) * CUT_H * float(sm(2.4 + cutturn(s), 3.4 + cutturn(s), out))   # a rock cut: the bank stands up behind the face's top (about wR + 3.6..4.2), low in front of it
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
    out_h += mount(x, z) * float(sm(0, 3, out))   # the high pass's mountain (nothing within 190 m of its saddle's east side)
    if x < -70:   # the new terrain's edges sink into the haze
        wf = west_fade(x, z); out_h = out_h * (1 - wf) - 12.0 * wf
    bw = float(sm(BASIN_R, 30, math.hypot(x - BASIN[0], z - BASIN[1]))) * float(sm(0, 3, out))
    out_h = out_h * (1 - bw) + FLOOR * bw   # the valley: a bowl down to the frozen lake, flat inside 30 m
    bd_ = math.hypot(x - BASIN[0], z - BASIN[1]); ba_ = math.degrees(math.atan2(x - BASIN[0], z - BASIN[1]))
    vw = float(sm(-30, 34, ba_) * sm(190, 132, ba_) * sm(92, 64, bd_)) * float(sm(0, 3, out))   # the far village's shelf: a gentle rise
    lr_ = lake_r(math.radians(ba_)); vw *= float(sm(lr_ - 1.0, lr_ + 1.5, bd_))   # never over the lake: the water lies under the shelf ice from lake_r - 1.6
    out_h = out_h * (1 - vw) + (FLOOR + .2 + 3.0 * float(sm(27, 64, bd_))) * vw                  # behind the east shore, not the bowl's wall
    cw = float(sm(122, 138, ba_ % 360) * sm(236, 220, ba_ % 360)) if bd_ < 125 else 0.0   # the arm: its valley cut through the southern hill
    cw *= 1 - float(sm(160, 146, ba_ % 360)) * float(sm(56, 64, bd_))   # but not from behind the falls' cliff (build_village_cliffs.py)
    if cw > 0:
        ld = lake_d(x, z); q_ = max(ld - 4, 0)
        out_h = out_h * (1 - cw) + cw * min(out_h, FLOOR + .3 * float(sm(1.5, 5, ld)) + 1.3 * q_ * q_ / (q_ + 9) + (vnoise(np.array(x / 9.0), np.array(z / 9.0), 5) - .5) * 3 * min(1, q_ / 9))
    td = town_dist(x, z)
    if td < 10:   # level with the street's snowy ground (its top at y .12) round the town
        out_h = out_h * sm(0, 10, td) + (TH + (.105 if td > 0 else .06)) * (1 - sm(0, 10, td))   # under the street's edge: low enough not to z-fight
    ys = float(sm(SEAM, SEAM + 24, z))
    return yard_h(x, z) * (1 - ys) + out_h * ys - creek_cut(x, z), lat, i
# ------------------------------------------------------------ the lane down to the far village (Kevin: drive there from the lookout)
# It leaves the road's left side just past the lookout's fence, runs out along the valley's north rim, zigzags down the wall in
# two hairpins and meets the village lane at its signpost end (polar 32, 39). Heights follow the ground, smoothed, then capped to LANE_GRADE
# both ways so the car climbs it; the ground near it is cut and filled to match (height_at below).
LANE_W = 2.6                 # half its width
LANE_GRADE = .15
def bpolar(a, r): a = math.radians(a); return BASIN[0] + math.sin(a) * r, BASIN[1] + math.cos(a) * r
_lj = [C[LANE_J - 4, :2] - R[LANE_J - 4] * 2.9, C[LANE_J + 3, :2] - R[LANE_J + 3] * 5.0, np.array((38.0, 220.5))]
def bulb(a, r, rad, cw):   # a hairpin as a round bulb wider than the gap between its legs, so the car makes it in one sweep
    c = np.array(bpolar(a, r)); ar = math.radians(a); u = np.array((math.sin(ar), math.cos(ar)))
    t = np.array((math.cos(ar), -math.sin(ar))) if cw else np.array((-math.cos(ar), math.sin(ar)))
    return [tuple(c + rad * (u * math.cos(math.radians(th)) + t * math.sin(math.radians(th)))) for th in (-25, 30, 90, 150, 205)]
LCTRL = [tuple(p) for p in _lj] + [bpolar(-30, 63), bpolar(-18, 62), bpolar(-8, 61.5)] + bulb(4, 56.25, 9.5, True) + [   # out along the rim, the first hairpin
         bpolar(-14, 51), bpolar(-26, 51.5)] + bulb(-42, 46.25, 9.5, False) + [                                         # back along the wall, the second
         bpolar(-28, 41.5), bpolar(-10, 40), bpolar(8, 38.5), bpolar(22, 38.5), bpolar(32, 39.0)]                        # down onto the shelf to the signpost
def _resample(P):
    c = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); s_ = np.arange(0, c[-1], 1.0)
    return s_, np.stack([np.interp(s_, c, P[:, k]) for k in range(2)], axis=1)
LS, LC2 = _resample(np.array(catmull([(x, z, 0) for x, z in LCTRL], 24))[:, :2])
for _ in range(300): LC2[1:-1] = LC2[1:-1] * .5 + (LC2[:-2] + LC2[2:]) * .25   # smoothed: hairpins about 8 m round (the car turns in 4.2 at a crawl, 7 at 5 m/s)
LS, LC2 = _resample(LC2)
LT = np.gradient(LC2, axis=0); LT /= np.linalg.norm(LT, axis=1)[:, None]
LR = np.stack([-LT[:, 1], LT[:, 0]], axis=1)
_height_at0 = height_at
_lh = np.array([_height_at0(x, z)[0] for x, z in LC2])
_lh = np.array([(_lh * np.exp(-((LS - s) / 7.0) ** 2)).sum() / np.exp(-((LS - s) / 7.0) ** 2).sum() for s in LS])   # smoothed
_lt = _lh.copy()
_lend = _height_at0(*LC2[-1])[0]   # level with the village lane where it ends
_lh = np.maximum(np.minimum(_lh, C[LANE_J, 2] - (C[LANE_J, 2] - _lend) * LS / LS[-1]), _lend)   # an even fall from the start: cut through the rim, never climb it
_lh[-6:] = _lend
for _ in range(60):   # pin both ends (flush with the road's edge where it leaves), then cap the grade both ways until it settles
    _lh[:3] = C[LANE_J, 2] - .02
    for i in range(3, len(_lh)): _lh[i] = min(max(_lh[i], _lh[i - 1] - LANE_GRADE), _lh[i - 1] + LANE_GRADE)
    for i in range(len(_lh) - 2, 2, -1): _lh[i] = min(max(_lh[i], _lh[i + 1] - LANE_GRADE), _lh[i + 1] + LANE_GRADE)
print('lane profile (s, ground, lane):', ' '.join('%d:%.1f/%.1f' % (k, _lt[k], _lh[k]) for k in range(0, len(_lh), 10)))
LC = np.column_stack([LC2, _lh])
print('village lane %.0f m, %.1f to %.1f, steepest %.0f%%, deepest cut/fill %.1f m' % (LS[-1], _lh[0], _lh[-1],
      100 * np.abs(np.diff(_lh)).max(), np.abs(_lh - np.array([_height_at0(x, z)[0] for x, z in LC2])).max()))
def lane_near(x, z):   # (distance from the lane's centreline, its sample)
    d2 = (LC[:, 0] - x) ** 2 + (LC[:, 1] - z) ** 2; i = int(np.argmin(d2)); return math.sqrt(d2[i]), i
def height_at(x, z):
    h, lat, i = _height_at0(x, z)
    d2 = (LC[:, 0] - x) ** 2 + (LC[:, 1] - z) ** 2; j = int(np.argmin(d2)); d = math.sqrt(d2[j])
    if j < 4 or d > LANE_W + 14: return h, lat, i   # where it leaves, the road's own ground
    w = np.exp(-np.maximum(np.sqrt(d2) - d, 0) / 2.5) * np.exp(-d2 / 400)   # every leg near here, the nearest most: between two
    lh = float((w * LC[:, 2]).sum() / w.sum())                              # legs the ground slopes from one to the other, no step
    lh = lh * float(sm(LANE_W + .6, LANE_W + 4, d)) + LC[j, 2] * (1 - float(sm(LANE_W + .6, LANE_W + 4, d)))   # level across the lane itself
    k = float(sm(LANE_W + 14, LANE_W + .6, d))
    edge = (wR(S[i]) if lat > 0 else wL(S[i])) + 2.6; k *= max(float(sm(edge, edge + 3.5, abs(lat))), float(sm(LANE_W + 2, LANE_W + .6, d)))   # the main road keeps the ground under it: the lane, ten metres lower just past it, drew it down and the road hung over a hollow
    return h * (1 - k) + (lh - .08 - .07 * float(sm(LANE_W + .3, LANE_W - .2, d)) * (1 - float(sm(LS[-1] - 8, LS[-1] - 2, LS[j])))) * k, lat, i   # deeper under the lane: room for tyre tracks
# ------------------------------------------------------------ side roads (Christian: branching roads off the long road, not into town)
# Three junctions off the road, each a T with a stop line and a STOP sign on the side road: two stems end in a second T on a
# through road that runs between two places, one road runs straight to its place. Every road ends in a round turnaround (a pad).
# Asphalt like the road's (Road_surface* gets the street's texture), yellow centre dashes, plowed banks; heights follow the
# ground, smoothed and capped to SPUR_GRADE, and the ground is cut and filled to them (height_at below).
SPUR_W, SPUR_GRADE, PAD_R = 2.6, .12, 7.0
def _main_pt(s, lat): i = int(s); return tuple(C[i, :2] + R[i] * lat)
SPUR_DEF = [   # name, Godot (x, z) waypoints, pad at the start, pad at the end; through roads first (the stems end on them)
    ('hollow', [(-72, 128), (-60, 121), (-46, 120), (-33, 129), (-24, 142), (-19, 154), (-23, 167), (-31, 181), (-33, 196), (-40, 210)], True, True),
    ('birch', [(18, 398), (31, 400), (45, 404), (58, 405), (70, 412), (74, 428), (67, 444), (57, 458), (48, 470),   # past the old farm, the syrup mill's lot, then west and up to the mine
               (34, 477), (14, 477), (-10, 482), (-45, 490), (-85, 496), (-125, 499), (-155, 503), (-176, 506)], True, True),
    ('stemA', [_main_pt(110, 1.5), _main_pt(110, 7.0), (8, 162), (-5, 158), 'hollow'], False, False),
    ('stemB', [_main_pt(385, 1.5), _main_pt(385, 7.0), (65, 391), 'birch'], False, False),
    # the carnival's road (it was the roadside sauna's): past the fairground's gate to the balloon field
    ('fair', [_main_pt(330, -1.5), _main_pt(330, -7.0), (30, 338), (44, 332), (58, 328), (74, 324), (92, 325), (112, 332), (130, 346), (140, 364), (143, 384), (143, 404), (145, 424), (148, 442), (152, 456)], False, True),
    # the high pass: west off the road 20 m after the bridge, then four switchback legs up the mountain's flank (mount()) to the saddle
    ('pass', [_main_pt(280, 1.5), _main_pt(280, 7.0), (-30, 314), (-47, 319), (-61, 328), (-70, 347), (-74, 368),   # north of the creek (z 291-296 here)
              (-80, 378), (-90, 376), (-94, 364), (-96, 340), (-104, 300), (-110, 276),
              (-118, 266), (-128, 268), (-132, 280), (-136, 305), (-142, 340),
              (-150, 352), (-160, 350), (-164, 338), (-168, 320), (-174, 308)], False, True),
]
SITES = json.load(open(os.path.join(HERE, '..', '..', 'godot', 'data', 'map_sites.json'), encoding='utf8'))['sites']   # levelled lots off the side roads
LOT_LEVEL = {st['road']: st['level'] for st in SITES.values() if 'level' in st}   # a lot off a road's first turnaround may say how high that is (the ski hill's, so its slope is no wall)
PULLOUTS = {'pass': [95.0, 205.0]}   # s along a side road: a level pull-out off its downhill side, for the view
GALLERY = (290.0, 318.0)             # s along the pass road: a timber snow gallery (avalanche shed) over a straight stretch
SPUR_SIGN = {'stemA': ('PINE HOLLOW', 'SKI HILL', 'CABINS'), 'stemB': ('BIRCH HILL', 'RIDGE VIEW', 'MINE'), 'fair': ('CARNIVAL',), 'pass': ('HIGH PASS',)}
SPURS = {}
_h_main = height_at
def _smooth_heights(P, s_):
    h = np.array([_h_main(x, z)[0] for x, z in P])
    return np.array([(h * np.exp(-((s_ - s) / 7.0) ** 2)).sum() / np.exp(-((s_ - s) / 7.0) ** 2).sum() for s in s_])
def spur_heights(gh_, pins, G=SPUR_GRADE):   # follow the ground, hold the pinned samples, never steeper than G
    h = gh_.copy()
    for k, v in pins.items(): h[k] = v
    for _ in range(120):
        for i in range(1, len(h)):
            if i not in pins: h[i] = min(max(h[i], h[i - 1] - G), h[i - 1] + G)
        for i in range(len(h) - 2, -1, -1):
            if i not in pins: h[i] = min(max(h[i], h[i + 1] - G), h[i + 1] + G)
    return h
for name, pts, pad0, pad1 in SPUR_DEF:
    end = None
    if isinstance(pts[-1], str):   # a stem: its last point is where it meets that through road, entering square to it
        th = SPURS[pts[-1]]; q = np.array(pts[-2], float)
        j = int(np.argmin(((th['C'][:, :2] - q) ** 2).sum(1))); end = (th, j)
        sd = 1.0 if (q - th['C'][j, :2]) @ th['R'][j] > 0 else -1.0
        pts = pts[:-1] + [tuple(th['C'][j, :2] + th['R'][j] * sd * 7.0), tuple(th['C'][j, :2] - th['R'][j] * sd * .5)]   # past the centre: resampling trims up to 2 m, and the stem must end under the through road, never short of it
    P = np.array([(float(x), float(z)) for x, z in pts])
    s_, P2 = _resample(np.array(catmull([(x, z, 0) for x, z in P], 24))[:, :2])
    fix = np.zeros(len(P2), bool); fix[[0, -1]] = True
    if not pad0: fix[:6] = True   # a stem leaves the road square: its first metres stay put
    if end: fix[-6:] = True       # and meets the through road square
    for _ in range(60):
        nw = P2.copy(); nw[1:-1] = P2[1:-1] * .5 + (P2[:-2] + P2[2:]) * .25; P2 = np.where(fix[:, None], P2, nw)
    s_, P2 = _resample(P2)
    t_ = np.gradient(P2, axis=0); t_ /= np.linalg.norm(t_, axis=1)[:, None]; r_ = np.stack([-t_[:, 1], t_[:, 0]], axis=1)
    h = _smooth_heights(P2, s_); gh_ = h.copy(); L = s_[-1]
    pins = {}
    if pad0: pins.update({k: LOT_LEVEL.get(name, float(gh_[:8].mean())) for k in range(8)})
    if pad1 and not end: pins.update({len(h) - 1 - k: float(gh_[-8:].mean()) for k in range(8)})
    if not pad0: pins.update({k: float(C[int(np.argmin(((C[:, :2] - P2[0]) ** 2).sum(1))), 2]) - .02 for k in range(4)})
    if not pad0 and pad1 and not end:   # a turnaround the grade cannot reach from the road (the pass's saddle): as high as it can
        reach = SPUR_GRADE * .86 * (L - 12 - 11 * len(PULLOUTS.get(name, [])))
        for k in range(8): pins[len(h) - 1 - k] = min(max(pins[len(h) - 1 - k], pins[0] - reach), pins[0] + reach)
    if end:   # meet the through road at a height this stem can climb to; lower or raise the through road there if it must
        th, j = end; reach = SPUR_GRADE * .8 * (L - 8)
        hf = min(max(float(th['C'][j, 2]), pins[0] - reach), pins[0] + reach)
        if abs(hf - th['C'][j, 2]) > .01:
            th['pins'].update({k: hf for k in range(max(j - 3, 0), min(j + 4, len(th['S'])))})
            th['C'][:, 2] = spur_heights(th['gh_'], th['pins'])
        pins.update({len(h) - 1 - k: hf - .02 for k in range(4)})
    h = spur_heights(gh_, pins, SPUR_GRADE * (.88 if name in PULLOUTS else 1.0))   # gentler first: the pull-outs' level stretches need the slack
    xpads = []
    for po in PULLOUTS.get(name, []):   # level 11 m round each pull-out, then the grade carries on either side
        j = int(po); pins.update({k: float(h[j]) for k in range(j - 5, j + 6)})
    if name in PULLOUTS: h = spur_heights(gh_, pins)
    for po in PULLOUTS.get(name, []):
        j = int(po); dn = 1.0 if _h_main(*(P2[j] + r_[j] * 14))[0] < _h_main(*(P2[j] - r_[j] * 14))[0] else -1.0   # the downhill side
        xpads.append((P2[j] + r_[j] * dn * (SPUR_W + PAD_R - 3.4), float(h[j]), r_[j] * dn))
    def W(s, L=L, a=not pad0, b=bool(end)):   # flared into a bell mouth where it meets another road
        return SPUR_W + 3.0 * (float(sm(8, 0, s)) if a else 0) + 3.0 * (float(sm(L - 8, L, s)) if b else 0)
    SPURS[name] = dict(C=np.column_stack([P2, h]), R=r_, T=t_, S=s_, W=W, L=L, pad0=pad0, pad1=pad1, end=end, mouths=[], gh_=gh_, pins=pins,
                       start_main=not pad0, xpads=xpads)
    print('spur %s %.0f m, %.1f to %.1f, steepest %.0f%%, deepest cut/fill %.1f m' % (name, L, h[0], h[-1],
          100 * np.abs(np.diff(h)).max(), np.abs(h - gh_).max()))
for name, sp in SPURS.items():
    if sp['end']:   # the through road opens its bank where the stem comes in
        th, j = sp['end']; sd = 1 if (sp['C'][-6, :2] - th['C'][j, :2]) @ th['R'][j] > 0 else -1
        th['mouths'].append((float(th['S'][j]), sd))
def spur_pads(sp):   # (centre, height) of its turnarounds, then its pull-outs
    out = []
    if sp['pad0']: out.append((sp['C'][0, :2], float(sp['C'][0, 2])))
    if sp['pad1']: out.append((sp['C'][-1, :2], float(sp['C'][-1, 2])))
    return out + [(c, hp) for c, hp, _i in sp.get('xpads', [])]
def pad_into(sp, k_):   # the way you drive into pad k_ (a pull-out: sideways off the road)
    ne = int(sp['pad0']) + int(sp['pad1'])
    if k_ >= ne: return sp['xpads'][k_ - ne][2]
    return -sp['T'][0] if (k_ == 0 and sp['pad0']) else sp['T'][-1]
def pad_gap(sp, k_):   # degrees each side of the way in that the pad's bank stays open
    if k_ >= int(sp['pad0']) + int(sp['pad1']): return 80.0   # a pull-out opens along the road
    return math.degrees(math.asin(min(1.0, (SPUR_W + 2.4) / PAD_R)))
# a site's lot: level with its road where they meet, and the road's bank open along the lot's front
for nm_, st in SITES.items():
    sp = SPURS[st['road']]; q = np.array((st['x'], st['z'])); d_ = np.linalg.norm(sp['C'][:, :2] - q, axis=1); j = int(np.argmin(d_))
    st['h'] = float(sp['C'][j, 2]); st['s'] = float(sp['S'][j]); sd = 1 if (q - sp['C'][j, :2]) @ sp['R'][j] > 0 else -1
    st['pad'] = sp['C'][-1, :2] if j > len(d_) - 12 else sp['C'][0, :2] if sp['pad0'] and j < 12 else None   # it opens off one of the road's turnarounds
    if st['pad'] is None: sp['mouths'].append((st['s'], sd))
    print('site %s: height %.1f, %.1f m from its road (s %.0f), ground there %.1f' % (nm_, st['h'], d_[j] - st['r'], st['s'], _h_main(*q)[0]))
LOT_EASE = 26.0   # metres a lot's ground takes to ease back to the hillside, unless map_sites.json gives it its own `ease` for the uphill side
def lot_slope(x, z, h):   # the hillside above a lot with its own `ease`, cut to a long slope down to it; laid before the side roads, which may be nearer
    for st in SITES.values():
        d = math.hypot(x - st['x'], z - st['z']) - st['r']
        if 'ease' in st and d < st['ease'] and h > st['h']: k = float(sm(st['ease'], .6, d)); h = h * (1 - k) + (st['h'] - .08) * k
    return h
def site_near(x, z): return min(((math.hypot(x - st['x'], z - st['z']) - st['r'], st['h'], SPURS[st['road']]) for st in SITES.values()), key=lambda t: t[0])
def spur_near(x, z):   # (distance past its edge, height there, spur, sample) for the nearest side road or turnaround
    best = (1e9, 0.0, None, 0); lo = 1e9
    for sp in SPURS.values():
        d2 = (sp['C'][:, 0] - x) ** 2 + (sp['C'][:, 1] - z) ** 2; j = int(np.argmin(d2)); d = math.sqrt(d2[j]) - sp['W'](sp['S'][j])
        if d < best[0]: best = (d, float(sp['C'][j, 2]), sp, j)
        lo = min(lo, float(sp['C'][j, 2])) if d < 4 else lo
        for c, hp in spur_pads(sp):
            d = math.hypot(x - c[0], z - c[1]) - PAD_R
            if d < best[0]: best = (d, hp, sp, -1)
            lo = min(lo, hp) if d < 4 else lo
    d, hp, sp = site_near(x, z)
    if d < best[0]: best = (d, hp, sp, -2)   # -2: a lot
    # where two roads meet, the ground lies under the lower one (the joining road dips onto it), never up through the asphalt
    return (best[0], min(best[1], lo), best[2], best[3])
_lane_near0 = lane_near
def lane_near(x, z):   # the village lane or a side road, measured as if it were the lane (its edge at LANE_W)
    d, i = _lane_near0(x, z); e = spur_near(x, z)[0] + LANE_W
    return (min(d, e), i)
_h_lane = height_at
def height_at(x, z):
    h, lat, i = _h_lane(x, z)
    edge = (wR(S[i]) if lat > 0 else wL(S[i])) + 2.6
    d, sh, sp, j = spur_near(x, z)
    if abs(lat) <= edge:   # the road and its shoulders keep their own ground, but never up through a side road's asphalt
        return (min(h, sh - .08) if sp is not None and d < 1.0 and abs(lat) > edge - 2.6 else h), lat, i
    h = lot_slope(x, z, h)
    if sp is None or d > (LOT_EASE if j == -2 else 16): return h, lat, i
    if j == -2:   # a lot: level inside, a long soft slope round it
        k = float(sm(LOT_EASE, .6, d)) * float(sm(edge, edge + 6, abs(lat))); return h * (1 - k) + (sh - .08) * k, lat, i
    if sp['start_main']:   # across the main road from a side road's mouth: the ground as it was
        if 'side' not in sp:
            q = sp['C'][8, :2]; m = int(np.argmin(((C[:, :2] - q) ** 2).sum(1))); sp['side'] = 1.0 if (q - C[m, :2]) @ R[m] > 0 else -1.0
        if lat * sp['side'] < 0 and (j == -1 or sp['S'][j] < 25):   # across the main road: as before, gently toward it (a flatter verge)
            k = float(sm(16, .6, d)); return h * (1 - k) + (sh - .08) * k, lat, i
    if j == -1: d -= 6.0   # a turnaround sits in a clearing: level well past its edge
    # off the side road the ground eases out of the main road's shoulder over 6 m (no step at the shoulder's edge); under
    # the side road and just beside it, it follows the side road
    k = max(float(sm(16, .6, d)) * float(sm(edge, edge + 6, abs(lat))), float(sm(1.5, 0, d)))
    sh = sh + (float(C[i, 2]) - sh) * float(sm(edge + 3, edge, abs(lat)))   # by the main road, its height (as the side road's own asphalt does)
    return h * (1 - k) + (sh - .08) * k, lat, i
# the snow gallery (GALLERY) is dug into the hillside: behind its uphill crib the slope is filled up to the roof, so the roof's
# snow runs on into the hill; past each portal a stone wing wall holds the fill and it eases down to the slope as it was
_gsp = SPURS['pass']
def gal_up(i):   # +1 when the hillside rises on the pass road's right at sample i
    c = _gsp['C'][i, :2]; r = _gsp['R'][i]
    return 1.0 if _h_main(*(c + r * 14))[0] > _h_main(*(c - r * 14))[0] else -1.0
_gi = range(int(GALLERY[0]), int(GALLERY[1]) + 1)
GUP = 1.0 if sum(gal_up(i) for i in _gi) > 0 else -1.0
GW = SPUR_W + .55          # the posts and crib stand this far out from the centreline
GH_UP, GH_DN = 4.6, 4.0    # the roof's underside over the road on the uphill and downhill side
GWING = 7.0                # the wing walls run this far past each portal
_gj = np.arange(int(GALLERY[0]) - 14, int(GALLERY[1]) + 15)
def gal_fill(s, u):   # the fill's height over the asphalt, u m behind the crib's face, s along the road (weight, height)
    along = float(sm(GALLERY[0] - 1 - GWING, GALLERY[0] - 1, s) * sm(GALLERY[1] + 1 + GWING, GALLERY[1] + 1, s))
    return float(sm(.9, 3.2, u) * sm(18, 11, u)) * float(sm(.02, .2, along)), .4 + (GH_UP + .35) * along + .3 * max(u - 3, 0)
_h_spur = height_at
def height_at(x, z):
    h, lat, i = _h_spur(x, z)
    d2 = (_gsp['C'][_gj, 0] - x) ** 2 + (_gsp['C'][_gj, 1] - z) ** 2; k = int(np.argmin(d2))
    if d2[k] > 20 ** 2: return h, lat, i
    j = int(_gj[k]); u = GUP * float((np.array((x, z)) - _gsp['C'][j, :2]) @ _gsp['R'][j]) - GW
    w, top = gal_fill(float(_gsp['S'][j]), u)
    if w <= 0: return h, lat, i
    return h + max(float(_gsp['C'][j, 2]) + top - h, 0.0) * w, lat, i
# Maplewood Falls' wild rivers (falls_course.py): their beds are dug here, banks no steeper than a keeper can climb; where the ground
# lies under the water's line it is raised to hold it. Behind the town's ridge the ground stays up to the spring's banks.
sys.path.insert(0, HERE)
import falls_course as FC_
import town_map_ridge as TMR
_h_open = height_at
def height_at(x, z):   # the lots along the way into town lie level with each other, a step above the road
    h, lat, i = _h_open(x, z); s = float(S[i]); a = abs(lat)
    if s < 460 or a > 34 or math.hypot(x - C[i, 0], z - C[i, 1]) > a + 3: return h, lat, i
    k = float(sm(479, 485, s) if lat > 0 else sm(463, 469, s)) * float(sm(5.4, 8.2, a) * sm(32, 21, a))
    return h * (1 - k) + (float(C[i, 2]) + .32 + .05 * math.sin(x * .8) * math.sin(z * .7)) * k, lat, i
_h_dry = height_at
_RUNP = np.concatenate([P[::2] for P, _w in FC_.RUNS])
def run_d(x, z): return float(np.sqrt(((_RUNP[:, 0] - x) ** 2 + (_RUNP[:, 1] - z) ** 2).min()))   # how far the nearest wild river is
def under_cliff(x, z, h):   # the ground stays behind the village's cliff (build_village_cliffs.py rock): it bulged out through the bay by the falls
    r = math.hypot(x - BASIN[0], z - BASIN[1]); a = math.degrees(math.atan2(x - BASIN[0], z - BASIN[1]))
    if not (20 < a < 158 and 62 < r < 96): return h
    u = math.radians(a - FC_.V_ANG) * 67; calm = math.exp(-(u / 13) ** 2); e = 24 * (float(sm(37, 20, a)) + float(sm(141, 158, a)))
    r0 = 66.6 + e + 2.6 * math.exp(-(u / 9.5) ** 2) + (1 - calm) * (2.4 * math.sin(u * .062 + .6) + 1.5 * math.sin(u * .17 + 2)); k = float(sm(0, 8, e)); g = _h_dry(*FC_.polar(a, 63))[0] * (1 - k) + _h_dry(*FC_.polar(a, r0 - 1))[0] * k   # from the level shore: nearer the wall the ground had begun to climb, and that shelf showed in the rock's hollows. At its ends the wall draws back into the hill, and so does the ground
    return min(h, max(-17.0, g) + max(r - r0 - 4, 0) * 2.3)
def dig(x, z, h):
    lx, lz = town_local(x, z)
    if lz < -84 and lx < 110: h = max(h, TH + .12 + TMR.crest(lx) * float(sm(30, 13, abs(lx - 50))) * float(sm(-122, -100, lz)))
    h = under_cliff(x, z, h)
    if run_d(x, z) > 60: return h
    bd = math.hypot(x - BASIN[0], z - BASIN[1]); d, y, w = FC_.run_near(x, z); low = bd < 72
    if low:
        pr, pw = FC_.V_POOL; c = FC_.polar(FC_.V_ANG, pr); e = math.hypot(x - c[0], z - c[1])
        if e - pw < d - w: d, y, w = e, FC_.V_POOL_Y, pw
        if bd < 24.5: return h
    bank = y + .28 + max(d - w - .7, 0) * (.30 if low else .42)
    bed = y - .75; k = float(sm(w + .9, w - .4, d))
    h = min(h, bank)
    if not low and d < w + 14 and bd > 79:   # behind the cliff's face: nearer, this ground stood out through the rock
         h = max(h, y + .3 - max(d - w - 4.5, 0) * .5)
    h = h * (1 - k) + min(h, bed) * k
    e = math.hypot((x - 373) / 21, (z - 643) / 23)   # the great falls' pool (build_falls.py FallsPool): its bed, and a shore all round but where the rivers leave
    if e < 1.5:
        if e > 1.04 and d > w + 1: h = max(h, FC_.POOL_Y + .35 - max(e - 1.15, 0) * 11)
        k = float(sm(1.14, 1.0, e)); h = h * (1 - k) + min(h, FC_.POOL_Y - 1.4) * k
    return h
def height_at(x, z):
    h, lat, i = _h_dry(x, z)
    return dig(x, z, h), lat, i
TOWN_W = [TE + lx * T[-1] + lz * np.array([-T[-1, 1], T[-1, 0]]) for lx in TOWN_X for lz in TOWN_Z]   # the town's corners, world
XOLD = -70.0   # the terrain's west edge before the high pass (the woods, creek and scatter keep to it)
xs0, xs1 = XW, math.ceil(max(C[:, 0].max() + 70, BASIN[0] + BASIN_R + 14, max(p[0] for p in TOWN_W) + 40) / 2) * 2
zs0, zs1 = SEAM, max(C[:, 1].max() + 70, max(p[1] for p in TOWN_W) + 40)
GR = 2.0
nx, nz = int((xs1 - xs0) / GR) + 1, int((zs1 - zs0) / GR) + 1
_jp = lambda n: os.path.join(os.path.dirname(os.path.abspath(__file__)), n)
_cover = {tuple(q) for q in json.load(open(_jp('bowl_cover.json')))} if os.path.exists(_jp('bowl_cover.json')) else set(); _bg = np.zeros((101, 101))   # the village bowl's rock (build_village_bowl.py): the snow under it sinks out of its way, or it stood through every joint
hv = np.zeros((nx, nz)); dv = np.zeros((nx, nz)); verts = []
for i in range(nx):
    for j in range(nz):
        x, z = xs0 + i * GR, zs0 + j * GR
        h, _lat, k = height_at(x, z); hv[i, j] = h; dv[i, j] = math.hypot(x - C[k, 0], z - C[k, 1])
        lx, lz = town_local(x, z)
        if lx > TOWN_X[0] + 1 and abs(lz) < 9: h -= .2   # sunk where it runs on under the street: it came up through the asphalt
        if bool(math.hypot(x - BASIN[0], z - BASIN[1]) < 90): h -= .9 * float(sm(1.0, 4.5, -lake_d(x, z)))   # the lakebed: 7 cm down, its snow showed in every wave's trough
        _i, _j = round((x - BASIN[0]) / 2) + 50, round((BASIN[1] - z) / 2) + 50
        if 0 <= _i < 101 and 0 <= _j < 101:
            _bg[_i, _j] = h
            if (_i, _j) in _cover: h -= 3.6
        verts.append(B(x, z, h))
json.dump(_bg.round(3).tolist(), open(_jp('bowl_ground.json'), 'w'), separators=(',', ':'))
faces, far, valley = [], [], []
NEAR = 26.0   # terrain this close to the road gets a collider (Road_terrain); the rest is Road_terrainfar, looks only
for i in range(nx - 1):
    for j in range(nz - 1):
        lx, lz = town_local(xs0 + (i + .5) * GR, zs0 + (j + .5) * GR)
        if TOWN_X[0] + 2.5 < lx < TOWN_X[1] - 2.5 and TOWN_Z[0] + 2.5 < lz < TOWN_Z[1] - 2.5: continue   # the town has its own ground; ours runs on under its edge (no seam)
        a, b, c, d = i * nz + j, (i + 1) * nz + j, (i + 1) * nz + j + 1, i * nz + j + 1
        # blender y = -gz, so +j runs toward -y: wind (a, d, c, b) to face up
        cx, cz = xs0 + (i + .5) * GR, zs0 + (j + .5) * GR
        if min(dv[i, j], dv[i + 1, j], dv[i, j + 1], dv[i + 1, j + 1]) < NEAR: faces.append((a, d, c, b))
        elif lane_near(cx, cz)[0] < 24 or math.hypot(cx - BASIN[0], cz - BASIN[1]) < BASIN_R + 6 or lake_d(cx, cz) < 12: valley.append((a, d, c, b))   # you can drive down there
        else: far.append((a, d, c, b))
for nm, fl in (('Road_terrain', faces), ('Road_terrainvalley', valley), ('Road_terrainfar', far)):
    me = bpy.data.meshes.new(nm); me.from_pydata(verts, [], fl); me.update()
    terr = bpy.data.objects.new(nm, me); coll().objects.link(terr); me.materials.append(ground)
    objs.append(terr)
# the upland between the terrain's east edge and the falls' mountain: the rise the apron would make there (mountain_road.gd _apron), but ours, so
# the rivers can run in it. A coarser grid; its west edge is the terrain's own.
UG, UX1, UZ0, UZ1 = 4.0, 524.0, 120.0, 772.0
_un, _um = int((UX1 - (xs0 + (nx - 1) * GR)) / UG) + 1, int((UZ1 - UZ0) / UG) + 1; _ux0 = xs0 + (nx - 1) * GR
_ez = np.array([zs0 + j * GR for j in range(nz)]); _eh = hv[-1]
_es = np.array([(_eh * np.exp(-((_ez - (UZ0 + j * UG)) / 14.0) ** 2)).sum() / np.exp(-((_ez - (UZ0 + j * UG)) / 14.0) ** 2).sum() for j in range(_um)])
def upland(x, z):
    dd = x - _ux0; j = (z - UZ0) / UG; g = float(sm(0, 60, dd)); e = float(np.interp(z, _ez, _eh)); f = float(np.interp(j, range(_um), _es))
    h = e * (1 - float(sm(0, 40, dd))) + f * float(sm(0, 40, dd)) + .06 * dd * g + g * (1.7 * math.sin(x * .031 + z * .017) * math.sin(z * .027 - x * .011) + .8 * math.sin(x * .09 + 1) * math.sin(z * .075))
    m = math.hypot(x - FC_.MX, z - FC_.MZ); h = h + (max(h, 30.0) - h) * float(sm(190, 120, m))
    return dig(x, z, h) if dd > 0 else e
def _up(o):
    for p_ in o.data.polygons:
        if p_.normal.z < 0: p_.flip()
    return o
_uv = [B(_ux0 + i * UG, UZ0 + j * UG, upland(_ux0 + i * UG, UZ0 + j * UG)) for i in range(_un) for j in range(_um)]
_uf = [(i * _um + j, i * _um + j + 1, (i + 1) * _um + j + 1, (i + 1) * _um + j) for i in range(_un - 1) for j in range(_um - 1)]
objs.append(_up(mesh_of('Road_terrainupland', _uv, _uf, ground)))
# the wild rivers' banks: a soft lip of snow each side of the water, over the coarse ground, its outer edge tucked under it
from mathutils.bvhtree import BVHTree as _BVH
_gt = [_BVH.FromPolygons([tuple(v) for v in vv], ff) for vv, ff in ((verts, faces + far + valley), (_uv, _uf))]
def _gy(x, z): return max([r_[0].z for r_ in (t_.ray_cast(Vector(B(x, z, 200)), Vector((0, 0, -1))) for t_ in _gt) if r_[0]] or [-1e9])
_bv, _bf = [], []
for _P, _w in FC_.RUNS[:2]:
    _t = np.gradient(_P[:, :2], axis=0); _t /= np.linalg.norm(_t, axis=1)[:, None]; _n = np.stack([-_t[:, 1], _t[:, 0]], 1)
    for sd in (-1, 1):
        b0 = len(_bv)
        for k, p in enumerate(_P):
            wb = .35 * math.sin(k * .55 + sd) + .2 * math.sin(k * 1.27)
            for lat, dy in ((_w - .25 + wb, -.35), (_w - .1 + wb, .10), (_w + .45 + wb, .42 + .12 * math.sin(k * .9)), (_w + 1.5, .5 + .14 * math.sin(k * .5 + 2)), (_w + 3.0, .55), (_w + 5.0, None), (_w + 6.4, -9)):
                q = p[:2] + _n[k] * sd * lat; g = _gy(q[0], q[1]); y = p[2] + dy if dy is not None and dy > -1 else (max(g, p[2] + .2) + .06 if dy is None else g - .5)
                _bv.append(B(q[0], q[1], y))
        for k in range(len(_P) - 1):
            for c in range(6): a = b0 + k * 7 + c; _bf.append((a, a + 1, a + 8, a + 7))
objs.append(_up(mesh_of('Look_runbanks', _bv, _bf, ground)))
for p_ in objs[-1].data.polygons: p_.use_smooth = True
# the village lane: packed snow (mountain_road.gd puts it on shaders/snow_road.gdshader: wheel-polished bands, powder at the
# edges, sparkle; UV v is the lateral position), low plowed banks (none where it leaves the road), a log fence each side
LCL = (LC, LR, LS)
def _under_road(cl, i, lat):   # where it leaves, the part of the lane lying on the road's asphalt drops under it (no slab on the road)
    if cl[2][i] > 30: return 0.0
    g = cl[0][i, :2] + cl[1][i] * lat; d2 = ((C[:, :2] - g) ** 2).sum(1); j = int(np.argmin(d2))
    lat_r = float((g - C[j, :2]) @ R[j]); w = wR(S[j]) if lat_r > 0 else wL(S[j])
    return -.2 * float(sm(w + 1.2, w + .1, abs(lat_r)))   # tucked under well past the asphalt's edge, so no corner of it pokes through
objs.append(sweep('Road_lane', lambda i: [(x, _under_road(LCL, i, x)) for x in (-LANE_W, -1.6, -.8, 0, .8, 1.6, LANE_W)], PACK, cl=LCL, uv=True))   # the collider (hidden)
# what you see: the same strip, fine enough (25 cm along, 8.7 cm across) for snow_road.gdshader to press tyre tracks into it
LSf = np.arange(0, LS[-1], .25)
LCf = np.stack([np.interp(LSf, LS, LC[:, k]) for k in range(3)], axis=1)
LRf = np.stack([np.interp(LSf, LS, LR[:, k]) for k in range(2)], axis=1); LRf /= np.linalg.norm(LRf, axis=1)[:, None]
_lats = np.linspace(-LANE_W, LANE_W, 61)
def _lane_end(s): return float(sm(LS[-1] - 8, LS[-1], s))   # the last metres: the lane sinks into the village's snow (no edge)
objs.append(sweep('Look_lanesnow', lambda i: [(float(x), -.1 * _lane_end(LSf[i]) * (1 - .4 * (abs(x) / LANE_W) ** 2) + _under_road((LCf, LRf, LSf), i, float(x))) for x in _lats], PACK, cl=(LCf, LRf, LSf), uv=True))
for sd in (-1, 1):
    def lbprof(i, sd=sd):
        bh = .55 * bank_h(LS[i] + 50, sd) * float(sm(6, 14, LS[i])) * float(sm(LS[-1], LS[-1] - 12, LS[i]))   # grows from nothing at the road, sinks into the village's snow at the end
        prof = [(sd * (LANE_W + .1 + o), dz * bh - .06) for o, dz in BERM]
        return prof if sd > 0 else prof[::-1]
    objs.append(sweep('Road_laneberm', lbprof, SNOW, s0=5, cl=LCL))
# the side roads: asphalt (Road_surface_* gets the street's texture and a collider), where one meets another its asphalt dips
# 3 cm under the other's so they never fight; yellow centre dashes, a white stop line where each stem meets a road; plowed
# banks that grow out of a mouth and open where a stem comes in; round turnarounds at the ends with a bank round them
def _road_h(Cs, Ts, j, g):   # a road's asphalt height at Godot point g, by its sample j (flat across, straight between samples)
    t = float((g - Cs[j, :2]) @ Ts[j]); k = min(max(j + (1 if t > 0 else -1), 0), len(Cs) - 1)
    return float(Cs[j, 2] + (Cs[k, 2] - Cs[j, 2]) * abs(t) / max(float(np.linalg.norm(Cs[k, :2] - Cs[j, :2])), 1e-6))
def _under_sp(sp, i, lat):
    """Where a side road meets another road it lies on that road's own slope, 2.5 cm under it (no step, no crease, no
    fighting), easing back to its own height over the 2 m past the other road's edge."""
    g = sp['C'][i, :2] + sp['R'][i] * lat; own = float(sp['C'][i, 2]); dz = 0.0
    if sp['start_main'] and sp['S'][i] < 18:
        j = int(np.argmin(((C[:, :2] - g) ** 2).sum(1))); lr = float((g - C[j, :2]) @ R[j]); w = wR(S[j]) if lr > 0 else wL(S[j])
        k = float(sm(w + 2.0, w + .3, abs(lr))); dz = k * (_road_h(C, T, j, g) - .025 - .06 * float(sm(w, w - 1.0, abs(lr))) - own)
    if sp['end'] and sp['S'][i] > sp['L'] - 18:
        th = sp['end'][0]; j = int(np.argmin(((th['C'][:, :2] - g) ** 2).sum(1))); lr = float((g - th['C'][j, :2]) @ th['R'][j]); w = th['W'](th['S'][j])
        k = float(sm(w + 2.0, w + .3, abs(lr))); dz = k * (_road_h(th['C'], th['T'], j, g) - .025 - .06 * float(sm(w, w - 1.0, abs(lr))) - own)
    return dz
def at_sp(sp, s, lat, dz=.018):   # Blender point s m along a side road, lat m to its right, just over its asphalt
    i = min(int(s), len(sp['S']) - 2); f = s - i
    c = sp['C'][i] * (1 - f) + sp['C'][i + 1] * f; r = sp['R'][i] * (1 - f) + sp['R'][i + 1] * f
    return B(c[0] + r[0] * lat, c[1] + r[1] * lat, c[2] + dz)
def strip_sp(v, f, sp, s0, s1, l0, l1, step=.35):
    t = s0
    while t < s1 - 1e-6:
        t1 = min(t + step, s1); n = len(v); v += [at_sp(sp, t, l0), at_sp(sp, t, l1), at_sp(sp, t1, l1), at_sp(sp, t1, l0)]; f.append((n, n + 1, n + 2, n + 3)); t = t1
def disc(name, c, h, r, m, n=32):   # a flat round turnaround, UVs laid flat (the town's asphalt tile, 8 m)
    v = [B(c[0], c[1], h)] + [B(c[0] + r * math.cos(k * math.tau / n), c[1] + r * math.sin(k * math.tau / n), h) for k in range(n)]
    f = [(0, 1 + (k + 1) % n, 1 + k) for k in range(n)]
    o = mesh_of(name, v, f, m)
    for p_ in o.data.polygons:
        if p_.normal.z < 0: p_.flip()
    lay = o.data.uv_layers.new(name='UVMap')
    for li, lp in enumerate(o.data.loops):
        co = o.data.vertices[lp.vertex_index].co; lay.data[li].uv = (co.x / 8.0, co.y / 8.0)
    return o
dv_, df_, wv_, wf_ = [], [], [], []
for name, sp in SPURS.items():
    cl = (sp['C'], sp['R'], sp['S'])
    objs.append(sweep('Road_surface_' + name, lambda i, sp=sp: [(float(x), _under_sp(sp, i, float(x))) for x in np.linspace(-sp['W'](sp['S'][i]), sp['W'](sp['S'][i]), 13)],
                      ASPH, cl=cl, uv=True))
    for k_, (c, hp) in enumerate(spur_pads(sp)): objs.append(disc('Road_surface_pad%s%d' % (name, k_), c, hp - .01, PAD_R, ASPH))
    L = sp['L']; a_ = PAD_R + 1 if sp['pad0'] else 8.0; b_ = L - (PAD_R + 1 if sp['pad1'] and not sp['end'] else 8.0)
    t = a_
    while t + 1.4 < b_:   # centre dashes, 1.4 m every 2.9 m like the road's
        strip_sp(dv_, df_, sp, t, t + 1.4, -.06, .06); t += 2.9
    if sp['start_main']: strip_sp(wv_, wf_, sp, 5.8, 6.2, -sp['W'](6.0) + .2, -.12, step=.4)   # stop line: the lane back toward the road
    if sp['end']: strip_sp(wv_, wf_, sp, L - 6.2, L - 5.8, .12, sp['W'](L - 6.0) - .2, step=.4)
    for sd in (-1, 1):   # the banks: from nothing at a mouth, open where a stem comes in, stopping at a turnaround's edge
        def sbprof(i, sd=sd, sp=sp):
            s_ = sp['S'][i]; k = 1.0
            if sp['start_main']: k *= float(sm(7, 16, s_))
            if sp['end']: k *= float(sm(sp['L'] - 10, sp['L'] - 19, s_))
            for sm_, sdm in sp['mouths']:
                if sdm == sd: k *= 1 - float(sm(sm_ - 17, sm_ - 9.5, s_) * sm(sm_ + 17, sm_ + 9.5, s_))
            bh = (.25 + .3 * float(vnoise(np.array((s_ + 90 * len(name)) / 9.0), np.array(sd * 3.1), 7))) * k   # smooth, gently uneven
            prof = [(sd * (sp['W'](s_) + .1 + o), dz * bh - .06) for o, dz in BERM]
            return prof if sd > 0 else prof[::-1]
        def sskip(s_, sd=sd, sp=sp):
            return (sp['pad0'] and s_ < PAD_R - .5) or (sp['pad1'] and not sp['end'] and s_ > sp['L'] - PAD_R + .5) \
                or any(abs(s_ - sm_) < 9.5 and sd == sdm for sm_, sdm in sp['mouths']) \
                or (sp['end'] and s_ > sp['L'] - 9) or (sp['start_main'] and s_ < 6) \
                or any(abs(s_ - po) < 8.5 and ((c - sp['C'][int(po), :2]) @ sp['R'][int(po)]) * sd > 0 for po, (c, _h, _i) in zip(PULLOUTS.get(name, []), sp['xpads']))   # open onto a pull-out
        objs.append(sweep('Road_spurberm_%s%d' % (name, sd + 1), sbprof, SNOW, cl=cl, skip=sskip))
    for k_, (c, hp) in enumerate(spur_pads(sp)):   # a bank round each turnaround, open where its road comes in
        into = pad_into(sp, k_)   # the way the road runs on into the pad
        a0 = math.atan2(-into[1], -into[0])   # the road comes in from this angle
        th_ = np.arange(0, 360.5, 3.0); ang = a0 - np.radians(th_)   # round clockwise, so its right is outward
        RC = np.stack([c[0] + PAD_R * np.cos(ang), c[1] + PAD_R * np.sin(ang), np.full(len(ang), hp)], axis=1)
        RT = np.gradient(RC[:, :2], axis=0); RT /= np.linalg.norm(RT, axis=1)[:, None]; RR = np.stack([-RT[:, 1], RT[:, 0]], axis=1)
        if (RR[0] @ (RC[0, :2] - c)) < 0: RR = -RR
        RS = np.arange(len(ang)) * PAD_R * math.radians(3.0)
        gap = pad_gap(sp, k_)
        def rprof(i, hp=hp, RS=RS):
            bh = .6 * bank_h(RS[i] + 40, 1)
            return [(.1 + o, dz * bh - .06) for o, dz in BERM]
        lots = [np.array((st['x'], st['z'])) - c for st in SITES.values() if st['pad'] is not None and np.linalg.norm(st['pad'] - c) < 1]
        def to_lot(s_, ang=ang, lots=lots):   # the side of the turnaround a lot opens off
            a = a0 - s_ / PAD_R; return any(math.cos(a) * q[0] + math.sin(a) * q[1] > .6 * np.linalg.norm(q) for q in lots)
        objs.append(sweep('Road_spurberm_%spad%d' % (name, k_), rprof, SNOW, cl=(RC, RR, RS), skip=lambda s_, RS=RS, gap=gap, a0=a0, to_lot=to_lot: math.degrees(s_ / PAD_R) < gap or math.degrees(s_ / PAD_R) > 360 - gap or to_lot(s_)))
objs += [mesh_of('Road_spurmarks', dv_, df_, DASH), mesh_of('Road_spurstop', wv_, wf_, EDGE)]

# ------------------------------------------------------------ guardrail, posts, signs: oriented boxes merged into one mesh each
def obox(v, f, c, fwd, size, up=(0, 0, 1)):
    fwd = Vector(fwd).normalized(); up = Vector(up); right = fwd.cross(up).normalized(); up2 = right.cross(fwd)
    sx, sy, sz = size   # across, along, up
    pts = []
    for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        pts.append(Vector(c) + right * (a * sx / 2) + fwd * (b * sy / 2) + up2 * (cc * sz / 2))
    n = len(v); v.extend(tuple(p) for p in pts)
    f.extend([(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)])
POSTW, SIGNW = mat('GuardPost', 0x6E5238, .8), mat('SignBoard', 0xEFE3C8, .7)
LAT = 3.45

# ------------------------------------------------------------ roadside dressing: wooden guardrails, marker poles, rock cuts,
# telephone poles. Low-poly pieces merged into one mesh per material. Road_* meshes get colliders (the rails, the rock faces);
# Look_* ones are looks only (mountain_road.gd moves them out of the Ground). Nothing sits inside the berms' inner foot (w + .15).
def rod(v, f, p0, p1, r0, r1, n=6, rot=0.0):   # a tapered n-sided log between two Blender points, capped
    p0, p1 = Vector(p0), Vector(p1); ax = (p1 - p0).normalized()
    u = ax.cross(Vector((0, 0, 1)) if abs(ax.z) < .9 else Vector((1, 0, 0))).normalized(); w = ax.cross(u)
    b = len(v)
    for p, r in ((p0, r0), (p1, r1)):
        for k in range(n):
            a = rot + k / n * math.tau; v.append(tuple(p + (u * math.cos(a) + w * math.sin(a)) * r))
    for k in range(n):
        k2 = (k + 1) % n; f.append((b + k, b + k2, b + n + k2, b + n + k))
    f.append(tuple(b + k for k in range(n))[::-1]); f.append(tuple(b + n + k for k in range(n)))
heading = np.unwrap(np.arctan2(T[:, 1], T[:, 0]))
KAP = np.convolve(np.gradient(heading), np.ones(9) / 9, mode='same')   # curvature (1/m), smoothed
def bend_side(i):   # the outside of the bend at sample i: -1 left, +1 right (turning toward R puts the outside on the left)
    dt = T[min(i + 3, len(T) - 1)] - T[max(i - 3, 0)]
    return -1 if dt @ R[i] > 0 else 1
RIDGE = (345.0, 445.0)
def rail_runs():   # (s0, s1, side): the steel stretch, the ridge's valley side, and the outside of every tight bend
    runs = [(STEEL[0], STEEL[1], -1), (RIDGE[0], RIDGE[1], -1)]
    on, s0 = False, 0
    for i in range(len(S)):
        tight = abs(KAP[i]) > 1 / 38 and 24 < S[i] < LEN - 45 and abs(S[i] - BRIDGE_S) > BRIDGE_HALF + 4 \
            and not (LOOK[0] - 8 < S[i] < LOOK[1] + 8)
        if tight and not on: on, s0 = True, S[i]
        if on and (not tight or i == len(S) - 1):
            on = False
            if S[i] - s0 > 8:
                sd = bend_side(int((s0 + S[i]) / 2))
                if not any(a - 6 < (s0 + S[i]) / 2 < b + 6 and sd == x for a, b, x in runs): runs.append((s0 - 5, S[i] + 5, sd))
    return runs
RAILS = rail_runs()
def has_rail(s, sd): return any(a <= s <= b and x == sd for a, b, x in RAILS) and not (sd < 0 and LANE_J - 8 < s < LANE_J + 16) and not in_mouth(s, sd, 12)   # the village lane's and side roads' mouths stay open
LOGW, LOGWD, RED = mat('RailLog', 0x6B4E33, .85), mat('RailLogDark', 0x50392A, .9), mat('PoleRed', 0xC23B2E, .6)
ROCKC, ROCKCD, ICICLE = mat('CutRock', 0x4A5260, .95), mat('CutRockDark', 0x353B46, .95), mat('Icicle', 0xD4E6F4, .25)
WIRE, INSUL = mat('Wire', 0x2A2A2E, .6), mat('Insulator', 0x5E9C86, .3)
prng = random.Random(41)
# wooden guardrails: log posts every 2.5 m on the berm, a rough adzed plank rail, snow along the top and on each post
pv, pf, qv, qf, sv_, sf_ = [], [], [], [], [], []
for a, b, sd in RAILS:
    i0, i1 = max(int(a), 1), min(int(b), len(S) - 2)
    for i in range(i0, i1):
        if on_bridge(S[i]) or in_mouth(S[i], sd, 12): continue
        w = (wR(S[i]) if sd > 0 else wL(S[i]))
        lat = sd * (LAT - 2.8 + w if railw(S[i]) > .5 and sd < 0 else w + .95)
        p0 = C[i, :2] + R[i] * lat; p1 = C[i + 1, :2] + R[i + 1] * lat
        h0, h1 = C[i, 2] + .66 + prng.uniform(-.02, .02), C[i + 1, 2] + .66
        d = Vector(B(p1[0], p1[1], h1)) - Vector(B(p0[0], p0[1], h0))
        c = (Vector(B(p0[0], p0[1], h0)) + Vector(B(p1[0], p1[1], h1))) / 2
        obox(qv, qf, c, d, (.07, d.length + .03, .2), up=(prng.uniform(-.04, .04), 0, 1))   # plank: a little crooked
        obox(sv_, sf_, c + Vector((0, 0, .125)), d, (.13, d.length + .02, .055))            # its snow
        if (i - i0) % 3 == 0 or i == i1 - 1 or in_mouth(S[i + 1], sd, 12):   # a post every ~3 m and at the end
            base = Vector(B(p0[0], p0[1], C[i, 2] - .35)); top = Vector(B(p0[0], p0[1], C[i, 2] + .86))
            top += Vector((prng.uniform(-.03, .03), prng.uniform(-.03, .03), 0))
            rod(pv, pf, base, top, .1, .085, 7, prng.uniform(0, 1))
            lump(sv_, sf_, top + Vector((0, 0, .03)), .1, prng, .45)
objs += [mesh_of('Road_rail', qv, qf, LOGW), mesh_of('Road_posts', pv, pf, LOGWD), mesh_of('Road_railsnow', sv_, sf_, SNOW)]
# the side roads' signs: a STOP sign where each stem meets a road, a yellow side-road warning on the road 25-40 m before each
# mouth (both ways), and fingerposts naming the places: one at each mouth on the road, two boards at each T up the hill
from mathutils import Matrix
FONT_DIR, _fonts = os.path.join(HERE, 'fonts'), {}
def text_mesh(V, F, txt, at, face, width, height, fnt='Bungee-Regular.ttf'):
    """`txt` standing up at Blender point `at`, readable from the side its Blender direction `face` points to, fit in width x height."""
    if fnt not in _fonts: _fonts[fnt] = bpy.data.fonts.load(os.path.join(FONT_DIR, fnt))
    cu = bpy.data.curves.new('Txt', 'FONT'); cu.body = txt; cu.font = _fonts[fnt]; cu.size = 1.0; cu.extrude = .002; cu.align_x = 'CENTER'; cu.resolution_u = 3
    tmp = bpy.data.objects.new('Txt', cu); coll().objects.link(tmp); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp); bpy.data.curves.remove(cu)
    xs, ys = [v.co.x for v in me.vertices], [v.co.y for v in me.vertices]
    k = min(width / (max(xs) - min(xs)), height / (max(ys) - min(ys)))
    a = math.atan2(face[0], -face[1])   # turns the text's -Y facing to `face`
    M = Matrix.Translation(Vector(at)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Diagonal((k, k, 1, 1)) \
        @ Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, 0))
    n = len(V); V.extend(tuple(M @ v.co) for v in me.vertices); F.extend(tuple(n + q for q in p_.vertices) for p_ in me.polygons)
    bpy.data.meshes.remove(me)
def plate(V, F, c, face, r, n, off, thick, rot0):   # a flat n-gon plate of radius r facing Blender `face`, `off` m in front of c
    face = Vector(face).normalized(); u = Vector((face.y, -face.x, 0)); w = Vector((0, 0, 1)); c = Vector(c) + face * off
    b = len(V)
    for d in (thick / 2, -thick / 2):
        for k in range(n):
            a = rot0 + k * math.tau / n; V.append(tuple(c + face * d + (u * math.cos(a) + w * math.sin(a)) * r))
    F.append(tuple(b + k for k in range(n))[::-1]); F.append(tuple(b + n + k for k in range(n)))
    for k in range(n): k2 = (k + 1) % n; F.append((b + k, b + k2, b + n + k2, b + n + k))
def gface(t): return Vector((float(t[0]), -float(t[1]), 0)).normalized()   # a Godot (x, z) direction in Blender
SPV, SPF, STV, STF, SWV, SWF, SBV, SBF, SYV, SYF, SKV, SKF, TXV, TXF, TKV, TKF, FBV, FBF = ([] for _ in range(18))
def sign_post(p, top):   # p: Blender ground point
    obox(SPV, SPF, (p[0], p[1], p[2] + top / 2 - .3), (0, 1, 0), (.07, .07, top + .3))
def stop_sign(gx, gz, h, face):
    p = (gx, -gz, h); sign_post(p, 2.5); c = (gx, -gz, h + 2.15)
    plate(SBV, SBF, c, face, .395, 8, .045, .012, math.radians(22.5))
    plate(SWV, SWF, c, face, .38, 8, .056, .01, math.radians(22.5))
    plate(STV, STF, c, face, .345, 8, .062, .01, math.radians(22.5))
    text_mesh(TXV, TXF, 'STOP', Vector(c) + Vector(face).normalized() * .07, face, .5, .17)
def warn_sign(gx, gz, h, face, branch):   # branch: the Blender direction the side road leaves toward
    p = (gx, -gz, h); sign_post(p, 2.5); c = Vector((gx, -gz, h + 2.1)); f = Vector(face).normalized()
    plate(SBV, SBF, c, face, .47, 4, .045, .012, math.pi / 2)
    plate(SKV, SKF, c, face, .45, 4, .056, .01, math.pi / 2)
    plate(SYV, SYF, c, face, .41, 4, .062, .01, math.pi / 2)
    u = Vector((f.y, -f.x, 0)); bd = 1 if Vector(branch) @ u > 0 else -1; fc = c + f * .07
    for q, size in ((fc, (.06, .012, .44)), (fc + u * bd * .1 + Vector((0, 0, .06)), (.2, .012, .06))):   # the road up the middle, the side road off it
        obox(TKV, TKF, q, f, (size[0], size[1], size[2]))
def finger(p, point, names, ys=(1.95, 1.55)):   # boards pointing along Blender `point` (and the way back for a second name)
    sign_post(p, 2.25); pt = Vector(point).normalized(); fc = Vector((pt.y, -pt.x, 0))
    for (nm, dirn), y in zip(names, ys):
        d = pt * dirn; c = Vector(p) + Vector((0, 0, y)) + d * .78
        obox(FBV, FBF, c, d, (.04, 1.4, .3))
        for sgn in (1, -1): text_mesh(TKV, TKF, nm, c + fc * sgn * .024, fc * sgn, 1.15, .16)
for name, sp in SPURS.items():
    lab = SPUR_SIGN.get(name)
    if sp['start_main']:
        mi = int(np.argmin(((C[:, :2] - sp['C'][0, :2]) ** 2).sum(1))); sd = 1 if (sp['C'][8, :2] - C[mi, :2]) @ R[mi] > 0 else -1
        g = sp['C'][6, :2] - sp['R'][6] * (sp['W'](6.0) + 1.3); stop_sign(float(g[0]), float(g[1]), height_at(*g)[0] - .02, gface(sp['T'][6]))
        # the fingerpost on the road's verge before the mouth, pointing up the side road
        for ds in (-10, 10):
            si = mi + ds; w = wR(S[si]) if sd > 0 else wL(S[si]); gp = C[si, :2] + R[si] * sd * (w + 1.7)
            if ds < 0 and sd > 0 or ds > 0 and sd < 0:   # on the near side for traffic that keeps right
                finger(B(gp[0], gp[1], height_at(*gp)[0] - .02), gface(R[si] * sd), [(lab[0], 1)], ys=(1.9,))
        for dirn in (1, -1):   # the side-road warning: on each approach's right, 25-40 m out, clear of rails, cuts and the lookout
            for back in range(32, 11, -2):
                si = mi - dirn * back; lat_sd = dirn
                w = wR(S[si]) if lat_sd > 0 else wL(S[si])
                if has_rail(S[si], lat_sd) or (lat_sd > 0 and cutk(S[si]) > 0) or w > 2.85 or on_bridge(S[si]) or in_mouth(S[si], lat_sd, 11): continue
                gp = C[si, :2] + R[si] * lat_sd * (w + 1.7)
                warn_sign(float(gp[0]), float(gp[1]), height_at(*gp)[0] - .02, gface(-T[si] * dirn), gface(R[mi] * sd)); break
    if sp['end']:
        th, j = sp['end']; L = sp['L']; k = len(sp['S']) - 7
        g = sp['C'][k, :2] + sp['R'][k] * (sp['W'](sp['S'][k]) + 1.3); stop_sign(float(g[0]), float(g[1]), height_at(*g)[0] - .02, gface(-sp['T'][k]))
        sd = 1 if (sp['C'][-6, :2] - th['C'][j, :2]) @ th['R'][j] > 0 else -1
        gp = th['C'][j, :2] - th['R'][j] * sd * (th['W'](th['S'][j]) + 1.8)   # across the T, facing up the stem
        finger(B(gp[0], gp[1], height_at(*gp)[0] - .02), gface(th['T'][j]), [(lab[2], 1), (lab[1], -1)])
POSTW2 = mat('SignPostGalv', 0xA9ADB2, .45)
objs += [mesh_of('Road_spursignpost', SPV, SPF, POSTW2), mesh_of('Look_signback', SBV, SBF, mat('SignBack', 0x9EA2A8, .5)),
         mesh_of('Look_stopred', STV, STF, mat('SignRed', 0xB3202A, .45)), mesh_of('Look_signwhite', SWV, SWF, mat('SignWhite', 0xF2F0EA, .45)),
         mesh_of('Look_stoptext', TXV, TXF, mat('SignWhite', 0xF2F0EA, .45)), mesh_of('Look_warnyellow', SYV, SYF, mat('SignYellow', 0xE8B430, .45)),
         mesh_of('Look_warnrim', SKV, SKF, mat('SignBlack', 0x1C1C1E, .5)), mesh_of('Look_signink', TKV, TKF, mat('SignBlack', 0x1C1C1E, .5)),
         mesh_of('Road_fingerboards', FBV, FBF, SIGNW)]
# the snow gallery on the pass road (GALLERY): a timber avalanche shed over a straight stretch, dug into the hillside. On the
# uphill side a log crib holds the fill (gal_fill: the slope made up to the roof); on the downhill side posts with knee braces
# carry the beams, on rubble-stone piers at the portals. The plank roof slopes toward the valley and carries a deep cap of snow
# that runs on into the hill, icicles along its eave. Past each portal a stone wing wall holds the fill as it eases down, and a
# carved date board hangs on each portal's header. Road_gallery* get colliders; the snow, icicles and dates are looks only.
gv_, gf_, kv_, kf_, sv3, sf3, qv_, qf_, iv_, if_, tv_, tf_ = ([] for _ in range(12))
def gpt(s, lat, dz):   # Blender point s m along the pass road, lat m to its right, dz over its asphalt
    return at_sp(_gsp, s, lat, dz)
def gdir(s):   # the pass road's way on at s, as a Blender direction
    t = _gsp['T'][min(max(int(s), 0), len(_gsp['S']) - 1)]; return (float(t[0]), float(-t[1]), 0.0)
grng = random.Random(29)
def rubble(s0, s1, lat_of, top_of, z0=-.45, deep=.5, hc=.3):   # rough stones in courses from s0 to s1, up to top_of(s)
    for ci, z in enumerate(np.arange(z0, max(top_of(s0), top_of(s1)) + .01, hc)):
        s = s0 - (.3 if ci % 2 else 0.0)
        while s < s1:
            ln = grng.uniform(.35, .7); sa, sb = max(s, s0), min(s + ln, s1); s += ln
            if sb - sa < .2: continue
            sc_ = (sa + sb) / 2; top = top_of(sc_)
            if z + hc * .5 > top: continue
            hh = min(hc, top - z) - .04
            up = (grng.uniform(-.04, .04), grng.uniform(-.04, .04), 1.0)
            obox(qv_, qf_, gpt(sc_, lat_of(sc_) + grng.uniform(-.03, .03), z + hh / 2), gdir(sc_), (deep + grng.uniform(-.05, .05), sb - sa - .04, hh), up=up)
for s in np.arange(GALLERY[0], GALLERY[1] + .01, 2.5):
    s = float(s); portal = s == GALLERY[0] or s > GALLERY[1] - 2.5
    top_dn = gpt(s, -GUP * GW, GH_DN)
    if portal:   # a rubble-stone pier at each portal's downhill corner, a capstone under the beam
        rubble(s - .5, s + .5, lambda s_: -GUP * (GW + .25), lambda s_: GH_DN + .2, deep=.95, hc=.45)
        obox(qv_, qf_, gpt(s, -GUP * (GW + .25), GH_DN + .2), gdir(s), (1.15, 1.2, .16))
    else:
        rod(gv_, gf_, gpt(s, -GUP * GW, -.4), top_dn, .17, .15, 7)                                   # a downhill post
        rod(gv_, gf_, gpt(s, -GUP * GW, GH_DN - 1.1), gpt(s, -GUP * (GW - .9), GH_DN + .3), .07, .07, 5)          # its knee brace
        for k in (-1, 1):   # posts braced along the road too (one each way, every other post)
            if int(round((s - GALLERY[0]) / 2.5)) % 2 == 0 and GALLERY[0] + 1 < s + k * 1.0 < GALLERY[1] - 1:
                rod(gv_, gf_, gpt(s, -GUP * GW, GH_DN - 1.2), gpt(s + k * 1.1, -GUP * GW, GH_DN + .2), .06, .06, 5)
    rod(gv_, gf_, gpt(s, -GUP * (GW + 1.4), GH_DN + .45), gpt(s, GUP * (GW + 1.2), GH_UP + .45), .16, .16, 7)   # the beam over the road
for z_ in np.arange(-.2, GH_UP + .5, .36):   # the uphill crib: logs along the road, stacked to the beams, one per bay (the road bends a little)
    for k, s0 in enumerate(np.arange(GALLERY[0] - .6, GALLERY[1] + .6, 2.5)):
        s0 = float(s0); s1 = min(s0 + 2.5 + (.3 if (k + int(z_ * 3)) % 2 else .1), GALLERY[1] + .6)
        rod(gv_, gf_, gpt(s0 - .1, GUP * (GW + .1), z_), gpt(s1, GUP * (GW + .1), z_), .19, .19, 7, rot=z_ * 3.1 + k)
for s in np.arange(GALLERY[0], GALLERY[1] + .01, 5.0):   # the crib's tie logs, their ends showing
    for z_ in np.arange(0.0, GH_UP + .2, .72):
        rod(gv_, gf_, gpt(float(s), GUP * (GW - .25), z_ + .18), gpt(float(s), GUP * (GW + 1.4), z_ + .18), .14, .14, 6)
for k, (sa, sb) in enumerate(((GALLERY[0] - .6 - GWING, GALLERY[0] - .6), (GALLERY[1] + .6, GALLERY[1] + .6 + GWING))):   # the wing walls
    out = (lambda s_: (GALLERY[0] - .6 - s_) / GWING) if k == 0 else (lambda s_: (s_ - GALLERY[1] - .6) / GWING)
    rubble(sa, sb, lambda s_, o=out: GUP * (GW + .15 + .5 * o(s_)), lambda s_: gal_fill(s_, 2.0)[1] + .2)
for s in np.arange(GALLERY[0] - 1.0, GALLERY[1] + 1.01, .5):   # the plank deck along the beams, a little gap between planks
    s = float(s); a = gpt(s, -GUP * (GW + 1.5), GH_DN + .62); b = gpt(s, GUP * (GW + 1.3), GH_UP + .62)
    fwd = Vector(gpt(s + 1, 0, 0)) - Vector(gpt(s, 0, 0)); ac = (Vector(b) - Vector(a))
    obox(kv_, kf_, tuple((Vector(a) + Vector(b)) / 2), tuple(ac), (.46, ac.length, .07), up=tuple(ac.cross(fwd).normalized() * (1 if ac.cross(fwd).z > 0 else -1)))
for k, s in enumerate((GALLERY[0] - 1.0, GALLERY[1] + 1.0)):   # a header beam over each portal, the year it was built on a board
    rod(gv_, gf_, gpt(s, -GUP * (GW + 1.5), GH_DN + .8), gpt(s, GUP * (GW + 1.3), GH_UP + .8), .2, .2, 7)
    o = -1.0 if k == 0 else 1.0; fo = tuple(o * c for c in gdir(s)); zc = (GH_DN + GH_UP) / 2 + .8
    obox(kv_, kf_, gpt(s + o * .24, 0, zc), gdir(s), (1.35, .06, .44))
    text_mesh(tv_, tf_, '1931', gpt(s + o * .28, 0, zc), fo, 1.0, .28)
# the snow on the roof: a deep pillow, thick on the uphill side, rounded over the downhill eave, and on past the deck into the
# fill behind the crib (it ends just under the fill's surface, so roof and hillside read as one slope)
SN_ = 26; u_a, u_d, u_b = -(GW + 1.7), GW + 1.3, GW + 4.2
for s in np.arange(GALLERY[0] - 1.6, GALLERY[1] + 1.61, .8):
    s = float(s); ends = float(sm(GALLERY[0] - 1.6, GALLERY[0] + .6, s) * sm(GALLERY[1] + 1.6, GALLERY[1] - .6, s))
    def pillow(q): return GH_DN + .66 + (GH_UP - GH_DN) * q + (.12 + .55 * math.sin(math.pi * min(q * 1.25, 1.0)) + .5 * q * q) * (.25 + .75 * ends) - .1 * (1 - ends)
    for k in range(SN_ + 1):
        ul = u_a + (u_b - u_a) * k / SN_
        if ul <= u_d: z = pillow((ul - u_a) / (u_d - u_a))
        else:
            p = (ul - u_d) / (u_b - u_d); p = p * p * (3 - 2 * p)
            z = pillow(1.0) * (1 - p) + (gal_fill(s, u_b - GW)[1] - .12) * p
        sv3.append(gpt(s, GUP * ul, z))
nrow = SN_ + 1; ncol = len(sv3) // nrow
for a_ in range(ncol - 1):
    for k in range(SN_):
        p0 = a_ * nrow + k; sf3.append((p0, p0 + 1, p0 + nrow + 1, p0 + nrow) if GUP > 0 else (p0, p0 + nrow, p0 + nrow + 1, p0 + 1))
for s in np.arange(GALLERY[0] - 1.4, GALLERY[1] + 1.41, .3):   # icicles along the downhill eave
    if grng.random() < .45: continue
    ln = grng.uniform(.12, .75) * (1.3 if grng.random() < .15 else 1.0); s = float(s) + grng.uniform(-.1, .1)
    rod(iv_, if_, gpt(s, -GUP * (GW + 1.55 + grng.uniform(0, .1)), GH_DN + .6), gpt(s, -GUP * (GW + 1.55), GH_DN + .6 - ln), .045 + ln * .03, .004, 5)
objs += [mesh_of('Road_gallery', gv_, gf_, mat('GalleryLog', 0x7F6A55, .88)), mesh_of('Road_galleryroof', kv_, kf_, mat('GalleryPlank', 0x8A7259, .85)),
         mesh_of('Road_gallerystone', qv_, qf_, mat('GalleryStone', 0x8E8A86, .92)),
         mesh_of('Look_galleryice', iv_, if_, mat('GalleryIce', 0xBFD8EC, .12)), mesh_of('Look_gallerydate', tv_, tf_, mat('SignBlack', 0x1C1C1E, .5)),
         mesh_of('Look_gallerysnow', sv3, sf3, SNOW)]
for p_ in objs[-1].data.polygons:
    if p_.normal.z < 0: p_.flip()
print('snow gallery s %.0f-%.0f, hillside on the %s' % (GALLERY[0], GALLERY[1], 'right' if GUP > 0 else 'left'))
# snow marker poles every 15 m on both sides, on the bank's crest: thin poles, red tips, leaning a little (looks only)
mv_, mf_, rv_, rf_ = [], [], [], []
for s in np.arange(18, LEN - 30, 15.0):
    i = int(s)
    for sd in (-1, 1):
        if on_bridge(s) or has_rail(s, sd) or (sd < 0 and LOOK[0] - 6 < s < LOOK[1] + 6) or (sd > 0 and cutk(s) > .1) or in_mouth(s, sd, 10): continue
        w = wR(s) if sd > 0 else wL(s)
        g = C[i, :2] + R[i] * sd * (w + .55)
        lean = Vector((prng.uniform(-.09, .09), prng.uniform(-.09, .09), 1)).normalized()
        base = Vector(B(g[0], g[1], C[i, 2] - .25)); top = base + lean * 1.75; mid = base + lean * 1.48
        rod(mv_, mf_, base, mid, .022, .02, 5); rod(rv_, rf_, mid, top, .02, .018, 5)
objs += [mesh_of('Look_markers', mv_, mf_, LOGW), mesh_of('Look_markertips', rv_, rf_, RED)]
# rock cuts: the hill is cut back on the right (height_at raises it behind); a faceted face of stacked blocks in two greys,
# a snow cornice on its lip and icicles hanging off it
# where the driveway meets the road: the drive's packed snow (DriveSnow, its own material and look) runs on over the first
# metres of asphalt and wears out unevenly, thinnest in the wheel paths, with a few loose patches past it; no straight edge
DSN = mat('DriveSnow', 0xDCE1E8, .92)
jv, jf = [], []
def _surf(s, lat):   # the asphalt's height s m along, lat m right of the centre (flat across, straight between samples)
    i = min(int(s), len(S) - 2); f_ = s - i
    return float(C[i, 2] * (1 - f_) + C[i + 1, 2] * f_)
def _gp(s, lat, dz):
    i = min(int(s), len(S) - 2); f_ = s - i
    c = C[i, :2] * (1 - f_) + C[i + 1, :2] * f_; r = R[i] * (1 - f_) + R[i + 1] * f_
    g = c + r / np.linalg.norm(r) * lat; return B(g[0], g[1], _surf(s, lat) + dz)
lats = np.arange(-wL(0.0) - .2, wR(0.0) + .21, .25)
ends = []
for lat in lats:   # how far the snow reaches in each lane of the strip
    L_ = 7.0 + 5.0 * float(vnoise(np.array(lat * 1.3), np.array(.5), 61)) + 1.2 * float(vnoise(np.array(lat * 4.1), np.array(2.5), 63))
    L_ -= 3.5 * math.exp(-((abs(lat) - 1.35) / .45) ** 2)   # the wheel paths wear through first
    ends.append(max(L_, 1.5))
for c in range(len(lats) - 1):
    L0, L1 = ends[c], ends[c + 1]; n_ = int(max(L0, L1) / .5) + 1
    for k in range(n_):
        sa, sb = k * .5, (k + 1) * .5
        a0, a1 = min(sa, L0), min(sa, L1); b0, b1 = min(sb, L0), min(sb, L1)   # each side stops at its own reach: a slanted end
        if a0 >= L0 and a1 >= L1: break
        th = lambda s_, L: .014 * max(1 - s_ / L, 0) ** .6 + .003   # thins toward its end
        q = [_gp(a0, lats[c], th(a0, L0)), _gp(a1, lats[c + 1], th(a1, L1)), _gp(b1, lats[c + 1], th(b1, L1)), _gp(b0, lats[c], th(b0, L0))]
        n = len(jv); jv.extend(q); jf.append((n, n + 1, n + 2, n + 3))
jr = random.Random(65)
for _ in range(16):   # loose patches past the strip: flat, irregular, out of the wheel paths
    s0 = jr.uniform(8, 20); lat0 = jr.choice([-1, 1]) * jr.uniform(0, 2.4)
    if abs(abs(lat0) - 1.35) < .45: continue
    rad = jr.uniform(.25, .7) * (1.2 - (s0 - 8) / 20); n = len(jv)
    for k in range(9):
        a_ = k / 9 * math.tau; rr = rad * jr.uniform(.6, 1.1)
        jv.append(_gp(s0 + math.cos(a_) * rr, lat0 + math.sin(a_) * rr * 1.4, .006))
    jf.append(tuple(range(n, n + 9)))
objs.append(mesh_of('Look_drivejoin', jv, jf, DSN))
fv, ff, fuv, gv, gf, nv, nf, iv, if_ = [], [], [], [], [], [], [], [], []
# the rock cut (Christian's reference photos: jointed bedrock, but natural, nothing blocky): one continuous, smooth-shaded
# rock surface. It stands steep and leans back a little; its beds step back along gently wavy lines, so it carries ledges
# that come and go along the cut; soft vertical grooves are its joints; rounded swells at two scales break it up. Snow lies
# in strips along every ledge (following its curve, thinning out where the ledge narrows), a rounded cap rolls over the top,
# and icicles hang off the ledges only where the rock under them is set back.
RV, RF, RUV = [], [], []
def _faced(vs, quad, ref):   # the quad, wound to face `ref`: snow exports double-sided, so a quad facing into the rock shows black
    a_, b_, c_ = (Vector(vs[k]) for k in quad[:3])
    return quad if (b_ - a_).cross(c_ - a_).dot(ref) >= 0 else quad[::-1]
DV, DF = [], []   # the drift at the cliff's foot: a look only, no collider by the road
crng = random.Random(71)
NBED = 5
def _n(x, y, sd): return float(vnoise(np.array(x), np.array(y), sd))
for a, b in CUTS:
    def P(s_, l_, z_):   # Blender point: s along the road, l right of its centre, z above the road there
        i = min(int(s_), len(S) - 2); f_ = s_ - i
        c = C[i] * (1 - f_) + C[i + 1] * f_; r = R[i] * (1 - f_) + R[i + 1] * f_; r = r / np.linalg.norm(r)
        g = c[:2] + r * l_; return B(g[0], g[1], c[2] + z_)
    def shape(s_):   # the face's frame at s: its top, its beds' heights, and how far each steps back
        hc = cutk(s_) * CUT_H; top = hc * (.85 + .3 * _n(s_ / 6.0, .5, 51)) + .08
        zs = [top * (k + 1) / (NBED + 1) + .9 * (_n(s_ / 5.0, k * 2.1, 53) - .5) + .3 * (_n(s_ / 1.8, k * 1.3, 54) - .5) for k in range(NBED)]
        st = [max(0.0, 3.2 * _n(s_ / 3.5, k * 1.7, 55) - 1.5) * float(sm(.3, 1.2, hc)) for k in range(NBED)]   # 0: no ledge there
        return hc, top, zs, st
    def lat_at(s_, z_, fr):   # the rock's distance from the road's centre at s, height z
        hc, top, zs, st = fr
        l_ = wR(s_) + 2.4 + cutturn(s_) + .12 * z_ + .2 * _n(s_ / 7.0, 1.5, 57)
        for zk, sk in zip(zs, st): l_ += sk * float(sm(zk - .06, zk + .06, z_))   # each bed steps back over its ledge
        l_ -= (2.0 * (_n(s_ / 3.2, z_ / 2.2, 65) - .5) + 1.0 * (_n(s_ / 1.5, z_ / 1.1, 59) - .5) + .25 * (_n(s_ / .6, z_ / .5, 61) - .5)) * float(sm(.2, 1.0, hc))   # buttresses and swells
        g_ = (s_ / 3.1 + .8 * _n(s_ / 4.0, 3.3, 63) + .15 * z_) % 1.0
        l_ += .35 * math.exp(-((g_ - .5) / .07) ** 2) * float(sm(.2, 1.0, hc))   # a joint: a soft vertical groove
        return l_
    ss = np.arange(a - 3.4, b + 3.41, .3)
    NZ = 26
    frames = [shape(sv) for sv in ss]
    base = len(RV)
    for sv, fr in zip(ss, frames):
        hc, top, zs, st = fr
        for r in range(NZ + 1):
            z_ = -.35 + (top + .35) * r / NZ
            RV.append(tuple(Vector(P(sv, lat_at(sv, z_, fr), z_)))); RUV.append((sv / 3.0, z_ / 3.0))
    for c in range(len(ss) - 1):
        for r in range(NZ):
            a0 = base + c * (NZ + 1) + r; RF.append((a0, a0 + NZ + 1, a0 + NZ + 2, a0 + 1))
    # a drift banked against the foot of the face, deeper here and there
    n0 = len(DV); cnt = 0
    for sv, fr in zip(ss, frames):
        hc = fr[0]; dh = (.35 + .5 * _n(sv / 4.0, 7.7, 69)) * float(sm(.1, .8, hc))
        lf = lat_at(sv, -.2, fr)
        for l_, z_ in ((lf - .9 - dh, -.7), (lf - .5 - dh * .6, dh * .45 - .2), (lf - .2, dh * .9 - .2), (max(lf + .1, lat_at(sv, dh - .2, fr) + .08), dh - .2)):
            DV.append(tuple(Vector(P(sv, l_, z_))))
        cnt += 1
    for c in range(cnt - 1):
        sv = ss[min(c, len(ss) - 1)]; up_out = (Vector(P(sv, 0.0, 3.0)) - Vector(P(sv, wR(sv) + 3.0, 0.0))).normalized()
        for m in range(3):
            a0 = n0 + c * 4 + m; DF.append(_faced(DV, (a0, a0 + 4, a0 + 5, a0 + 1), up_out))
    # snow: a strip along each ledge (as wide as the ledge, thinning where it narrows), and the cap over the top
    for k in range(NBED + 1):
        row = []
        for sv, fr in zip(ss, frames):
            hc, top, zs, st = fr
            if k < NBED:
                zk, w_ = zs[k], st[k]; th = .13 * float(sm(.06, .25, w_))
                lf = lat_at(sv, zk - .08, fr) - .04; lb = max(lat_at(sv, zk + .12, fr), lf + .05) + .12   # from the lower bed's face back under the upper one
            else:
                zk, th = top, (.32 + .3 * _n(sv / 2.0, 9.9, 71)) * float(sm(.2, 1.0, hc)); lf = lat_at(sv, top, fr) - .22; lb = lf + 2.8   # a thick cornice over the lip
            row.append((sv, zk, th, lf, lb))
        n0 = len(nv)
        for sv, zk, th, lf, lb in row:   # the lip curls over the front, the top runs back onto the rock
            lb2 = max(lb + .6, wR(sv) + 6.6 + cutturn(sv))   # the cap runs on back until the hill has risen behind the face: no trench to see into
            prof = ((lf + .12, zk - th * .6), (lf - .04, zk + th * .1), (lf + .1, zk + th * .8), (lf + .5, zk + th), (lb, zk - .05), (lb2, zk - .2), (lb2 + .5, zk - 1.8)) if k == NBED else \
                   ((lf - .02, zk - th * .5), (lf - .05, zk + th * .3), (lf + .06, zk + th), (lb, zk + th * .5), (lb + .1, zk - .02))
            fr = frames[int(round((sv - ss[0]) / .3))]
            sh_ = max(0.0, lat_at(sv, zk - .25, fr) - (.3 if k == NBED else .08) - lf)   # the rock just under it is set back: slide back onto it
            for l_, z_ in prof:
                l_ += sh_; z_ += .02   # whole, just over the rock: no hovering lip, no rock through it
                nv.append(tuple(Vector(P(sv, l_, z_))))
        for c in range(len(row) - 1):
            up_out = (Vector(P(row[c][0], 0.0, row[c][1] + 3.0)) - Vector(P(row[c][0], row[c][3], row[c][1]))).normalized()
            if row[c][2] < .015 and row[c + 1][2] < .015: continue   # no ledge here: no snow
            pn = 7 if k == NBED else 5
            for m in range(pn - 1):
                a0 = n0 + c * pn + m; nf.append(_faced(nv, (a0, a0 + pn, a0 + pn + 1, a0 + 1), up_out))
        for sv, zk, th, lf, lb in row[::3]:   # icicles off the lip, only where the rock under it is set back
            if th < .05 or crng.random() < .45: continue
            fr = frames[int(round((sv - ss[0]) / .3))]
            if lat_at(sv, zk - .4, fr) < lf - .02: continue
            for _ in range(crng.choice((1, 2, 3))):
                s2 = sv + crng.uniform(-.15, .15); tp = Vector(P(s2, lf - .03, zk - th * .4))
                rod(iv, if_, tp, tp - Vector((0, 0, crng.uniform(.1, .55))), .025 + .02 * crng.random(), .004, 4)
# the cut's rock: po_textures.py's layered rock face in three tones (albedo, roughness, normal), box-mapped
sys.path.insert(0, HERE); import po_textures as _pt
def _rock_mat(nm, col, seed):
    a_, r_, h_ = _pt.rockface(seed=seed, col=col); nrm = _pt.normal_map(h_, 2.2); n_ = a_.shape[0]
    def img(nm2, rgb, data):
        im = bpy.data.images.new(nm2, n_, n_, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'
        px = np.ones((n_, n_, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree
    bsdf = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = img(nm + 'Albedo', a_, False)
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = img(nm + 'Rough', r_[..., None].repeat(3, -1), True)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img(nm + 'Normal', nrm, True)
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nmap = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nmap.inputs['Color']); nt.links.new(nmap.outputs['Normal'], bsdf.inputs['Normal'])
    return m
o = mesh_of('Road_rockcut', RV, RF, _rock_mat('CutRock', 0x6E6F72, 31))
lay = o.data.uv_layers.new(name='UVMap')
for lp in o.data.loops: lay.data[lp.index].uv = RUV[lp.vertex_index]
for pg in o.data.polygons: pg.use_smooth = True   # rounded rock, not facets
sn = mesh_of('Road_cutsnow', nv, nf, SNOW)
for pg in sn.data.polygons: pg.use_smooth = True
dr = mesh_of('Look_cutdrift', DV, DF, SNOW)
for pg in dr.data.polygons: pg.use_smooth = True
objs += [o, sn, dr, mesh_of('Look_icicles', iv, if_, ICICLE)]
# telephone poles with sagging wires along the right side, up on the bank (looks only)
POLES = []
for s in np.arange(30, LEN - 26, 34.0):
    s = float(s); i = int(s)
    if abs(s - BRIDGE_S) < 12 or abs(s - SHRINE_S) < 7 or abs(s - HARE_S) < 6: s += 9; i = int(s)
    if in_mouth(s, 1, 12): s += 14; i = int(s)   # clear of a side road's mouth
    g = C[i, :2] + R[i] * (wR(s) + 5.6); h = height_at(float(g[0]), float(g[1]))[0]
    POLES.append((float(g[0]), float(g[1]), h, i))
tv, tf, xv, xf_, wv, wf, nv2, nf2 = [], [], [], [], [], [], [], []
tops = []
for (x, z, h, i) in POLES:
    lean = Vector((prng.uniform(-.04, .04), prng.uniform(-.04, .04), 1)).normalized()
    base = Vector(B(x, z, h - .3)); top = base + lean * 7.3
    rod(tv, tf, base, top, .14, .1, 7, prng.uniform(0, 1))
    ax = Vector((R[i, 0], -R[i, 1], 0)).normalized()
    arm = top - lean * .45
    obox(xv, xf_, arm, Vector((T[i, 0], -T[i, 1], 0)), (1.7, .1, .1), up=(0, 0, 1))
    ends = []
    for sd in (-1, 1):
        p = arm + ax * sd * .7 + Vector((0, 0, .05))
        rod(nv2, nf2, p, p + Vector((0, 0, .14)), .035, .025, 6)
        ends.append(p + Vector((0, 0, .14)))
    tops.append(ends)
for e0, e1 in zip(tops[:-1], tops[1:]):
    for k in range(2):
        a_, b_ = e0[k], e1[k]; L = (b_ - a_).length; sag = .012 * L + .2
        pts = [a_.lerp(b_, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in np.linspace(0, 1, 9)]
        for p0, p1 in zip(pts[:-1], pts[1:]):
            obox(wv, wf, (p0 + p1) / 2, p1 - p0, (.025, (p1 - p0).length + .01, .025))
objs += [mesh_of('Look_tpoles', tv, tf, LOGWD), mesh_of('Look_tarms', xv, xf_, LOGW), mesh_of('Look_insulators', nv2, nf2, INSUL),
         mesh_of('Look_wires', wv, wf, WIRE)]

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
posts = list(range(lo, hi + 1, 3))[:-2]   # (its last stretch is the curve into the village lane's fence)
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
# the village lane's fence: the lookout's split-log fence along both sides, just inside the banks, open where it leaves the road
lfence, lfsnow = [], []
def lpt(i, lat, dz): g = LC[i, :2] + LR[i] * lat; return Vector(B(g[0], g[1], LC[i, 2] + dz))
_look_end = at(posts[-1], fl(posts[-1]), -.1)   # the lookout fence's last post: the lane's fence on that side carries on from it
def _on_road(p):   # a post standing on the road's asphalt where the lane leaves it
    g = np.array((p.x, -p.y)); d2 = ((C[:, :2] - g) ** 2).sum(1); i = int(np.argmin(d2))
    return math.sqrt(d2[i]) < max(wL(S[i]), wR(S[i])) + .6
def _fpts(sd): return [p for p in (lpt(i, sd * (LANE_W + .45), -.12) for i in range(2, len(LS) - 7, 3)) if not _on_road(p)]
_join_sd = min((-1, 1), key=lambda sd: (_fpts(sd)[0] - _look_end).length)   # never the far side: its rail would cross the lane's mouth
_look_dir = (_look_end - at(posts[-2], fl(posts[-2]), -.1)).normalized()
for sd in (-1, 1):
    pts = _fpts(sd)
    prev = None
    if sd == _join_sd:   # the lookout fence sweeps into the lane's as one fluid curve: a cubic leaving the lookout fence's line and
        # arriving along the lane fence's (both directions matched, long arms), posts every ~2.6 m along it
        q = pts[6]; qd = (pts[7] - pts[5]).normalized()
        L = (q - _look_end).length
        c0, c1 = _look_end + _look_dir * L * .55, q - qd * L * .55
        def bez(t): return _look_end * (1 - t) ** 3 + c0 * 3 * t * (1 - t) ** 2 + c1 * 3 * t * t * (1 - t) + q * t ** 3
        dense = [bez(k / 200) for k in range(201)]
        cl_ = np.concatenate([[0], np.cumsum([(dense[k + 1] - dense[k]).length for k in range(200)])])
        m = max(1, round(cl_[-1] / 2.6))
        pts = [dense[int(np.searchsorted(cl_, cl_[-1] * k / m))] for k in range(1, m)] + pts[6:]
        prev = _look_end
    for k, p in enumerate(pts):
        lfence.append(turned('LFencePost', p, p + Vector((0, 0, 1.2)), [(0, .085), (.92, .085), (1, .06)], LOG if k % 2 else LOGD, seg=7, smooth=False))
        lfsnow.append(ico('LFenceCap', .1, p + Vector((0, 0, 1.19)), SNOW, scale=(1, 1, .45), sub=1))
        if prev:
            for y, r in ((.55, .06), (.98, .07)):
                lfence.append(turned('LFenceRail', prev + Vector((0, 0, y)), p + Vector((0, 0, y)), [(0, r), (1, r * .9)], LOGD if k % 2 else LOG, seg=6, smooth=False))
            lfsnow.append(turned('LFenceRailSnow', prev + Vector((0, 0, 1.07)), p + Vector((0, 0, 1.07)), [(0, .05), (.5, .065), (1, .05)], SNOW, seg=5, smooth=False))
        prev = p
objs += [join_all(lfence, 'Road_lanefence'), join_all(lfsnow, 'Road_lanefencesnow')]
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
# the creek: frozen nearly to the brim (Christian 2026-12-12: "higher quality and more filled"). A sheet of ice 9 vertices
# across, a metre a step, lying flat 0.45 m under the banks and tucking under them at its edges, with a band of snow-dusted
# shelf ice along each side; both narrow to nothing at the creek's ends.
cv_, cf_, sv_, sf_ = [], [], [], []
def uncut(x, z): return height_at(x, z)[0] + creek_cut(x, z)
NA = 9
xs_ = np.arange(XOLD + 4, 56, 1.0)
for k, x in enumerate(xs_):
    zc = creek_z(x); L = uncut(x, zc) - .45
    w = 4.0 * float(sm(XOLD + 4, XOLD + 26, x)) * float(sm(56, 34, x)) + .05
    dzdx = (creek_z(x + .5) - creek_z(x - .5))
    nrm = np.array([-dzdx, 1.0]); nrm /= np.linalg.norm(nrm)
    for j in range(NA):
        o = (j / (NA - 1) * 2 - 1) * w; px, pz = x + nrm[0] * o, zc + nrm[1] * o
        cv_.append(B(px, pz, min(L, uncut(px, pz) - .3)))
    for sd in (-1, 1):   # the shelf ice: from 0.62 to 0.9 of the way out, 2 cm over the sheet
        for f in (.62, .9):
            o = sd * f * w; px, pz = x + nrm[0] * o, zc + nrm[1] * o
            sv_.append(B(px, pz, min(L, uncut(px, pz) - .3) + .02))
    if k:
        for j in range(NA - 1): cf_.append((NA * (k - 1) + j, NA * (k - 1) + j + 1, NA * k + j + 1, NA * k + j))
        for q in (0, 2): sf_.append((4 * (k - 1) + q, 4 * (k - 1) + q + 1, 4 * k + q + 1, 4 * k + q))
def face_up(o):
    for p in o.data.polygons:
        if p.normal.z < 0: p.flip()
    o.data.update(); return o
objs.append(face_up(mesh_of('Road_creekice', cv_, cf_, ICE)))
objs.append(face_up(mesh_of('Look_creekshelf', sv_, sf_, mat('CreekShelf', 0xDCE6F0, .6))))   # looks only

# the vista (road_vista.glb, no colliders; mountain_road.gd hazes it itself so the night fog does not swallow it):
# the frozen lake in the valley, layered ridges with snow caps far round the north and east, and fog bands between them
vista = []
_seg = np.linalg.norm(np.roll(SHORE, -1, 0) - SHORE, axis=1); _run = np.concatenate([[0], np.cumsum(_seg)]); LN = int(_run[-1])   # a point every metre round the shore
_at = np.arange(LN) / LN * _run[-1]; _cl = np.vstack([SHORE, SHORE[:1]])
SH = np.stack([np.interp(_at, _run, _cl[:, k]) for k in (0, 1)], 1); _tg = np.roll(SH, -2, 0) - np.roll(SH, 2, 0); _tg /= np.linalg.norm(_tg, axis=1)[:, None]
SN = np.stack([-_tg[:, 1], _tg[:, 0]], 1); SN *= np.sign(((SH + SN - BASIN) ** 2).sum(1) - ((SH - SN - BASIN) ** 2).sum(1))[:, None]   # outward
SA = [math.degrees(math.atan2(q[0] - BASIN[0], q[1] - BASIN[1])) % 360 for q in SH]
def _wob(k, f): a = k / LN * math.tau; return .5 * math.sin(a * 31 + f) * math.sin(a * 13 + 2 * f) + .35 * math.sin(a * 57 + 3 * f)   # a ragged edge, whole turns only
# the water: a 1.25 m grid, so lake_water.gdshader's swell has something to lift, run in under the bank. UV.x is metres from the shore / 100.
lv, lf, luv, _ix = [], [], [], {}
WG = 1.25; _n = int(76 / WG)
def _lw(i, j):
    if (i, j) not in _ix: x, z = BASIN[0] + i * WG, BASIN[1] + j * WG; _ix[i, j] = len(lv); lv.append(B(x, z, FLOOR + .07)); luv.append((max(-_ld[i, j], 0) / 100, 0))
    return _ix[i, j]
_ld = {(i, j): lake_d(BASIN[0] + i * WG, BASIN[1] + j * WG) for i in range(-_n, _n + 1) for j in range(-_n, _n + 1)}
for i in range(-_n, _n):
    for j in range(-_n, _n):
        if min(_ld[i, j], _ld[i + 1, j], _ld[i, j + 1], _ld[i + 1, j + 1]) < -.2: lf.append((_lw(i, j), _lw(i, j + 1), _lw(i + 1, j + 1), _lw(i + 1, j)))
_lk = mesh_of('Vista_lake', lv, lf, mat('LakeIce', 0x6F98B8, .2)); _uv = _lk.data.uv_layers.new(name='UVMap')
for l_ in _lk.data.loops: _uv.data[l_.index].uv = (luv[l_.vertex_index][0], 1)
for p_ in _lk.data.polygons: p_.use_smooth = True
vista.append(face_up(_lk))
# the shore: a broken rim of shelf ice, then a rounded bank of snow lapping over the lake's edge. Past it in the village and up the
# arm the terrain's own snow shows (it takes footprints); round the rest a skirt lies just over the terrain.
sv, sf = [], []
SROWS = ((-1.6, .125, .55), (-1.5, .15, .55), (-.2, .16, .3), (.15, .27, .3), (.9, .36, .22), (1.8, .32, .2), (2.8, .20, .15), (4.5, .02, 0))
for k in range(LN):
    for i_, (dr, dy, wb) in enumerate(SROWS):
        q_ = SH[k] + SN[k] * (dr + wb * _wob(k, 0 if i_ < 2 else i_)); sv.append(B(q_[0], q_[1], FLOOR + dy))
    for dr in (10, 18, 28, 38):
        x_, z_ = SH[k] + SN[k] * dr
        sv.append(B(x_, z_, min(max(FLOOR + .02, height_at(x_, z_)[0] + .12), FLOOR + 1.2)))
SR = len(SROWS) + 4
sm_ = []
for k in range(LN):
    k2 = (k + 1) % LN
    for row in range(SR - 1):
        q_ = (k * SR + row, k2 * SR + row, k2 * SR + row + 1, k * SR + row + 1)
        if row >= len(SROWS) and min(lane_near(sv[v_][0], -sv[v_][1])[0] for v_ in q_) < LANE_W + 4: continue   # the lane's cut ground shows there
        if row >= len(SROWS) - 1 and 26 < SA[k] < 240: continue
        if min(FC_.run_near(sv[v_][0], -sv[v_][1])[0] for v_ in q_) < 2.6: continue   # open where the river from the falls comes in
        sf.append(q_); sm_.append(0 if row < 2 else 1)
shore = face_up(mesh_of('Vista_shore', sv, sf, mat('ShoreIce', 0xB9D0E2, .3)))
shore.data.materials.append(ground)
for p_, m_ in zip(shore.data.polygons, sm_): p_.material_index = m_; p_.use_smooth = True
vista.append(shore)
# The mountains round the drive are build_ranges.py's (ranges.glb); in_peaks() above keeps this ground clear of the pass's.
RW = (50.0, 330.0)   # the ring's centre: between the inn, the road and the town
FOGM = mat('FogBand', 0xD8E0EC, .9)
for bi_, (rad, y0, y1) in enumerate(((680, -60, 25), (950, -40, 45), (1300, -20, 70), (470, -30, 16))):   # the last: thin haze past the treeline   # low: haze at the ranges' feet only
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
    if not kind.startswith('v') and kind != 'lamp' and lane_near(x, z)[0] < LANE_W + 4.5: return None   # nothing in the village lane or on its banks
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
# the places the side roads lead to, round their turnarounds (mountain_road.gd plants roadside.glb pieces at PropAt_*): angles
# from straight ahead as you drive in, radius from the turnaround's centre, each facing the turnaround (or away, for a view)
PLACES = {('hollow', 0): [('firepit', 95, 13.0, 1), ('bench', -95, 12.5, 1), ('outcropB', 125, 16, 1)],   # the ski hill: its lot opens straight ahead (ski_hill.gd)
          ('hollow', 1): [('cabinC', 0, 14.5, 1), ('shed', 58, 13, 1), ('sawhorse', -42, 12.3, 1), ('barrels', -70, 12.3, 1)],                     # the cabins
          ('birch', 0): [('bench', 0, 12.3, -1), ('shrine', 42, 12.5, 1), ('outcropA', -55, 16, 1), ('bench', -22, 12.3, -1)],                       # the ridge view
          ('pass', 0): [('passhut', 0, 16.0, 1), ('summitcross', 64, 13.5, 1), ('bench', 128, 12.4, -1), ('bench', -128, 12.4, -1),                # the summit:
                        ('lantern', -52, 12.4, 1), ('outcropB', -80, 16, 1), ('outcropC', 100, 15, 1)],                                         # benches look back down the valley
          ('pass', 1): [('bench', 0, 11.6, -1), ('outcropC', 48, 14.5, 1)],                                                                       # the first pull-out
          ('pass', 2): [('bench', -12, 11.6, -1), ('outcropA', -70, 15.5, 1)]}                                         # the second
PASS_PROPS = []   # the pass's props: the woods below keep clear of them, but the road's own tree scatter must not notice them
for name, sp in SPURS.items():
    for k_, (c, hp) in enumerate(spur_pads(sp)):
        into = pad_into(sp, k_)
        for kind, deg, r, fc in PLACES.get((name, k_), []):
            a = math.radians(deg); d = np.array((into[0] * math.cos(a) - into[1] * math.sin(a), into[0] * math.sin(a) + into[1] * math.cos(a)))
            g = c + d * r
            e_ = prop_at(kind, float(g[0]), float(g[1]), tuple(-d * fc))
            if e_ is None: print('SPUR PROP SKIPPED', name, k_, kind, deg, lane_near(float(g[0]), float(g[1]))[0])
            elif name == 'pass': PASS_PROPS.append(e_.name)
# the lookout tower (build_roadside.py Road_tower; Kevin 2026-12-13: on the high pass, a clear view of the town): beside the
# saddle's turnaround. Tried every 8 degrees within 80 of the town's bearing at 15-32 m out: the spot clear
# of the pass road and the summit's props with the levellest ground under the legs wins. Its binoculars (the model's -X) face
# the town's middle, so the stair faces away; it stands on the lowest ground under its legs (they run 2.5 m below its pad).
# mountain_road.gd keeps the pines out of its line of sight to the town (LookoutTower.cut)
_town_mid = TE + 45 * T[-1] - 27 * np.array([-T[-1, 1], T[-1, 0]])
_sc = min((c for c, _h in spur_pads(SPURS['pass'])), key=lambda c: np.linalg.norm(c - SPURS['pass']['C'][-1, :2]))   # the saddle's turnaround, at the road's end
_dt = (_town_mid - _sc) / np.linalg.norm(_town_mid - _sc)
_props = [(o.location.x, -o.location.y) for o in bpy.data.objects if o.name in PASS_PROPS]
_best = None
for _deg in range(-80, 81, 8):
    for _r in (15.0, 18.0, 21.0, 24.0, 28.0, 32.0):
        _a = math.radians(_deg); _d = np.array((_dt[0] * math.cos(_a) - _dt[1] * math.sin(_a), _dt[0] * math.sin(_a) + _dt[1] * math.cos(_a)))
        _g = _sc + _d * _r
        _foot = [(_g[0] + dx, _g[1] + dz) for dx in (-4, 0, 4) for dz in (-4, 0, 4)]
        if min(spur_near(x_, z_)[0] for x_, z_ in _foot) < 4.5 or any(math.hypot(_g[0] - px, _g[1] - pz) < 11 for px, pz in _props): continue
        _hs = [height_at(x_, z_)[0] for x_, z_ in _foot]
        _cost = max(_hs) - min(_hs) + abs(_deg) * .01
        if _best is None or _cost < _best[0]: _best = (_cost, _g, min(_hs), _deg, _r)
print('pass tower', _best)
e_ = prop_at('tower', float(_best[1][0]), float(_best[1][1]), (float(_dt[1]), float(-_dt[0])), _best[2] - .05)
PASS_PROPS.append(e_.name)
# the trail to it (Kevin 2026-12-13: "add a path for the tower"): a boot-packed footpath from the turnaround's edge to the foot of
# its stair, bowing a little so it never runs dead straight, a shallow trough in the snow with a soft lip each side, wooden
# marker stakes with red tips every few metres, a lantern post halfway and one at the stair. Looks only: you walk on the ground.
bpy.context.view_layer.update()
_sf = e_.matrix_world @ Vector((-3.8, -6.0, 0)); _foot = np.array((_sf.x, -_sf.y))   # just off the bottom landing (tower-local)
_p0 = _sc + (_foot - _sc) / np.linalg.norm(_foot - _sc) * (PAD_R - .5)
_side = np.array((-(_foot - _p0)[1], (_foot - _p0)[0])) / np.linalg.norm(_foot - _p0)
_mid = (_p0 + _foot) / 2 + _side * min(4.0, np.linalg.norm(_foot - _p0) * .15)
_n = max(8, int(np.linalg.norm(_foot - _p0) / .5))
_pts = [(1 - t) ** 2 * _p0 + 2 * (1 - t) * t * _mid + t * t * _foot for t in np.linspace(0, 1, _n)]
TRAIL = mat('TrailSnow', 0xAEB8C6, .95)   # boot-packed: greyer than the powder either side
_tv, _tf = [], []
_prof = [(-1.05, -.02), (-.8, .07), (-.5, .03), (0, .015), (.5, .03), (.8, .07), (1.05, -.02)]   # lip, trough, lip
for k, p in enumerate(_pts):
    tg = _pts[min(k + 1, _n - 1)] - _pts[max(k - 1, 0)]; tg = tg / np.linalg.norm(tg); nn = np.array((-tg[1], tg[0]))
    wob = .12 * math.sin(k * .7) + .08 * math.sin(k * 1.9)   # the width breathes: trodden by boots, not drawn with a ruler
    for lx, ly in _prof:
        q = p + nn * (lx * (1 + wob * (1 if lx > 0 else -1)))
        _tv.append(B(q[0], q[1], height_at(q[0], q[1])[0] + ly + .03))
for k in range(_n - 1):
    for j in range(len(_prof) - 1):
        a = k * len(_prof) + j; _tf.append((a, a + 1, a + len(_prof) + 1, a + len(_prof)))
_to = mesh_of('Look_towertrail', _tv, _tf, TRAIL)
for p_ in _to.data.polygons:
    if p_.normal.z < 0: p_.flip()
objs.append(_to)
_kv, _kf = [], []; _kr = random.Random(41)
for k in range(3, _n - 4, 9):   # marker stakes, alternating sides, each leaning its own way
    p = _pts[k]; tg = _pts[k + 1] - _pts[k - 1]; tg = tg / np.linalg.norm(tg); nn = np.array((-tg[1], tg[0]))
    q = p + nn * (1.35 if (k // 9) % 2 else -1.35); h = height_at(q[0], q[1])[0]
    lean = Vector((_kr.uniform(-.08, .08), _kr.uniform(-.08, .08), 1)).normalized()
    for (z0, z1, m_) in ((-.3, .95, 0), (.95, 1.25, 1)):
        n0 = len(_kv); r = .045
        for zz in (z0, z1):
            c = Vector(B(q[0], q[1], h)) + lean * zz
            for a_ in range(4):
                _kv.append(tuple(c + Vector((math.cos(a_ * math.pi / 2 + .4) * r, math.sin(a_ * math.pi / 2 + .4) * r, 0))))
        for a_ in range(4):
            _kf.append((n0 + a_, n0 + (a_ + 1) % 4, n0 + 4 + (a_ + 1) % 4, n0 + 4 + a_, m_))
        _kf.append((n0 + 4, n0 + 5, n0 + 6, n0 + 7, m_))
_stk = mesh_of('Look_trailstakes', _kv, [f_[:4] for f_ in _kf], LOGWD)
_stk.data.materials.append(RED)
for p_, f_ in zip(_stk.data.polygons, _kf): p_.material_index = f_[4]
objs.append(_stk)
for t, off in ((.5, 1.6), (1.0, 1.7)):   # lantern posts: halfway up, and at the stair
    k = min(_n - 1, int(t * (_n - 1))); p = _pts[k]; tg = _pts[min(k + 1, _n - 1)] - _pts[max(k - 1, 0)]; tg = tg / np.linalg.norm(tg)
    nn = np.array((-tg[1], tg[0])); q = p + nn * off
    e2 = prop_at('lantern', float(q[0]), float(q[1]), (float(-nn[0]), float(-nn[1])))
    if e2: PASS_PROPS.append(e2.name)
# life along the drive (Kevin 2026-12-13: "fill the drive up with life"; build_roadside.py's life props, road_life.gd's people).
# The cabins' stretch: mailboxes on the bank where the carrier stops, a woodcutter's yard, bird feeders in two
# yards and by the lookout's benches, a hot cocoa stand on the lookout's pull-out, bunting across the road where the cabins begin,
# lanterns along the cabins' verges. Up the pass: a cocoa stand at the second pull-out, a feeder by the hut, lanterns on the
# switchbacks' outside, and a wagon broken down at the first pull-out with its driver waving.
def _side(s, lat): i = int(s); g = C[i, :2] + R[i] * lat; return float(g[0]), float(g[1]), i
x_, z_, i_ = _side(474, wR(474) + .9); prop_at('mailboxes', x_, z_, tuple(-R[i_]), C[i_, 2] - .05)
x_, z_, i_ = _side(530.5, -9.6); prop_at('chop', x_, z_, tuple(R[i_]))
for s_, lat in ((484, 8.6), (532.5, 9.4)):
    x_, z_, i_ = _side(s_, lat); prop_at('feeder', x_, z_, tuple(-R[i_] * np.sign(lat)))
x_, z_, i_ = _side(139.5, -(wL(139.5) - .3)); prop_at('feeder', x_, z_, tuple(R[i_]), C[i_, 2] - .05)
x_, z_, i_ = _side(125, -(wL(125) - 1.4)); prop_at('cocoa', x_, z_, tuple(R[i_]), C[i_, 2] - .02)
_bunt = []
for s_ in range(395, 412):   # bunting past the shrine: where both poles stand on ground near the road's height
    i = int(s_); hs = [height_at(*(C[i, :2] + R[i] * sd * 8.0))[0] - C[i, 2] for sd in (-1, 1)]
    if all(-1.7 < h < 1.2 for h in hs): _bunt.append((max(abs(h) for h in hs), s_))
for _cost, s_ in sorted(_bunt):
    i = int(s_)
    if prop_at('bunting', float(C[i, 0]), float(C[i, 1]), tuple(T[i]), C[i, 2] - .05): print('bunting at', s_, round(_cost, 2)); break
for k, s_ in enumerate(range(452, 562, 21)):   # lanterns on the cabins' verges, alternating sides
    sd = 1 if k % 2 else -1
    if in_drive(s_, sd, 1.2) or abs(s_ - 474) < 5 or abs(s_ - WAY_GATE) < 8 or any(abs(s_ - q) < 2 for q in WAY_STRINGS): continue
    x_, z_, i_ = _side(s_, sd * ((wR(s_) if sd > 0 else wL(s_)) + .7)); prop_at('lantern', x_, z_, tuple(-R[i_] * sd), C[i_, 2] - .05)
_ps = SPURS['pass']
for (name_, k_), extra in ((('pass', 2), [('cocoa', 40, 11.8, 1)]), (('pass', 0), [('feeder', -28, 12.0, 1)])):
    c, hp = spur_pads(_ps)[k_]; into = pad_into(_ps, k_)
    for kind, deg, r, fc in extra:
        a = math.radians(deg); d = np.array((into[0] * math.cos(a) - into[1] * math.sin(a), into[0] * math.sin(a) + into[1] * math.cos(a)))
        g = c + d * r; e_ = prop_at(kind, float(g[0]), float(g[1]), tuple(-d * fc))
        if e_ is None: print('PASS LIFE SKIPPED', kind)
        else: PASS_PROPS.append(e_.name)
c, hp = spur_pads(_ps)[1]; into = pad_into(_ps, 1)   # the broken-down wagon: on the first pull-out's far side, nose along the road
_along = np.array((-into[1], into[0])); _bc = c + into * 2.6 + _along * 1.5
e_ = empty('PropAt_brokencar_0', B(float(_bc[0]), float(_bc[1]), hp)); e_.rotation_euler = (0, 0, math.atan2(_along[0], _along[1])); PASS_PROPS.append(e_.name)
_pp_ = [(o.location.x, -o.location.y) for o in bpy.data.objects if o.name in PASS_PROPS]
_last = -99.0
for j in range(20, len(_ps['C']) - 30, 6):   # lanterns on the pass's outer verges, about every 45 m, clear of its pads and props
    if _ps['S'][j] - _last < 45: continue
    for sd in (1, -1):
        g = _ps['C'][j, :2] + _ps['R'][j] * sd * (_ps['W'](_ps['S'][j]) + 4.8); x_, z_ = float(g[0]), float(g[1])
        if spur_near(x_, z_)[0] < 4.55 or any(math.hypot(x_ - px, z_ - pz) < 6 for px, pz in _pp_): continue
        if abs(height_at(x_, z_)[0] - _ps['C'][j, 2]) > 1.2: continue
        e_ = prop_at('lantern', x_, z_, tuple(-_ps['R'][j] * sd))
        if e_: PASS_PROPS.append(e_.name); _last = _ps['S'][j]; break
for s in (LEN - 22, LEN - 6):
    road_prop('lamp', s, -4.3, lambda i: -R[i], dz=-.04)
# street lamps along the whole road, every 24 m (lamp.gd lights them at dusk), 1.5 m past the asphalt's edge with the arm
# reaching over the lane (the model's arm runs along its -face). Left shoulder, except where the left has the lookout's
# pull-out, a guardrail or the snowman: there they stand on the right. None in a rock cut or on the bridge.
for s in np.arange(30.0, LEN - 30, 24.0):
    s = float(s)
    if cutk(s) > 0 or abs(s - BRIDGE_S) < 12:
        continue
    if (wL(s) > 2.85 or railw(s) > 0 or abs(s - SNOWMAN_S) < 8 or in_mouth(s, -1, 10)) and not in_mouth(s, 1, 10):
        road_prop('lamp', s, wR(s) + 1.5, lambda i: R[i], dz=-.04)
    else:
        road_prop('lamp', s, -(wL(s) + 1.5), lambda i: -R[i], dz=-.04)
# The way into town: PropAt_tw<key> is way_<key>.glb, PropAt_twy<name> a piece of way_yard.glb, PropAt_twcar<n> a parked car (godot/scripts/town_way.gd).
WAY_OCC = []   # (x, z, r) the lots' things stand on: no pine and no tuft of grass comes nearer
def way_near(x, z): return min(math.hypot(x - a, z - b) - r for a, b, r in WAY_OCC)
def way_at(s, lat):
    i = min(int(s), len(C) - 2); f = s - i; g = C[i, :2] * (1 - f) + C[i + 1, :2] * f + R[i] * lat; return float(g[0]), float(g[1]), i
def way_prop(kind, s, lat, r, yaw_=0.0, y=None, sink=.0):   # yaw_ 0 faces the road, 180 away from it, + turns it left as you look at its front
    x, z, i = way_at(s, lat); f = -R[i] * (1 if lat >= 0 else -1); a = math.atan2(f[0], f[1]) + math.radians(yaw_); WAY_OCC.append((x, z, r))
    prop_at('tw' + kind, x, z, (math.sin(a), math.cos(a)), (height_at(x, z)[0] if y is None else y) - sink)
for s, lat, key in WAY: way_prop(key, s, lat, 1.0); WAY_OCC.append((*way_at(s, lat + math.copysign(3.2, lat))[:2], 7.0))
WAY_OCC.append((*way_at(523, 15)[:2], 4.0)); WAY_OCC.append((*way_at(542, 15)[:2], 4.0))   # the garage, the glasshouse
for s, key in [(WAY_GATE, 'gate')] + [(q, 'string') for q in WAY_STRINGS]:
    x, z, i = way_at(s, 0); prop_at('tw' + key, x, z, tuple(-T[i]), float(C[i, 2])); [WAY_OCC.append((*way_at(s, g * 6.2)[:2], 1.2)) for g in (-1, 1)]
s, lat = WAY_YARD; way_prop('fire', s, lat, 3.4)
for kind, s, lat, r, a in (('ysnowman', 522.6, -9.0, .7, 20), ('yfort', 521.5, -17.0, 2.2, 160), ('ytable', 511.4, -13.6, 1.5, 78), ('yhaybale', 513.6, -9.6, .7, 35), ('yhaybale', 519.6, -10.3, .7, -30), ('ysleds', 524.5, -14.0, .8, -30), ('ywoodpile', 513.2, -18.6, 1.3, 14),
                           ('ypostred', 487.4, 5.7, .5, 0), ('ypostgreen', 500.6, -5.9, .5, 0), ('ypostblue', 513.2, 5.7, .5, 0), ('ypostred', 529, 5.7, .5, 0), ('ypostblue', 542.6, -5.7, .5, 0), ('ypostgreen', 549.6, 5.7, .5, 0),
                           ('ywoodpile', 501.0, 20.0, 1.3, 90), ('ysnowman', 503.0, 11.0, .7, -15), ('ybirdhouse', 494.6, 8.4, .4, 0), ('ybirdhouse', 536.2, -9.2, .4, 25), ('ysleds', 519.0, 14.5, .8, 40), ('yhaybale', 484.2, -13.6, .7, 80), ('yhaybale', 484.5, -14.9, .7, 100)):
    way_prop(kind, s, lat, r, a, sink=.03)
for s0, s1, lat, turn in ((480.6, 486.6, -7.4, 0), (487.2, 493.2, -7.4, 0), (492.0, 495.0, 7.6, 0), (507.4, 513.4, -7.4, 0), (518.6, 524.6, -7.4, 0), (500.0, 506.0, 7.2, 0), (543.0, 546.0, -7.8, 0), (532.4, 535.4, -7.6, 0)):   # split rail, three metres a length
    for k in range(round((s1 - s0) / 3)):
        x, z, i = way_at(s0 + 1.5 + 3 * k, lat)
        if in_drive(s0 + 1.5 + 3 * k, 1 if lat > 0 else -1, 1.3) or any(math.hypot(x - p[0], z - p[1]) < 1.9 for p in POLES): print('no fence at', s0 + 1.5 + 3 * k, lat); continue
        way_prop('yfence', s0 + 1.5 + 3 * k, lat, 1.5)
for n, (s, lat, a) in enumerate(((497.5, 14.6, 180), (516.5, 14.0, 180), (549.5, -14.5, 178), (554, 13.4, 3), (505, -13.6, 2))):   # nose to the garage end, or backed in
    way_prop('car%d' % n, s, lat, 2.2, a)
for s, sd, hw, to in WAY_DRIVES: x, z, i = way_at(s, sd * 8.0); prop_at('twdrive', x, z, tuple(-R[i] * sd), height_at(x, z)[0]); WAY_OCC.append((x, z, hw + .8))
# PropAt_twmaple: a maple in a front yard, clear of the windows, doors and drives (road_scatter.gd plants it, with its fallen leaves).
# PropAt_twhill: the lot kept for the children's sledding hill (road_people.gd), from its foot up.
for s, lat in ((467.5, -9.2), (487.2, -10.0), (508.7, -9.8), (526.2, -9.6), (535.2, -12.2), (546.3, -10.4), (553.4, -9.6), (500.8, 10.0), (519.7, 9.8), (551.2, 8.8)): way_prop('maple', s, lat, 1.6)
for lat in (13.0, 21.0): way_prop('hill', 537.5, lat, 4.0)
# the trodden snow of the drives and paths, five points across like the village's paths
_dv, _df = [], []; _drg = random.Random(12)
for s, sd, hw, to in WAY_DRIVES:
    lat0 = sd * ((wR(s) if sd > 0 else wL(s)) - .1); P_ = [np.array(way_at(s, lat0)[:2])] + [np.array(way_at(*q)[:2]) for q in to]; D_ = []
    for a_, b_ in zip(P_, P_[1:]): n = max(2, int(np.linalg.norm(b_ - a_) / .5)); D_ += [a_ + (b_ - a_) * k / n for k in range(n)]
    D_.append(P_[-1])
    for k, q in enumerate(D_):
        t_ = D_[min(k + 1, len(D_) - 1)] - D_[max(k - 1, 0)]; t_ = t_ / np.linalg.norm(t_); w_ = hw * (1 + .5 * max(0, 1 - k / 2.5)) * (.95 + .10 * _drg.random()) * (1 if k < len(D_) - 2 else .8)   # flared where it meets the road
        for e_ in (-1, -.86, -.5, 0, .5, .86, 1):
            px, pz = q[0] - t_[1] * e_ * w_, q[1] + t_[0] * e_ * w_; hh = max(h_[1].z for h_ in (o.ray_cast(Vector(B(px, pz, 80)), Vector((0, 0, -1))) for o in bpy.data.objects if o.name.startswith('Road_terrain') and o.type == 'MESH') if h_[0])
            near = float(sm(6.0, 3.2, abs(height_at(px, pz)[1]))); hh = hh * (1 - near) + max(hh, float(C[way_at(s, 0)[2], 2]) - .035) * near   # up flush with the asphalt's edge
            _dv.append(B(px, pz, hh + (.035 if abs(e_) < .9 else -.05) + (.025 if abs(e_) == .86 else 0)))
        if k: m = len(_dv) - 14; _df.extend((m + j, m + j + 7, m + j + 8, m + j + 1) for j in range(6))
_dr = mesh_of('Look_waydrives', _dv, _df, TRAIL)
for p_ in _dr.data.polygons:
    p_.use_smooth = True
    if p_.normal.z < 0: p_.flip()
objs.append(_dr)
# the fishing village on the valley's east shore (docs/superpowers/specs/2026-12-22-fishing-village-design.md): clay models from
# build_village.py, set down here because this file knows the ground. The harbour (angle 84) is one frame for the quay, the pier,
# the bait shop and the boathouse; the land steps up behind it: gear and the fire ring, the shore row, the lane, the back row.
# Every fv<key> is village_<key>.glb, fvg<name> a piece of village_gear.glb (godot/scripts/fishing_village.gd).
def polar(a_deg, r): a = math.radians(a_deg); return BASIN[0] + math.sin(a) * r, BASIN[1] + math.cos(a) * r
_land = [o for o in bpy.data.objects if o.name.startswith('Road_terrain') and o.type == 'MESH']
def gy(x, z):   # the ground you see in the valley: the shore's bank where it is, the terrain's own triangles where they are higher
    d = math.hypot(x - BASIN[0], z - BASIN[1]); a = math.atan2(x - BASIN[0], z - BASIN[1])
    hits = [h[1].z for h in (o.ray_cast(Vector(B(x, z, 80)), Vector((0, 0, -1))) for o in (shore, *_land)) if h[0]]
    return max(hits) if hits else max(FLOOR + .07 if d < lake_r(a) else -1e9, height_at(x, z)[0])
OCC = []   # (x, z, r) taken by the village, so nothing lands on anything else
def vprop(kind, x, z, face, r, sink=.04, sc=1.0, y=None):
    for ox, oz, orr in OCC:
        if math.hypot(x - ox, z - oz) < r + orr - .15: print('VILLAGE OVERLAP', kind, round(x, 1), round(z, 1), 'with', round(ox, 1), round(oz, 1), orr, 'gap', round(math.hypot(x - ox, z - oz) - r - orr, 2))
    OCC.append((x, z, r))
    if y is None: y = min(gy(x + dx * r * .6, z + dz * r * .6) for dx, dz in ((0, 0), (-1, -1), (1, -1), (-1, 1), (1, 1))) - sink
    return prop_at(kind, x, z, face, y, sc)
def local(c, f, lx, lz): return c[0] + f[1] * lx + f[0] * lz, c[1] - f[0] * lx + f[1] * lz   # the prop's +X is (fz, -fx)
def yaw(f, deg): a = math.atan2(f[0], f[1]) + math.radians(deg); return math.sin(a), math.cos(a)
def lakeward(a): return -math.sin(math.radians(a)), -math.cos(math.radians(a))
lane_pts = [polar(a, 39.0 + .6 * math.sin(a * .21)) for a in range(32, 146, 3)]
DA = 84.0; hc, hf = polar(DA, 22.4), lakeward(DA)
prop_at('fvharbour', hc[0], hc[1], hf, FLOOR)
for lx in range(-9, 10, 3): OCC.append((*local(hc, hf, lx, 1.0), 1.7))   # the quay, the shop, the boathouse and the pier keep the shore to themselves
for lx, lz in ((5.8, 5.2), (-6.4, 6), (0, 6), (0, 11), (-5, 12)): OCC.append((*local(hc, hf, lx, lz), 2.2))
# (key, angle, how far out its front wall stands, turn, half width, depth, door x or None)
VILLAGE = [('cota', 43, 31.4, 5, 2.9, 4.8, 1.25), ('smoke', 54.5, 30.4, 14, 1.55, 3.0, -.55), ('netloft', 98.5, 31.0, -6, 3.0, 5.0, 0), ('cotc', 127, 31.2, -4, 2.6, 5.2, -1.0),
           ('cotb', 57, 43.6, 6, 3.2, 4.4, 0), ('cotd', 69.5, 44.2, -5, 2.7, 4.2, -1.35), ('cota', 82, 43.4, 3, 2.9, 4.8, 1.25), ('cotc', 94.5, 44.4, 6, 2.6, 5.2, -1.0), ('cotb', 123, 43.8, -7, 3.2, 4.4, 0)]   # the river from the falls (falls_course.py V_ANG 112) runs between 105 and 119: two cottages and the sauna stand past it
doors = []
def fv(key, a, r, turn, hw, d):   # the front wall's middle on the ground there; a stone foot takes up the slope behind
    c = polar(a, r); f = yaw(lakeward(a), turn); front = min(gy(*local(c, f, lx, .3)) for lx in (-hw, 0, hw)); back = max(gy(*local(c, f, lx, -d)) for lx in (-hw, 0, hw))
    y = front - .02; m = local(c, f, 0, -d / 2); rr = max(hw, d / 2) + .35
    for ox, oz, orr in OCC:
        if math.hypot(m[0] - ox, m[1] - oz) < rr + orr - .3: print('VILLAGE OVERLAP', key, a, r, 'gap', round(math.hypot(m[0] - ox, m[1] - oz) - rr - orr, 2))
    OCC.append((*m, rr)); prop_at('fv' + key, c[0], c[1], f, y); print('fv', key, a, 'ground front %.2f back %.2f floor %.2f' % (front - FLOOR, back - FLOOR, y - FLOOR)); return c, f
for key, a, r, turn, hw, d, dx in VILLAGE:
    c, f = fv(key, a, r, turn, hw, d); doors.append((local(c, f, dx, 1.3), r < 40, c, f, hw, d))
sauna, sface = fv('sauna', 138, 28.6, -8, 1.4, 3.4)
fire = polar(86.5, 33.4); vprop('fvfire', fire[0], fire[1], yaw(lakeward(86.5), 180), 2.5, sink=.0)
# the gear: (piece, angle, radius, turn from facing the lake, how much room it takes)
for k_, a, r, t, rr in (('rack', 70.5, 31.2, 8, 1.7), ('rack', 62.5, 30.6, -6, 1.7), ('sled', 66.5, 34.6, 60, .9), ('barrels', 58.8, 29.3, 20, .7), ('pots', 96.8, 28.8, -10, 1.3), ('nets', 124.4, 27.6, 40, 1.1), ('buoys', 92.2, 28.6, 10, .6),
                        ('dory', 130.6, 27.6, 78, 1.9), ('bench', 120.3, 27.6, 0, .8), ('bench', 78.8, 29.4, 6, .8), ('well', 77.3, 36.4, 20, 1.1), ('woodpile', 134.0, 34.4, -75, 1.2), ('woodpile', 63.4, 46.0, 90, 1.2),
                        ('woodpile', 101.3, 46.0, -90, 1.2), ('laundry', 88.3, 46.3, 12, 1.5), ('laundry', 50.4, 35.5, 10, 1.3), ('mittens', 73.2, 37.6, 20, .3), ('cat', 79.4, 42.0, 30, .3), ('snowman', 74.6, 42.0, -14, .6), ('barrels', 88.0, 43.1, 0, .7), ('sled', 100.7, 42.4, -50, .9), ('barrels', 47.6, 30.4, 0, .7),
                        ('lamp', 46.0, 41.0, 180, .3), ('lamp', 64.0, 41.0, 180, .3), ('lamp', 76.0, 40.9, 180, .3), ('lamp', 90.0, 41.0, 180, .3), ('lamp', 105.4, 41.2, 180, .3), ('lamp', 118.6, 41.2, 180, .3), ('lamp', 80.0, 27.4, 90, .3), ('lamp', 120.4, 33.6, 60, .3), ('lamp', 140.0, 40.8, 180, .3)):
    x, z = polar(a, r); f = yaw(lakeward(a), t if k_ != 'lamp' else t - 180)
    vprop('fvg' + k_, x, z, f, rr, sink=.05)
sg = polar(37.8, 42.6); vprop('fvgsign', sg[0], sg[1], (-.93, .37), 1.2, sink=.05)   # faces whoever comes off the lane
for k_, lx, lz, h, t in (('cat', 3.95, -.55, .80, 150), ('gull', 1.155, 12.7, 1.80, 40), ('gull', -3.485, 10.5, 1.80, -70), ('gull', 9.515, 3.12, 1.80, 15)):   # on the planks and the pile tops
    p = local(hc, hf, lx, lz); prop_at('fvg' + k_, p[0], p[1], yaw(hf, t), FLOOR + h)
for a, k_ in ((140, 'stone1'), (34, 'stone3'), (212, 'stone2'), (160, 'stone1')):
    p = polar(a, lake_r(math.radians(a)) + 2.4); prop_at('pond' + k_, p[0], p[1], lakeward(a), gy(*p) - .08, 1.8)
# more reeds and half-buried stones in clumps where the shore bends, so the ice meets the land with something growing through it
srng = random.Random(41)
for a0, n in ((70, 3), (98, 3), (128, 4), (150, 3), (18, 4), (350, 3), (185, 3)):
    for k in range(n):
        a = a0 + srng.uniform(-4, 4); r = lake_r(math.radians(a)) + srng.uniform(-.6, 1.6); x, z = polar(a, r)
        if any(math.hypot(x - ox, z - oz) < orr + .6 for ox, oz, orr in OCC): continue
        kind = srng.choice(('reedsA', 'reedsB', 'reedsA', 'stone1', 'stone2', 'stone3'))
        prop_at('pond' + kind, x, z, (srng.uniform(-1, 1), srng.uniform(-1, 1)), gy(x, z) - (.08 if kind.startswith('stone') else .03), srng.uniform(1.0, 1.7))

# the river from the falls: a footbridge where the lane crosses it, and one across the pool, behind the falling water and under the cliff's lip
_va = math.radians(FC_.V_ANG); _vt = (math.cos(_va), -math.sin(_va))
for kind, r_, fr in (('vbridge', 39.0, 3.6), ('vfallsbridge', 63.2, 2.0)):
    c = polar(FC_.V_ANG, r_); vprop(kind, c[0], c[1], (-math.sin(_va), -math.cos(_va)), fr, y=(FLOOR + 1.35 if kind == 'vbridge' else FC_.V_POOL_Y))
# past the river, and by the falls: the ice house, the fish stall, nets being mended (road_life.gd), a seat and lanterns (build_falls_village.py)
for kind, a, r_, turn, fr in [('vicehouse', 138, 46, 200, 2.0), ('vfishstall', 131.6, 42.2, 0, 1.7), ('vnetrack', 144.5, 35.5, 0, 1.6), ('vbench', 105.8, 55.5, 60, .8), ('vlantern', 103.5, 58.8, 0, .3), ('vlantern', 120.5, 58.8, 0, .3)]:
    p = polar(a, r_); f = yaw(lakeward(a), turn); vprop(kind, p[0], p[1], f, fr, sink=.05)
# maples among the cabins, their leaves on the snow round them
_lr = random.Random(12)
for n_, a, r_ in ((1, 76, 49.5), (2, 116.5, 49.5), (3, 146, 41.5), (2, 50, 48.8), (1, 28, 36.0), (3, 97.5, 58.5), (2, 129.5, 52.5)):
    p = polar(a, r_); vprop('vmaple%d' % n_, p[0], p[1], (math.sin(a * 7), math.cos(a * 7)), .8, sink=.02, sc=_lr.uniform(.8, .95))
    for k in range(60):
        q_, d_ = _lr.uniform(0, math.tau), .6 + 5.5 * _lr.random() ** .8; x, z = p[0] + math.cos(q_) * d_, p[1] + math.sin(q_) * d_
        if any(math.hypot(x - ox, z - oz) < orr * .9 for ox, oz, orr in OCC[:-1]) or FC_.run_near(x, z)[0] < 4.4 or math.hypot(x - BASIN[0], z - BASIN[1]) < lake_r(math.atan2(x - BASIN[0], z - BASIN[1])) + 1.5: continue
        prop_at('vlitter%d' % _lr.choice((1, 2, 3)), x, z, (math.sin(k), math.cos(k)), gy(x, z) + .03, _lr.uniform(.2, .32))
for i, s_, d_ in ((6, 1, 3.3), (10, -1, 3.0), (11, -1, 3.7), (17, 1, 3.1), (18, 1, 3.8), (21, -1, 3.2), (28, 1, 3.0), (29, -1, 3.4), (34, 1, 3.2)):   # reeds along the village's river
    _P = FC_.VILLAGE_RIVER
    if i + 1 >= len(_P): continue
    t_ = _P[i + 1, :2] - _P[i, :2]; t_ = t_ / np.linalg.norm(t_); x, z = _P[i, 0] - t_[1] * s_ * d_, _P[i, 1] + t_[0] * s_ * d_
    if abs(math.hypot(x - BASIN[0], z - BASIN[1]) - 39) > 3.2: prop_at('vreeds', x, z, (math.sin(i * 3.7), math.cos(i * 3.7)), float(_P[i, 2]) + .28, .85 + .05 * (i % 7))
# rocks along the wild rivers (mountain_road.gd draws each kind as one MultiMesh)
for _P, _w in FC_.RUNS[:2]:
    for i in range(4, len(_P) - 6):
        t_ = _P[i + 1, :2] - _P[i, :2]; t_ = t_ / np.linalg.norm(t_)
        for s_ in (-1, 1):
            if _lr.random() > .34: continue
            d_ = _w + _lr.uniform(-.2, 1.5); x, z = _P[i, 0] - t_[1] * s_ * d_, _P[i, 1] + t_[0] * s_ * d_
            prop_at('wrock%d' % _lr.choice((1, 2, 2, 3)), x, z, (math.sin(i * 3.7), math.cos(i * 3.7)), float(_P[i, 2]) + .08, _lr.uniform(.7, 1.3))
# paths: the lane and a trodden way from every door, down to the quay and the shore. Five points across (u in UV.x, metres along in
# UV.y), lying on the terrain's own triangles; godot/shaders/village_path.gdshader wears them in, their edges ragged and soft.
PUV = []
def strip(v, f, pts, w, rng, lift=.03):
    dense = []; pts = [np.array(q, float) for q in pts]; ext = [2 * pts[0] - pts[1], *pts, 2 * pts[-1] - pts[-2]]
    for i in range(1, len(ext) - 2):   # a smooth line, so no path turns a corner like a ruler
        p0, p1, p2, p3 = ext[i - 1:i + 3]; n = max(2, int(np.linalg.norm(p2 - p1) / .45))
        for k in range(n): t = k / n; dense.append(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    dense.append(ext[-2]); run = 0.0
    for i, q in enumerate(dense):
        a_, b_ = dense[max(i - 1, 0)], dense[min(i + 1, len(dense) - 1)]; t = (b_ - a_) / (np.linalg.norm(b_ - a_) or 1); nx, nz = -t[1], t[0]
        if i: run += float(np.linalg.norm(q - dense[i - 1]))
        ww = w * 1.5 * (.94 + .12 * rng.random()) * min(1, (i + 1.5) / 4, (len(dense) - i + .5) / 4) / 2
        for k in range(5): e = (k / 2 - 1) * ww; px, pz = q[0] + nx * e, q[1] + nz * e; v.append(B(px, pz, gy(px, pz) + lift)); PUV.append((k / 4, run))
        if i: m = len(v) - 10; f.extend((m + k, m + k + 5, m + k + 6, m + k + 1) for k in range(4))
pv_, pf_ = [], []; prng = random.Random(42)
_k = [i for i, q in enumerate(lane_pts) if FC_.run_near(*q)[0] < 2.9]   # the lane stops at each end of its bridge
strip(pv_, pf_, lane_pts[:_k[0]], 1.7, prng); strip(pv_, pf_, lane_pts[_k[-1] + 1:], 1.7, prng)
for a0, a1, a2 in ((103, 104.5, 105.4), (121, 119.5, 118.6)): strip(pv_, pf_, [polar(a0, 39.4), polar(a1, 48), polar(a1, 57), polar(a2, 62.6)], 1.0, prng)   # up to both ends of the bridge under the falls
gang = local(hc, hf, 0, -4.7)
strip(pv_, pf_, [min(lane_pts, key=lambda q: math.hypot(q[0] - polar(80.5, 39)[0], q[1] - polar(80.5, 39)[1])), polar(80.8, 35.5), polar(82.6, 30.5), gang], 1.6, prng)
strip(pv_, pf_, [gang, polar(75, 27.6), polar(68, 27.8), polar(60, 27.4)], 1.0, prng)   # along the shore to the racks and the smokehouse
strip(pv_, pf_, [gang, polar(93, 26.9), polar(97, 26.9), polar(100, 29.4)], 1.0, prng)   # and to the net loft
strip(pv_, pf_, [polar(82.2, 31.5), polar(84.2, 32.4)], 1.1, prng)
for dp, inner, c, f, hw, d in doors:
    if inner:   # round the building's side to the lane behind it, and a few steps down toward the shore
        g = 1 if (dp[0] - c[0]) * f[1] - (dp[1] - c[1]) * f[0] >= 0 else -1
        side, back = local(c, f, g * (hw + 1.1), .4), local(c, f, g * (hw + 1.1), -d - .5); best = min(lane_pts, key=lambda q: math.hypot(q[0] - back[0], q[1] - back[1]))
        strip(pv_, pf_, [local(c, f, (dp[0] - c[0]) * f[1] - (dp[1] - c[1]) * f[0], .5), dp, side, back, best], .95, prng)
    else:
        best = min(lane_pts, key=lambda q: math.hypot(q[0] - dp[0], q[1] - dp[1]))
        strip(pv_, pf_, [local(c, f, (dp[0] - c[0]) * f[1] - (dp[1] - c[1]) * f[0], .5), dp, best], .95, prng)
strip(pv_, pf_, [polar(134, 39.2), polar(134.4, 32), polar(135.4, 27.8), local(sauna, sface, -.35, 1.1)], .9, prng)
strip(pv_, pf_, [local(sauna, sface, -.35, 1.1), polar(139, lake_r(math.radians(139)) + .6)], .85, prng)
_vp = mesh_of('Village_paths', pv_, pf_, mat('TrailSnow', 0xC9D2E0, .95)); _uv = _vp.data.uv_layers.new(name='UVMap')
for l_ in _vp.data.loops: _uv.data[l_.index].uv = (PUV[l_.vertex_index][0], 1 - PUV[l_.vertex_index][1])   # (the exporter flips v back)
for p_ in _vp.data.polygons: p_.use_smooth = True
vista.append(face_up(_vp))

# wind drifts: long low mounds in the lee of the cabins and along the shore; ground snow so they blend
dv_, df_ = [], []; drng = random.Random(43)
def mound(cx, cz, L, Wd, H, ang):
    if lane_near(cx, cz)[0] < L / 2 + LANE_W + 1: return   # never across the village lane
    ca, sa = math.cos(ang), math.sin(ang); b0 = len(dv_); RN, AN = 4, 12
    dv_.append(B(cx, cz, gy(cx, cz) + H))
    for ri in range(1, RN + 1):
        t = ri / RN
        for k in range(AN):
            a = k / AN * math.tau; lx, lz = math.cos(a) * L / 2 * t, math.sin(a) * Wd / 2 * t * (1.25 if math.sin(a) > 0 else .8)   # steeper in the lee
            x, z = cx + lx * ca - lz * sa, cz + lx * sa + lz * ca
            h = H * (1 - t * t) * (.85 + .3 * drng.random()) if ri < RN else -.25
            dv_.append(B(x, z, gy(x, z) + h))
    for k in range(AN): df_.append((b0, b0 + 1 + k, b0 + 1 + (k + 1) % AN))
    for ri in range(RN - 1):
        for k in range(AN):
            p0 = b0 + 1 + ri * AN; df_.append((p0 + k, p0 + AN + k, p0 + AN + (k + 1) % AN, p0 + (k + 1) % AN))
for a, r, L, Wd, H in ((82, 64, 11, 4, .85), (126, 47, 7, 3, .5), (40, 49, 8, 3, .6),
                       (26, 37, 6, 2.6, .5), (170, 30, 8, 3, .5),
                       (198, 30, 7, 2.6, .45), (332, 30, 8, 3, .5), (8, 30, 6, 2.4, .4), (142, 54, 9, 3.4, .7), (24, 52, 8, 3, .6)):
    x, z = polar(a, r)
    if lake_d(x, z) < L / 2 + 1 or any(math.hypot(x - ox, z - oz) < orr + L * .3 for ox, oz, orr in OCC): print('DRIFT SKIPPED', a, r); continue
    mound(x, z, L, Wd, H, math.radians(90 - a) + drng.uniform(-.25, .25))
vista.append(face_up(mesh_of('Vista_drifts', dv_, df_, ground)))

# granite outcrops on the hillsides (roadside.glb Road_outcropA/B/C): crags (B) where the road runs along a drop, scatters
# (C) on the banks; a few on the valley's far slope. Never on the road's shoulder, the creek or the lake.
orng = random.Random(23)
# the way into town was laid out after all this: the rocks, grass and pines are still drawn round what stood there before it (the log
# cabins, a woodpile, a feeder, bunting, two lanterns), so nothing moves anywhere else along the road; what lands on its lots goes afterwards
WAY_WAS = [(84.88, 513.05), (95.0, 449.74), (109.68, 503.71), (88.63, 483.89), (115.57, 469.85), (105.85, 509.46), (91.04, 489.51), (110.02, 429.33), (97.22, 477.68), (113.48, 416.13)]
WAY_NEW = {e.name for e in bpy.data.objects if e.name.startswith(('PropAt_tw', 'PropAt_chop')) or (e.name.startswith('PropAt_feeder') and math.hypot(e.location.x - 89.23, -e.location.y - 494.61) < .1)}
spots = [(e.location.x, -e.location.y) for e in bpy.data.objects if e.name.startswith('PropAt_') and e.name not in WAY_NEW] + WAY_WAS
spots += [(x, z) for (x, z, h, i) in POLES]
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
    if bd < 34 or lake_d(x, z) < 6 or abs(z - creek_z(x)) < 7 or not clear_at(x, z, 10): continue
    if lat2 < 0 and LOOK[0] - 20 < S[j] < LOOK[1] + 20: continue   # keep the lookout's view open
    kind = 'outcropB' if (lat2 < 0 and railw(S[j]) > .3) or orng.random() < .25 else orng.choice(('outcropA', 'outcropA', 'outcropC'))
    y = min(height_at(x + dx * sc, z + dz * sc)[0] for dx, dz in ((0, 0), (-2, -1.5), (2, -1.5), (-2, 1.5), (2, 1.5))) - .05
    prop_at(kind, x, z, (orng.uniform(-1, 1), orng.uniform(-1, 1)), y, sc); spots.append((x, z)); placed += 1
for a in (172, 184, 196, 208, 230):   # the valley's far slope, round from the village (the road runs past its west side)
    a_ = math.radians(a + orng.uniform(-8, 8)); r = orng.uniform(36, 52); x, z = BASIN[0] + math.sin(a_) * r, BASIN[1] + math.cos(a_) * r
    j = height_at(x, z)[2]
    if math.hypot(x - C[j, 0], z - C[j, 1]) < 25 or lake_d(x, z) < 6: continue
    prop_at(orng.choice(('outcropA', 'outcropB')), x, z, (-math.sin(a_), -math.cos(a_)), None, orng.uniform(1.2, 2.0))
# reeds and stones on the lake shore and the creek banks (1.0 pond.gltf), dry grass and branches poking through the road's verges (1.0's
# holly shrub read as bare green boxes at the roadside)
for k in range(14):
    a_ = math.radians(k * 360 / 14 + orng.uniform(-9, 9)); r = lake_r(a_) + orng.uniform(.2, 1.4)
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
for i in range(0, len(LS), 2):   # the village lane's centreline (mountain_road.gd lane_path: the --village check drives it)
    empty('LanePt_%03d' % i, B(LC[i, 0], LC[i, 1], LC[i, 2]))
PC_ = SPURS['pass']['C']
for i in range(0, len(PC_), 2):   # the pass road's centreline (mountain_road.gd pass_path: the --pass check drives it)
    empty('PassPt_%03d' % i, B(PC_[i, 0], PC_[i, 1], PC_[i, 2]))
for k_, (c, hp, into) in enumerate(SPURS['pass']['xpads']):   # where the pull-outs are, facing the view (sightseeing.gd)
    e = empty('PassView_%d' % k_, B(c[0], c[1], hp)); e.rotation_euler = (0, 0, math.atan2(into[0], into[1]))
e = empty('PassView_%d' % len(SPURS['pass']['xpads']), B(PC_[-1, 0], PC_[-1, 1], PC_[-1, 2]))
e.rotation_euler = (0, 0, math.atan2(SPURS['pass']['T'][-1, 0], SPURS['pass']['T'][-1, 1]))   # the summit
def park(name, s):
    i = int(s); g = C[i, :2] + R[i] * (2.8 + PAD / 2 + .55); e = empty(name, B(g[0], g[1], C[i, 2]))
    return e
park('ParkStart', 9); park('ParkEnd', LEN - 9)
te = empty('TownAt', B(TE[0], TE[1], TH)); te.rotation_euler = (0, 0, TROT)   # where the town street goes (world.gd)
# no bay lines or signpost at the inn's end: they marked the old scene switch (Christian 2026-12-12)
rng = random.Random(7)
treespots = []
count = 0
CAB = [
    (e.location.x, -e.location.y, 3.5 * e.scale.x if '_outcrop' in e.name else 8) for e in bpy.data.objects
    if e.name.startswith('PropAt_') and not e.name.startswith(('PropAt_cover', 'PropAt_pond')) and e.name not in WAY_NEW and e.name not in PASS_PROPS] + [(x, z, 8) for x, z in WAY_WAS]
CAB += [(x, z, 2.6) for (x, z, h, i) in POLES]
# the road's scatter runs exactly as it did before the high pass (the same draws, the same trees everywhere else); the trees it
# puts on the pass road or round its props are taken away afterwards
_pass_sp = SPURS.pop('pass')
def in_cliff(x, z):   # the ground the village's cliffs stand on (build_village.py), and the rivers'
    d = math.hypot(x - BASIN[0], z - BASIN[1]); a = math.degrees(math.atan2(x - BASIN[0], z - BASIN[1])) % 360
    return (18 < a < 164 and 60 < d < 95) or run_d(x, z) < 7.5
def grove(x, z): return math.sin(x * .045 + 1.3) * math.sin(z * .05 + .4) + .5 * math.sin(x * .11 - z * .07 + 2.0)
for _ in range(20000):
    if count >= 1100: break
    if rng.random() < .7:   # most within sight of the road (the fog hides the rest)
        s_ = rng.uniform(0, LEN); i_ = int(s_); g = C[i_, :2] + R[i_] * rng.choice((-1, 1)) * rng.uniform(6.5, 55)
        x, z = float(g[0]), float(g[1])
        if not (XOLD + 6 < x < xs1 - 6 and zs0 + 6 < z < zs1 - 6): continue
    else:
        x, z = rng.uniform(XOLD + 6, xs1 - 6), rng.uniform(zs0 + 6, zs1 - 6)
    h, lat, i = height_at(x, z)
    d = math.hypot(x - C[i, 0], z - C[i, 1])
    if d < 6.5: continue
    if z < SEAM + 10 or town_dist(x, z) < 6: continue   # the inn's own woods (forest.gd) and the town
    if lat < 0 and railw(S[i]) > .01 and d < 10: continue
    if lat > 0 and d < max(wR(S[i]) + 8.5, 0) and (cutk(S[i]) > .05 or abs(d - wR(S[i]) - 5.6) < 2.4): continue   # rock cuts, the wires
    if math.hypot(x - BASIN[0], z - BASIN[1]) < 31 or lake_d(x, z) < 5 or abs(z - creek_z(x)) < 5 or any(math.hypot(x - cx, z - cz) < cr for cx, cz, cr in CAB): continue
    if rng.random() < .85 * float(sm(450, 540, S[i])): continue   # the woods thin out toward the town
    woods = S[i] < 100   # beat 1 is deep woods; past it, groves and clearings
    if not woods and rng.random() > .2 + .8 * float(sm(-.5, .5, grove(x, z))): continue
    # keep the trees thinner right at the road and not on top of one another
    if any(math.hypot(x - tx, z - tz) < (3.2 if woods else 3.8) for tx, tz in treespots): continue
    treespots.append((x, z))
    if lane_near(x, z)[0] < 7.5 or in_cliff(x, z): continue   # off the village lane
    e = empty('TreeAt_%d_%03d' % (rng.randint(1, 4), count), B(x, z, h - .05))
    sc = rng.uniform(.4, .7) if rng.random() < .2 else rng.uniform(.8, 1.45)   # a fifth are young trees
    e.rotation_euler = (0, 0, rng.uniform(0, 6.28)); e.scale = (sc, sc, sc * rng.uniform(.92, 1.1))
    count += 1
SPURS['pass'] = _pass_sp
_pp = [(o.location.x, -o.location.y) for o in bpy.data.objects if o.name in PASS_PROPS]
for o in [o for o in bpy.data.objects if o.name.startswith('TreeAt_') and '_g' not in o.name]:
    x, z = o.location.x, -o.location.y
    if x < -40 and (lane_near(x, z)[0] < 7.5 or any(math.hypot(x - px, z - pz) < 8 for px, pz in _pp)):
        bpy.data.objects.remove(o, do_unlink=True)
    elif x < -40 and lane_near(x, z)[0] < 20:   # its ground was the uncut hillside while the pass was set aside
        o.location.z = height_at(x, z)[0] - .05
for o in [o for o in bpy.data.objects if o.name.startswith(('TreeAt_', 'PropAt_cover', 'PropAt_outcrop'))]:   # nothing wild left on the way into town's lots
    h_, lat_, i_ = height_at(o.location.x, -o.location.y)
    if 452 < S[i_] < 560 and abs(lat_) < (7.5 if 'cover' in o.name and S[i_] < 466 else 22.5) and way_near(o.location.x, -o.location.y) < 1.0: bpy.data.objects.remove(o, do_unlink=True)
CAB += [(e.location.x, -e.location.y, 3.5 * e.scale.x if '_outcrop' in e.name else 8) for e in bpy.data.objects if e.name in PASS_PROPS]
# groves round the far village, by hand: a big old pine leading each, younger ones round it, a few lone trees between the yards; the
# lookout's line of sight over the lake stays open. Named TreeAt_<kind>_g<n>: road_scatter.gd plants these every day (no clearings).
grng = random.Random(31); ng = 0
def path_d(x, z):
    best = 99.0
    for v_ in pv_[2::5]: best = min(best, math.hypot(x - v_[0], z + v_[1]))   # each row's middle
    return best
for a0, r0, n, sp in ((58, 63, 6, 6), (84, 68, 8, 7), (108, 63, 6, 6), (131, 55, 5, 5), (30, 47, 5, 5), (16, 37, 3, 3.5), (143, 42, 4, 4),
                      (50, 52, 1, 0), (112, 53, 1, 0), (74, 57, 2, 2), (166, 34, 4, 4), (192, 37, 3, 4), (318, 35, 4, 5), (346, 37, 3, 4)):
    lead = True
    for _ in range(n * 6):
        if n <= 0: break
        a = a0 + math.degrees(grng.uniform(-sp, sp) / r0); r = r0 + grng.uniform(-sp, sp) * .7; x, z = polar(a, r)
        if lake_d(x, z) < 3.5 or any(math.hypot(x - ox, z - oz) < orr + 1.4 for ox, oz, orr in OCC): continue
        if path_d(x, z) < 1.6 or any(math.hypot(x - tx, z - tz) < 2.3 for tx, tz in treespots): continue
        sc = grng.uniform(1.25, 1.5) if lead else (grng.uniform(.45, .65) if grng.random() < .3 else grng.uniform(.75, 1.15))
        if lane_near(x, z)[0] < 7.5 or run_d(x, z) < 4.5 or in_cliff(x, z): continue   # off the village lane
        e = empty('TreeAt_%d_g%03d' % (grng.randint(1, 4), ng), B(x, z, gy(x, z) - .05))
        e.rotation_euler = (0, 0, grng.uniform(0, 6.28)); e.scale = (sc, sc, sc * grng.uniform(.92, 1.1))
        treespots.append((x, z)); OCC.append((x, z, .9)); ng += 1; n -= 1; lead = False
# the valley's own woods: the slopes round the lake were bare snow. Stands of pine clumped by a slow noise (so there are glades
# between them), thicker up the walls and along the rim, thinning toward the shore; never in the lookout's line of sight to the lake,
# on the road, the creek or the village's paths
vrng = random.Random(37)
def stand(x, z): return math.sin(x * .06 + 2.1) * math.sin(z * .055 - .7) + .6 * math.sin(x * .13 + z * .09 + 1.3) + .35 * math.sin(z * .21 - x * .05)
for _ in range(9000):
    if ng >= 340: break
    a = vrng.uniform(0, 360); r = vrng.uniform(28, 118); x, z = polar(a, r)
    if not (XOLD + 4 < x < xs1 - 4 and zs0 + 4 < z < zs1 - 4): continue
    if in_cliff(x, z) or (205 < a < 300 and r < 80) or (36 < a < 132 and r < 51) or lake_d(x, z) < 4.5: continue   # the lookout looks down over this
    h, lat_, j = height_at(x, z)
    if math.hypot(x - C[j, 0], z - C[j, 1]) < 11 or abs(z - creek_z(x)) < 6 or z < SEAM + 10 or town_dist(x, z) < 10: continue
    dens = float(sm(-.35, .7, stand(x, z))) * (.35 + .65 * float(sm(30, 55, r)))
    if vrng.random() > dens: continue
    if any(math.hypot(x - ox, z - oz) < orr + 1.6 for ox, oz, orr in OCC) or path_d(x, z) < 1.8: continue
    if any(math.hypot(x - tx, z - tz) < 2.9 for tx, tz in treespots): continue
    sc = vrng.uniform(.45, .7) if vrng.random() < .25 else vrng.uniform(.8, 1.5)
    if lane_near(x, z)[0] < 7.5: continue   # off the village lane
    e = empty('TreeAt_%d_g%03d' % (vrng.randint(1, 4), ng), B(x, z, (gy(x, z) if r < 62 else h) - .05))
    e.rotation_euler = (0, 0, vrng.uniform(0, 6.28)); e.scale = (sc, sc, sc * vrng.uniform(.92, 1.1))
    treespots.append((x, z)); ng += 1
print('village groves', ng)
# the high pass's mountain: woods on its lower flank that thin out with height, stunted krummholz pines near the treeline (about
# 30-44 m up), then bare snow to the saddle and the peaks. Groves by the same slow noise; never on the pass road, its pull-outs and
# turnaround, nor in the view from them (VIEWS: a 40 degree cone 60 m out). TreeAt_<kind>_g<n>, so road_scatter.gd keeps them all.
prng_ = random.Random(41); npass = 0
VIEWS = [(c, into) for c, _h, into in SPURS['pass']['xpads']] + [(SPURS['pass']['C'][-1, :2], -SPURS['pass']['T'][-1])]
def in_view(x, z):
    for c, d in VIEWS:
        v = np.array((x - c[0], z - c[1])); n = float(np.linalg.norm(v))
        if 4 < n < 60 and float(v @ d) / n > math.cos(math.radians(40)): return True
    return False
TREELINE = (30.0, 44.0)
for _ in range(30000):
    if npass >= 520: break
    x, z = prng_.uniform(-330, -52), prng_.uniform(110, 540)
    if west_fade(x, z) > .3 or mount(x, z) < 1.0 or in_peaks(x, z, 6): continue
    h, lat_, j = height_at(x, z)
    up = h - 8.0   # height over the main road's level here
    if up > TREELINE[1] + prng_.uniform(-3, 2): continue
    dens = (.25 + .75 * float(sm(-.5, .5, grove(x, z)))) * (1 - .85 * float(sm(TREELINE[0] - 8, TREELINE[1], up)))
    if prng_.random() > dens: continue
    if lane_near(x, z)[0] < 7.5 or in_view(x, z) or math.hypot(x - C[j, 0], z - C[j, 1]) < 12: continue
    if any(math.hypot(x - cx, z - cz) < cr for cx, cz, cr in CAB) or any(math.hypot(x - tx, z - tz) < 3.6 for tx, tz in treespots): continue
    kh = float(sm(TREELINE[0] - 4, TREELINE[1], up))   # krummholz: short, squat and wind-bent up high
    sc = prng_.uniform(.8, 1.4) * (1 - .55 * kh) if prng_.random() > .2 else prng_.uniform(.4, .65) * (1 - .3 * kh)
    e = empty('TreeAt_%d_g%03d' % (prng_.randint(1, 4), ng), B(x, z, h - .05))
    e.rotation_euler = (prng_.uniform(-.06, .06) * kh, prng_.uniform(-.06, .06) * kh, prng_.uniform(0, 6.28)); e.scale = (sc * (1 + .25 * kh), sc * (1 + .25 * kh), sc * (1 - .2 * kh))
    treespots.append((x, z)); ng += 1; npass += 1
print('pass woods', npass)
# pines in clumps along the wild rivers, off the water (the upland was bare snow)
_wr, nwild = random.Random(31), 0
for _ in range(4000):
    if nwild >= 110: break
    if _ % 9 == 0: _c = (_wr.uniform(150, 430), _wr.uniform(480, 720))
    x, z = _c[0] + _wr.gauss(0, 9), _c[1] + _wr.gauss(0, 9); lx, lz = town_local(x, z)
    if not (9 < run_d(x, z) < 70) or math.hypot((x - 373) / 21, (z - 643) / 23) < 1.35 or (TOWN_X[0] - 6 < lx < TOWN_X[1] + 6 and TOWN_Z[0] - 6 < lz < TOWN_Z[1] + 6) or any(math.hypot(x - tx, z - tz) < 3.6 for tx, tz in treespots): continue
    h = upland(x, z) if x > _ux0 else height_at(x, z)[0]
    e = empty('TreeAt_%d_g%03d' % (_wr.randint(1, 4), ng), B(x, z, h - .25)); e.rotation_euler = (0, 0, _wr.uniform(0, 6.28)); e.scale = (_wr.uniform(.8, 1.4),) * 3; treespots.append((x, z)); ng += 1; nwild += 1
print('wild pines', nwild)
# crags on the mountain: granite outcrops (roadside.glb) on its steeper ground above the woods and along the peaks' shoulders,
# big ones far off, so the snowy domes read as rock and snow, not as smooth hills. Looks only past 14 m from any road.
ncrag = 0
for _ in range(6000):
    if ncrag >= 70: break
    x, z = prng_.uniform(-330, -70), prng_.uniform(110, 540)
    if west_fade(x, z) > .2 or in_peaks(x, z, 4): continue
    h = height_at(x, z)[0]; up = h - 8.0
    gx = (mount(x + 2, z) - mount(x - 2, z)) / 4; gz = (mount(x, z + 2) - mount(x, z - 2)) / 4; slope = math.hypot(gx, gz)
    if up < 16 or slope < .13 + prng_.uniform(-.03, .03): continue
    if lane_near(x, z)[0] < 12 or in_view(x, z) or any(math.hypot(x - tx, z - tz) < 5 for tx, tz in treespots): continue
    face = (gx / max(slope, 1e-6), gz / max(slope, 1e-6))   # the slab's face looks downhill
    sc_ = prng_.uniform(1.4, 3.2) * (1 + .4 * float(sm(30, 70, up)))
    lo = min(height_at(x + dx * sc_, z + dz * sc_)[0] for dx, dz in ((0, 0), (-1.2, 0), (1.2, 0), (0, -1.2), (0, 1.2)))   # its downhill edge
    if prop_at(prng_.choice(('outcropA', 'outcropB', 'outcropB', 'outcropC')), x, z, face, lo - .25 * sc_, sc_) is not None:   # rising out of the slope, never over it
        treespots.append((x, z)); ncrag += 1
print('pass crags', ncrag)
# the village bowl's rock (build_village_bowl.py, which reads this ground): its pines stand on the ledges, none out of a face, and no old crags in it
import json as _json
_bp = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bowl_rock.json'); _br = _json.load(open(_bp)) if os.path.exists(_bp) else []; _up_, _off = 0, 0
for e in [o for o in bpy.data.objects if _br and (o.name.startswith('TreeAt_') or 'outcrop' in o.name)]:
    i, j = round((e.location.x - BASIN[0]) / 2) + 50, round((e.location.y + BASIN[1]) / 2) + 50
    if not (1 <= i < 100 and 1 <= j < 100) or _br[i][j] is None: continue
    q = [_br[a][b] for a in (i - 1, i, i + 1) for b in (j - 1, j, j + 1) if _br[a][b] is not None]
    if 'outcrop' in e.name or max(q) - min(q) > 2.6: bpy.data.objects.remove(e); _off += 1
    else: e.location.z = max(e.location.z, _br[i][j] - .25); _up_ += 1
print('bowl pines', _up_, 'on ledges,', _off, 'taken off the rock')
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
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_vista.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                          export_vertex_color='ACTIVE')   # the ranges' concavity and height (massif)
print('ROAD_OK')
