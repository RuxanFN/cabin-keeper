# Maplewood Falls, the whole town (Christian approved the map, 2026-12-06): run by build_town.py after the street, the
# shops and the inn, with its helpers in scope. A waterfall drops off a rocky ridge in the north into a river that winds
# south through town into a frozen lake with docks. The street the road comes in on carries on east as Main Street over
# a stone bridge to the market square (flagstones, gazebo, cocoa stalls, the big pine), with the town hall on its north
# side. Lanes curve off it: Maple Lane loops west through the houses and over a covered bridge, Falls Lane climbs to the
# overlook by the falls and the mill, Church Lane runs east to the chapel, Lake Lane south to the docks and boathouse.
# Every building has an outside only (no rooms): houses, the cafe, bakery, post office, diner, library, town hall,
# chapel, mill and boathouse. The grocery, hardware store, record shop and the inn for sale keep their own models and
# scenes; this places them.
#
# Coordinates: Godot street-local (x east along the street, z south; the street's centre is the origin), converted to
# Blender with BL(). Writes the items Town_ground (ground, streets, water, bridges, square, park furniture) and
# Town_buildings (one joined mesh per building, with SignText_<key> empties), and godot/data/town_layout.json
# (placements, box colliders, lamps, trees, the town's walls) for town.gd.
import json
x = 0
TB = (-20.0, 110.0, -96.0, 42.0)   # the town's ground: x0, x1, z0, z1 (build_road.py TOWN_X / TOWN_Z clears the terrain)
def BL(gx, gz, h=0.0): return (float(gx), float(-gz), float(h))
def ssf(a, b, t):
    t = np.clip((np.asarray(t, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
rt = _r.Random(77)

# ---------------------------------------------------------------- the plan
def catmull(pts, step=1.0):
    P = np.array(pts, float); P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        n = max(2, int(math.ceil(np.linalg.norm(p2 - p1) / (step * .25))))
        for k in range(n):
            t = k / n
            out.append(.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-2]); out = np.array(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    ss_ = np.arange(0, s[-1] + 1e-6, step)
    if s[-1] - ss_[-1] > .2: ss_ = np.append(ss_, s[-1])
    return np.stack([np.interp(ss_, s, out[:, 0]), np.interp(ss_, s, out[:, 1])], 1), ss_
def resample_loop(pts, step=1.0):
    """A closed polyline (dense points, not repeated at the end) resampled every `step` metres; the last point repeats
    the first, so strips built along it close."""
    P = np.vstack([np.array(pts, float), pts[:1]]); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    n = max(8, int(round(s[-1] / step))); ss_ = np.linspace(0, s[-1], n + 1)
    return np.stack([np.interp(ss_, s, P[:, 0]), np.interp(ss_, s, P[:, 1])], 1), ss_
class Road:
    def __init__(self, name, half, pts, draw=True, closed=False):
        self.name, self.half, self.draw, self.closed = name, half, draw, closed
        self.P, self.S = resample_loop(pts) if closed else catmull(pts, 1.0)
        if closed:   # tangents wrap round the seam
            Q = self.P[:-1]; T = np.roll(Q, -1, 0) - np.roll(Q, 1, 0); T = np.vstack([T, T[:1]])
        else: T = np.gradient(self.P, axis=0)
        self.T = T / np.linalg.norm(T, axis=1)[:, None]
        self.N = np.stack([-self.T[:, 1], self.T[:, 0]], 1)
        self.clip = {}      # s ranges where kerbs and sidewalks stop (bridges)
        self.hump = None    # (s centre, half length, height): the stone bridge's rise
        self.inner = 0      # a loop's inside (-1 or 1 along N): no sidewalk there
        if closed:
            c = self.P[:-1].mean(0); self.inner = 1 if ((c - self.P[0]) @ self.N[0]) > 0 else -1
        self.joins = {}     # 'start'/'end' -> the road this one runs into: its crown sinks under that road's asphalt
    def height(self, i, lat):
        h = self.half; a = abs(lat)
        z = .05 * max(0.0, 1 - (a / (h - .3)) ** 2) if a <= h - .3 else -.035 * min(1.0, (a - (h - .3)) / .15)
        if self.name == 'Maple':   # it leaves the street's gutter: blend in over the first 80 cm
            e = float(ssf(0, .8, self.S[i])); z = z * e - .035 * (1 - e)
        if self.hump:
            sc, hl, hh = self.hump; d = abs(self.S[i] - sc)
            if d < hl: z += hh * math.cos(math.pi * d / (2 * hl)) ** 2
        for end, J in self.joins.items():   # a junction: flat under the other road, which is drawn on top
            e = self.S[i] if end == 'start' else self.S[-1] - self.S[i]
            k = float(ssf(J.half + 2.0, J.half, e)); z = z * (1 - k) - .02 * k
        return z + ROADS.index(self) * .002
def pdist(Q, P):
    """Distance from each point of Q (M,2) to the polyline P (N,2), and the parameter index of the nearest segment."""
    Q = np.atleast_2d(np.asarray(Q, float)); best = np.full(len(Q), 1e9); bi = np.zeros(len(Q), int)
    for i in range(len(P) - 1):
        a, b = P[i], P[i + 1]; ab = b - a; L2 = max(ab @ ab, 1e-9)
        t = np.clip(((Q - a) @ ab) / L2, 0, 1); d = np.linalg.norm(Q - (a + t[:, None] * ab), axis=1)
        m = d < best; best[m] = d[m]; bi[m] = i
    return best, bi

STREET = Road('Street', 3.2, [(-20, 0), (-10, 0), (10, 0), (20, 0)], draw=False)   # build_town.py's Town_street
def rrect(x0, x1, z0, z1, r, n=6):
    pts = []
    for cx, cz, a0 in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n); pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts
def circle(cx, cz, r, n=28): return [(cx + r * math.cos(k * math.tau / n), cz + r * math.sin(k * math.tau / n)) for k in range(n)]
# The market square is a block of its own: a loop road runs round it (Square Street) with the sidewalk on the shops' side,
# and the square's flagstones start at its inner kerb. Main Street and Maple Lane meet its two west corners, Church Lane
# leaves the middle of its east side and Lake Lane the middle of its south side, as T junctions with kerbs round them.
PLAZA = (54.0, 74.0, -24.5, -10.5, 3.6)    # the square's flagstones: x0, x1, z0, z1, corner radius
RING_OFF = 3.2                             # the loop road's centreline, out from the flagstones (its half width + the kerb)
RING_B = (PLAZA[0] - RING_OFF, PLAZA[1] + RING_OFF, PLAZA[2] - RING_OFF, PLAZA[3] + RING_OFF, PLAZA[4] + RING_OFF)
def ring_corner(sx, sz):   # the loop's centreline at the 45 degree point of a corner (sx, sz: -1 west / north)
    x0, x1, z0, z1, r = RING_B; cx = (x0 + r) if sx < 0 else (x1 - r); cz = (z0 + r) if sz < 0 else (z1 - r)
    return (cx + sx * r * math.sqrt(.5), cz + sz * r * math.sqrt(.5))
SW_, NW_ = ring_corner(-1, 1), ring_corner(-1, -1)
LOOP_C, LOOP_R = (62.0, 13.0), 4.5        # Lake Lane's cul-de-sac by the docks: a loop round a little island
MAIN = Road('Main', 3.2, [(20, 0), (26, 0), (32, -.6), (39, -2.6), (46.5, -4.2), SW_])
MAPLE = Road('Maple', 3.0, [(4.1, -3.2), (4.1, -9), (3.4, -17), (5, -26), (11, -33), (20, -38), (30, -40.5), (40, -41), (46.5, -38.7), (48.6, -31), NW_])
FALLS = Road('Falls', 3.0, [(48.5, -39.8), (51, -47), (54, -55), (56.5, -63), (58, -69)])
CHURCH = Road('Church', 3.0, [(RING_B[1], -17.5), (83, -18.5), (90, -21.5), (96, -27), (100, -33), (101, -37)])
LAKE = Road('Lake', 3.0, [(64, RING_B[3]), (65, -1), (64.5, 4), (LOOP_C[0], LOOP_C[1] - LOOP_R)])
RING = Road('Square', 3.0, rrect(*RING_B, n=12), closed=True)
LOOP = Road('LakeLoop', 3.0, circle(*LOOP_C, LOOP_R, n=40), closed=True)
ROADS = [MAIN, MAPLE, FALLS, CHURCH, LAKE, RING, LOOP]   # later ones are drawn a hair higher: the loops lie on top at junctions
ALLR = ROADS + [STREET]
MAIN.joins = {'end': RING}; MAPLE.joins = {'end': RING}; CHURCH.joins = {'start': RING}; LAKE.joins = {'start': RING, 'end': LOOP}
DISCS = {'Overlook': (59.0, -72.0, 5.5), 'Chapel': (101.0, -40.5, 4.5)}   # flagstone rounds at .15
RIVER, _ = catmull([(50, -80.5), (49, -74), (46, -66), (42, -57), (38.5, -48), (36.5, -41), (35, -32), (33.5, -20), (32.8, -9), (33, 0),
                    (34.5, 8), (39, 15), (45, 20), (51, 24.5), (54, 27)], 1.0)
RW = 3.0                                   # the river's half width at the waterline
LAKE_C, LAKE_R = (55.0, 30.5), (12.0, 8.0)
POOL = (50.0, -78.0, 4.2)                  # the plunge pool under the falls
FALL_X, FALL_TOP, FALL_Z0, FALL_Z1 = 50.0, 4.75, -82.4, -79.3   # the falls: lip height, lip and foot (z)
WATER_Y, ICE_Y = -.55, -.22

def plaza_sd(px, pz):
    x0, x1, z0, z1, r = PLAZA; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    qx = np.abs(np.asarray(px) - cx) - ((x1 - x0) / 2 - r); qz = np.abs(np.asarray(pz) - cz) - ((z1 - z0) / 2 - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - r
def paved_sd(px, pz):   # signed distance to the square or a flagstone round (negative inside)
    d = plaza_sd(px, pz)
    for cx, cz, r in DISCS.values(): d = np.minimum(d, np.hypot(np.asarray(px) - cx, np.asarray(pz) - cz) - r)
    return d
def lake_q(px, pz): return np.hypot((np.asarray(px) - LAKE_C[0]) / LAKE_R[0], (np.asarray(pz) - LAKE_C[1]) / LAKE_R[1])
def ridge(px, pz):
    px, pz = np.asarray(px, float), np.asarray(pz, float)
    H = 6.6 + 1.2 * np.sin(px * .11) + .8 * np.sin(px * .27 + 1)
    zf = 2.2 * np.sin(px * .07) + 1.3 * np.sin(px * .19 + 2)   # the ridge's foot wanders
    zf = zf * (1 - ssf(12.0, 6.0, np.abs(px - FALL_X)))           # but not by the falls
    h = H * ssf(-79.5 + zf, -85.0 + zf, pz) * ssf(-96.0, -91.0, pz)
    steep = ssf(8.0, 4.0, np.abs(px - FALL_X)) * ssf(-79.5, -82.0, pz) * ssf(-96.0, -91.0, pz)   # a cliff behind the falls
    h = np.maximum(h, H * steep)
    notch = ssf(3.4, 2.0, np.abs(px - FALL_X)) * ssf(-81.2, -82.2, pz)   # the stream's channel over the lip
    return np.where(notch > 0, np.minimum(h, h * (1 - notch) + 4.35 * notch), h)
def base_h(px, pz): return .12 + ridge(px, pz) + .03 * np.sin(np.asarray(px) * .37) * np.sin(np.asarray(pz) * .29)
def ground_h(px, pz):
    px, pz = np.asarray(px, float), np.asarray(pz, float); Q = np.stack([px.ravel(), pz.ravel()], 1)
    b = base_h(px, pz).ravel(); y = b.copy()
    sd = net_sd(Q[:, 0], Q[:, 1]); y = np.minimum(y, -.08 + (b + .08) * ssf(NET_WALK - .3, NET_WALK + .6, sd))   # under the roads and walks
    y = np.minimum(y, -.1 + (b + .1) * ssf(.3, 1.8, paved_sd(Q[:, 0], Q[:, 1])))
    inst = (Q[:, 0] < 19.6) & (np.abs(Q[:, 1]) < 15.4) & ~((Q[:, 0] > -2.4) & (Q[:, 0] < 10.0) & (Q[:, 1] < -5.8))   # under the street's own ground boxes (build_town.py Town_street, GROUND_GAP)
    y = np.where(inst, np.minimum(y, -.06), y)
    d, _ = pdist(Q, RIVER); y = np.minimum(y, -1.1 + (b + 1.1) * ssf(RW - .3, RW + 2.6, d))
    d = np.hypot(Q[:, 0] - POOL[0], Q[:, 1] - POOL[1]); y = np.minimum(y, -1.2 + (b + 1.2) * ssf(POOL[2] - 1.0, POOL[2] + 1.6, d))
    q = lake_q(Q[:, 0], Q[:, 1]); y = np.minimum(y, -.9 + (b + .9) * ssf(.88, 1.3, q))
    return y.reshape(px.shape)
NET_K, NET_STEP, NET_WALK = 3.0, .4, 2.6   # junction corner radius, the network's grid, the sidewalk's width (see the streets)
def smin(a, b, k): h = np.clip(k - np.abs(a - b), 0, None) / k; return np.minimum(a, b) - h * h * k / 4
def net_sd(px, pz):
    """Signed distance to the road network (negative on the asphalt): every road's band, joined with rounded corners."""
    Q = np.stack([np.ravel(px), np.ravel(pz)], 1); d = None
    for r in ROADS:
        e = pdist(Q, r.P)[0] - r.half; d = e if d is None else smin(d, e, NET_K)
    return d.reshape(np.shape(px))
def river_d(px, pz): return pdist(np.stack([np.ravel(px), np.ravel(pz)], 1), RIVER)[0]

# where each road crosses the river: the stone bridge on Main Street, the covered bridge on Maple Lane
def crossing(r):
    d, _ = pdist(r.P, RIVER); i = int(np.argmin(d)); return i, r.P[i], r.T[i]
MAIN_X, MAPLE_X = crossing(MAIN), crossing(MAPLE)
SB_L, CB_L = 7.0, 6.5   # half lengths along the road
MAIN.clip['bridge'] = (MAIN.S[MAIN_X[0]] - SB_L, MAIN.S[MAIN_X[0]] + SB_L)
MAPLE.clip['bridge'] = (MAPLE.S[MAPLE_X[0]] - CB_L, MAPLE.S[MAPLE_X[0]] + CB_L)
MAIN.hump = (MAIN.S[MAIN_X[0]], SB_L, .55)

# ---------------------------------------------------------------- the ground
gr = item('Town_ground', 0)
GX = np.arange(TB[0], TB[1] + .01, 1.0); GZ = np.arange(TB[2], TB[3] + .01, 1.0)
MX, MZ = np.meshgrid(GX, GZ, indexing='ij'); HY = ground_h(MX, MZ)
nzg = len(GZ); gv = [BL(MX[i, j], MZ[i, j], HY[i, j]) for i in range(len(GX)) for j in range(nzg)]
ROCK, BED = mat('Rock', 0x7A7672, .95), mat('RiverBed', 0x4E4A44, .95)
gf, gm = [], []
for i in range(len(GX) - 1):
    for j in range(nzg - 1):
        a, b_, c, d_ = i * nzg + j, (i + 1) * nzg + j, (i + 1) * nzg + j + 1, i * nzg + j + 1
        gf.append((a, d_, c, b_))   # Blender y = -z: +j runs toward -y, so this winding faces up
        hs = (HY[i, j], HY[i + 1, j], HY[i, j + 1], HY[i + 1, j + 1])
        steep = max(hs) - min(hs) > .9
        gm.append(2 if steep else 1 if max(hs) < -.35 else 0)
o = poly('Ground', gv, gf, SNOW); o.data.materials.append(BED); o.data.materials.append(ROCK)
for p_, mi_ in zip(o.data.polygons, gm): p_.material_index = mi_
put(o, gr)

WALKS = WALK   # build_town.py's concrete slabs, wet in patches (sidewalk_mat)
import bmesh
# ---------------------------------------------------------------- the streets: one asphalt network, kerbs, sidewalks
# Christian: the roads read as separate pieces laid over each other, with gaps in the kerbs and sidewalks at every
# join. So the whole network is one shape: each road is a band round its centreline, and the bands are joined with a
# smooth minimum (net_sd), which rounds every junction's corners into a curve of about NET_K m. The asphalt is that
# shape filled in (marching squares on a NET_STEP grid), crowned by how far in from the edge it is, and textured in
# world space (build_town.py asphalt_tex), so nothing changes at a join. The kerb follows the shape's edge all the way
# round each block, corners included, and the sidewalk is the band from the kerb out to NET_WALK m beyond it.
def rect_sd(px, pz, x0, x1, z0, z1):   # signed distance to an axis box (negative inside)
    qx = np.maximum(x0 - px, px - x1); qz = np.maximum(z0 - pz, pz - z1)
    return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0)
def bridge_sd(px, pz, X, half_len, half_w):   # the box round a bridge (crossing() result), along its road
    _, P_, T_ = X; dx, dz = np.asarray(px) - P_[0], np.asarray(pz) - P_[1]
    u, w = dx * T_[0] + dz * T_[1], -dx * T_[1] + dz * T_[0]
    return rect_sd(u, w, -half_len, half_len, -half_w, half_w)
def no_kerb(px, pz):   # > 0 where a kerb may stand: not in the street (build_town.py has its own), on a bridge or a paved square
    return np.minimum.reduce([rect_sd(px, pz, -99, 20.2, -3.45, 3.45), bridge_sd(px, pz, MAIN_X, SB_L, 6.0),
                              bridge_sd(px, pz, MAPLE_X, CB_L, 6.0), paved_sd(px, pz) + .05])
def walk_ok(px, pz):   # > 0 where a sidewalk may run: also not round the street, on the square, the cul-de-sac's island or the lake shore
    return np.minimum.reduce([no_kerb(px, pz), rect_sd(px, pz, -99, 20.2, -5.9, 5.9), paved_sd(px, pz) - .25,
                              np.hypot(np.asarray(px) - LOOP_C[0], np.asarray(pz) - LOOP_C[1]) - LOOP_R, (lake_q(px, pz) - 1.32) * 10.0])
def net_z(px, pz, sd):
    """The asphalt's top: a 5 cm crown that levels off in the middle of junctions, a gutter channel along the kerb, and
    the stone bridge's hump on Main Street."""
    d = -np.asarray(sd); H = 3.0
    z = np.where(d >= .3, .05 * np.maximum(0, 1 - ((H - np.minimum(d, H)) / (H - .3)) ** 2), -.035 * np.clip((.3 - d) / .15, 0, 1))
    _, P_, T_ = MAIN_X; dx, dz = np.asarray(px) - P_[0], np.asarray(pz) - P_[1]
    u, w = dx * T_[0] + dz * T_[1], -dx * T_[1] + dz * T_[0]
    hump = MAIN.hump[2] * np.cos(np.pi * np.minimum(np.abs(u), SB_L) / (2 * SB_L)) ** 2 * (np.abs(u) < SB_L)
    return z + hump * ssf(5.5, 4.0, np.abs(w))
def marching(F, X0, Z0, step):
    """The cells' pieces of the region F < 0 (F on grid points (X0 + i step, Z0 + j step)): polygons as lists of vertex
    keys, a key -> (x, z) map (corners and edge crossings are shared, so the mesh has no cracks), and the boundary's
    segments as key pairs."""
    nx, nz = F.shape; pos = {}; polys = []; segs = []
    def corner(i, j):
        k = ('c', i, j); pos.setdefault(k, (X0 + i * step, Z0 + j * step)); return k
    def cross(i0, j0, i1, j1):
        k = ('e', i0, j0, i1, j1)
        if k not in pos:
            a, b = F[i0, j0], F[i1, j1]; t = a / (a - b)
            pos[k] = (X0 + (i0 + (i1 - i0) * t) * step, Z0 + (j0 + (j1 - j0) * t) * step)
        return k
    ins = F < 0
    for i in range(nx - 1):
        for j in range(nz - 1):
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; inn = [ins[q] for q in c]
            if not any(inn): continue
            poly_, xs = [], []
            for e in range(4):
                a, b = c[e], c[(e + 1) % 4]
                if inn[e]: poly_.append(corner(*a))
                if inn[e] != inn[(e + 1) % 4]:
                    k = cross(*(a + b) if a < b else (b + a)); poly_.append(k); xs.append((e, k))
            polys.append(poly_)
            if len(xs) == 2: segs.append((xs[0][1], xs[1][1]))
            elif len(xs) == 4:   # a saddle: pair the crossings round whichever corners the middle sides with
                mid = sum(F[q] for q in c) / 4 < 0
                pair = ((0, 1), (2, 3)) if mid != inn[1] else ((0, 3), (1, 2))
                for a_, b_ in pair: segs.append((xs[a_][1], xs[b_][1]))
    return polys, pos, segs
def chains(segs):
    """Boundary segments (key pairs) joined into runs: lists of keys, closed ones end on their first key."""
    adj = {}
    for a, b in segs: adj.setdefault(a, []).append(b); adj.setdefault(b, []).append(a)
    seen, out = set(), []
    for start in [k for k, v in adj.items() if len(v) == 1] + list(adj):
        if start in seen: continue
        run = [start]; seen.add(start); prev = None; cur = start
        while True:
            nxt = [n for n in adj[cur] if n != prev and (n not in seen or (n == start and len(run) > 2))]
            if not nxt: break
            n = nxt[0]
            if n == start: run.append(n); break
            run.append(n); seen.add(n); prev, cur = cur, n
        if len(run) > 2: out.append(run)
    return out
XG = np.arange(TB[0], TB[1] + NET_STEP, NET_STEP); ZG = np.arange(TB[2], TB[3] + NET_STEP, NET_STEP)
NX_, NZ_ = np.meshgrid(XG, ZG, indexing='ij'); SD = net_sd(NX_, NZ_)
# the asphalt: the shape, less the street's own asphalt (build_town.py Town_street)
FA = np.maximum(SD, -rect_sd(NX_, NZ_, -99, 20.0, -3.25, 3.25))
polys, pos, _ = marching(FA, XG[0], ZG[0], NET_STEP)
keys = list(pos); idx = {k: n for n, k in enumerate(keys)}
P2 = np.array([pos[k] for k in keys]); PZ = net_z(P2[:, 0], P2[:, 1], net_sd(P2[:, 0], P2[:, 1]))
o = poly('RoadNetwork', [BL(px, pz, h) for (px, pz), h in zip(P2, PZ)], [tuple(idx[k] for k in p_) for p_ in polys], ASPH)
me_ = o.data; uvl = me_.uv_layers.new(name='UVMap')
for li, lp in enumerate(me_.loops): co = me_.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / ASPH_TILE, co.y / ASPH_TILE)
if me_.polygons[0].normal.z < 0:
    for p_ in me_.polygons: p_.flip()
for p_ in me_.polygons: p_.use_smooth = False
put(o, gr)
# the kerb: the shape's edge, wherever a kerb may stand, smoothed a little, with a bevelled granite profile
_, kpos, ksegs = marching(SD, XG[0], ZG[0], NET_STEP)
KP = [(0, -.04), (0, .135), (.035, .17), (.2, .17), (.2, -.04)]   # (out from the asphalt's edge, height)
def mid_ok(a, b): m = (np.array(kpos[a]) + np.array(kpos[b])) / 2; return no_kerb(m[0], m[1]) > 0
KRUNS = []   # (points, outward normals, arc lengths) per run: the sidewalk's UVs follow them too
kv, kf = [], []
for run in chains([s_ for s_ in ksegs if mid_ok(*s_)]):
    closed = run[0] == run[-1]; Q = np.array([kpos[k] for k in (run[:-1] if closed else run)], float)
    for _ in range(3):   # a light smoothing pass (the ends stay put)
        R_ = (np.roll(Q, 1, 0) + np.roll(Q, -1, 0)) / 2
        if not closed: R_[0], R_[-1] = Q[0], Q[-1]
        Q = Q * .5 + R_ * .5
    T = (np.roll(Q, -1, 0) - np.roll(Q, 1, 0))
    if not closed: T[0], T[-1] = Q[1] - Q[0], Q[-1] - Q[-2]
    T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; Nn = np.stack([-T[:, 1], T[:, 0]], 1)
    flip = net_sd(Q[:, 0] + Nn[:, 0] * .3, Q[:, 1] + Nn[:, 1] * .3) < net_sd(Q[:, 0] - Nn[:, 0] * .3, Q[:, 1] - Nn[:, 1] * .3)
    Nn[flip] *= -1   # out of the road
    L_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]); KRUNS.append((Q, Nn, L_))
    b0, npf, nq = len(kv), len(KP), len(Q)
    for q, nn in zip(Q, Nn):
        for dl, dz in KP: kv.append(BL(q[0] + nn[0] * dl, q[1] + nn[1] * dl, dz))
    for i in range(nq if closed else nq - 1):
        i2 = (i + 1) % nq
        for c in range(npf - 1): kf.append((b0 + i * npf + c, b0 + i * npf + c + 1, b0 + i2 * npf + c + 1, b0 + i2 * npf + c))
    if not closed:
        kf.append(tuple(b0 + c for c in range(npf))); kf.append(tuple(b0 + (nq - 1) * npf + c for c in range(npf))[::-1])
o = poly('CurbNetwork', kv, kf, CURB)
bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
put(o, gr)
# the sidewalk: from under the kerb's back out to NET_WALK past it, flat at .15, its outer edge dropping to the snow
FW = np.maximum.reduce([SD - (NET_WALK + .2), .1 - SD, -walk_ok(NX_, NZ_)])
# where walks from opposite kerbs would meet (a small block between roads, the inside of a tight corner), they stop
# short and snow lies between: a grid point is there when kerb lies about as close in a direction well apart from the
# nearest kerb's (the two walks' slab patterns would clash in a jagged seam)
from mathutils.kdtree import KDTree
kpts = np.array([q for (Q, Nn, L_) in KRUNS for q in Q]); kd0 = KDTree(len(kpts))
for n_, q in enumerate(kpts): kd0.insert((q[0], q[1], 0.0), n_)
kd0.balance()
MED = np.zeros(SD.shape)
for i, j in zip(*np.nonzero((SD > .1) & (SD < NET_WALK + .4))):
    px, pz = NX_[i, j], NZ_[i, j]; co, _, d1 = kd0.find((px, pz, 0.0))
    u1 = np.array([co.x - px, co.y - pz]) / max(d1, 1e-6)
    for co2, _, d2 in kd0.find_range((px, pz, 0.0), d1 + .6):
        if (co2.x - px) * u1[0] + (co2.y - pz) * u1[1] < -.17 * max(d2, 1e-6): MED[i, j] = 1.0; break
MED = np.maximum.reduce([np.roll(np.roll(MED, a_, 0), b_, 1) for a_ in (-1, 0, 1) for b_ in (-1, 0, 1)])   # a little wider
for _ in range(3):   # then softened, so the snow's edge curves instead of stepping round the grid
    MED = sum(np.roll(np.roll(MED, a_, 0), b_, 1) for a_ in (-1, 0, 1) for b_ in (-1, 0, 1)) / 9.0
FW = np.maximum(FW, (MED - .4) * 3.0)
polys, pos, _ = marching(FW, XG[0], ZG[0], NET_STEP)
keys = list(pos); idx = {k: n for n, k in enumerate(keys)}
o = poly('SidewalkNetwork', [BL(*pos[k], .15) for k in keys], [tuple(idx[k] for k in p_) for p_ in polys], WALKS)
bm = bmesh.new(); bm.from_mesh(o.data)
for f_ in bm.faces:
    if f_.normal.z < 0: f_.normal_flip()
edge = [e for e in bm.edges if e.is_boundary]
ext = bmesh.ops.extrude_edge_only(bm, edges=edge)
for v_ in ext['geom']:
    if isinstance(v_, bmesh.types.BMVert): v_.co.z = -.06
bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
# UVs from the nearest kerb point, per corner of each face: u along the kerb, v out from it, so the slabs' joints run
# square to the kerb and fan round the corners. A face whose corners find different kerbs (where two walks meet) takes
# one kerb point for all its corners, and a closed kerb's start and end are joined up.
from mathutils.kdtree import KDTree
pts = [(ri, q, n_, l_, np.array([n_[1], -n_[0]])) for ri, (Q, Nn, L_) in enumerate(KRUNS) for q, n_, l_ in zip(Q, Nn, L_)]
rlen = [L_[-1] + np.linalg.norm(Q[0] - Q[-1]) for (Q, Nn, L_) in KRUNS]
kd = KDTree(len(pts))
for n_, p_ in enumerate(pts): kd.insert((p_[1][0], p_[1][1], 0.0), n_)
kd.balance()
me_ = o.data; uvl = me_.uv_layers.new(name='UVMap')
def kerb_uv(ni, x_, z_):
    ri, q, nn, l0, tt = pts[ni]; dx, dz = x_ - q[0], z_ - q[1]
    return ri, (l0 + dx * tt[0] + dz * tt[1]) / 2.4, (dx * nn[0] + dz * nn[1] - .2) / 2.4
vuv = [kerb_uv(kd.find((v_.co.x, -v_.co.y, 0.0))[1], v_.co.x, -v_.co.y) for v_ in me_.vertices]
for f_ in me_.polygons:
    vs = [me_.loops[li].vertex_index for li in f_.loop_indices]; rs = {vuv[k][0] for k in vs}
    if len(rs) > 1:   # one kerb point for the whole face
        c = f_.center; ni = kd.find((c.x, -c.y, 0.0))[1]; uv_ = [kerb_uv(ni, me_.vertices[k].co.x, -me_.vertices[k].co.y)[1:] for k in vs]
    else:
        uv_ = [vuv[k][1:] for k in vs]; L2 = rlen[rs.pop()] / 2.4; us = [u for u, _ in uv_]
        if max(us) - min(us) > L2 / 2: uv_ = [(u + L2 if u < L2 / 2 else u, v) for u, v in uv_]   # across a closed kerb's seam
    for li, k, (u, v) in zip(f_.loop_indices, vs, uv_): uvl.data[li].uv = (u, v + (me_.vertices[k].co.z < 0) * .02)
put(o, gr)
# Main Street's faded centre dashes
pv, pf = [], []
for k in np.arange(3.0, MAIN.S[-1] - 4, 2.9):
    if MAIN.clip['bridge'][0] - 1 < k < MAIN.clip['bridge'][1] + 1: continue
    i0 = int(k);
    for t0 in np.arange(0, 1.4, .35):
        if rt.random() < .2: continue
        i = min(len(MAIN.P) - 2, i0 + int(t0)); fr = t0 - int(t0)
        p0 = MAIN.P[i] + (MAIN.P[i + 1] - MAIN.P[i]) * fr; p1 = p0 + MAIN.T[i] * .3; nn = MAIN.N[i] * .055
        h = MAIN.height(i, 0) + .004; n = len(pv)
        pv += [BL(*(p0 - nn), h), BL(*(p1 - nn), h), BL(*(p1 + nn), h), BL(*(p0 + nn), h)]; pf.append((n, n + 3, n + 2, n + 1))
put(poly('DashMain', pv, pf, DASH), gr)

# ---------------------------------------------------------------- the square and the flagstone rounds
def flag_tex(n=1024, seed=5):
    """Flagstones for 4 m: rows of rectangular stones, staggered, with dark mortar, a little frost."""
    rng = np.random.default_rng(seed); alb = np.zeros((n, n)); px = n / 4.0
    y = 0.0
    while y < 4.0 - .05:
        h = min(rng.uniform(.35, .6), 4.0 - y); x0 = rng.uniform(0, .5); xx = -x0
        while xx < 4.0:
            w = rng.uniform(.4, .9); c = rng.uniform(.55, .72)
            a, b = int(max(0, xx) * px), int(min(4.0, xx + w) * px); r0, r1 = int(y * px), int((y + h) * px)
            alb[r0:r1, a:b] = c; xx += w
            if xx < 4.0: alb[r0:r1, max(0, int(xx * px) - 2):int(xx * px) + 2] = .3
        alb[max(0, int((y + h) * px) - 2):int((y + h) * px) + 2, :] = .3
        y += h
    fy = np.fft.fftfreq(n)[:, None] * n; fx = np.fft.fftfreq(n)[None, :] * n; k = np.sqrt(fx * fx + fy * fy)
    def fnoise(sc):
        f = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-(k / sc) ** 2)).real; return f / (np.abs(f).max() + 1e-9)
    alb = alb * (1 + fnoise(300) * .08) + np.clip(fnoise(6) - .2, 0, 1) * .25   # grain, and frost drifted in patches
    im = bpy.data.images.new('FlagstoneAlbedo', n, n, alpha=False); px_ = np.ones((n, n, 4), np.float32)
    px_[..., :3] = np.clip(alb, 0, 1)[..., None] * np.array([1.0, .98, .95]); im.pixels.foreach_set(px_.ravel()); im.update()
    im.file_format = 'WEBP'; im.pack()
    m = bpy.data.materials.new('Flagstone'); m.use_nodes = True; nt = m.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED'); ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = im
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color']); bsdf.inputs['Roughness'].default_value = .85
    return m
FLAG = flag_tex()
def slab(name, outline, top, m, uv=4.0, edge=True):
    """A paved slab from a convex outline (Godot x, z points, in order): a top face fanned from the middle and a skirt
    down to -.12, with an edging of kerb stones round it."""
    c = np.mean(outline, 0); n = len(outline)
    v = [BL(c[0], c[1], top)] + [BL(p[0], p[1], top) for p in outline] + [BL(p[0], p[1], -.12) for p in outline]
    f = []
    for k in range(n):
        a, b_ = 1 + k, 1 + (k + 1) % n; f.append((0, a, b_)); f.append((a, a + n, b_ + n, b_))
    o = poly(name, v, f, m); me_ = o.data
    if me_.polygons[0].normal.z < 0:
        for p_ in me_.polygons: p_.flip()
    uvl = me_.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me_.loops): co = me_.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / uv, co.y / uv)
    put(o, gr)
    if not edge: return   # the square: Square Street's kerb is its edge
    M = Mesher()   # edging stones on the rim, a little proud
    for k in range(n):
        p, q = np.array(outline[k]), np.array(outline[(k + 1) % n]); L_ = np.linalg.norm(q - p)
        if L_ < .05: continue
        m_ = (p + q) / 2; ang = math.atan2(-(q - p)[1], (q - p)[0])
        M.box(BL(m_[0], m_[1], top + .005), (L_ + .02, .22, .05), rot=(0, 0, ang))
    M.out(name + 'Edge', CURB, gr)
slab('Square', rrect(*PLAZA, n=12), .15, FLAG, edge=False)
for k, (cx, cz, r) in DISCS.items(): slab('Round' + k, circle(cx, cz, r), .15, FLAG)
# the cul-de-sac's island: a snowy mound inside its kerb (the young pine on it is in the layout's trees)
put(cone('LoopIsland', LOOP_R - 3.15, LOOP_R - 3.6, .2, BL(*LOOP_C, .1), SNOW, verts=24), gr)

# ---------------------------------------------------------------- water: the river, the falls, the pool, the lake
WATER = mat('Water', 0x2E4A5A, .08); FALLW = mat('FallsWater', 0xDDEBF2, .2); ICE = mat('Ice', 0xCFE3EE, .25)
LAKEICE = mat('LakeIce', 0xB9D3E2, .18)
def strip(name, P, w0, w1, y, m, v0=0.0, jag=0.0, seed=0):
    """A flat strip along polyline P from lateral w0 to w1 (left of travel), UV u across and v along (metres / 6)."""
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; N = np.stack([-T[:, 1], T[:, 0]], 1)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); r_ = _r.Random(seed)
    v, f, uv = [], [], []
    for i in range(len(P)):
        j0 = w0 + (jag * (r_.random() - .5) if jag and w0 * w1 > 0 and abs(w0) < abs(w1) else 0)
        j1 = w1 + (jag * (r_.random() - .5) if jag and w0 * w1 > 0 and abs(w1) < abs(w0) else 0)
        for w in (j0, j1): p = P[i] + N[i] * w; v.append(BL(p[0], p[1], y))
    for i in range(len(P) - 1):
        a = i * 2; f.append((a, a + 2, a + 3, a + 1))
    o = poly(name, v, f, m); me_ = o.data
    if me_.polygons[0].normal.z < 0:
        for p_ in me_.polygons: p_.flip()
    uvl = me_.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me_.loops): k = lp.vertex_index; uvl.data[li].uv = (k % 2, v0 + s[k // 2] / 6.0)
    return put(o, gr)
strip('NoColRiverWater', RIVER, -(RW + 1.4), RW + 1.4, WATER_Y, WATER)
for sd in (-1, 1): strip('RiverIce', RIVER[:-3], sd * (RW + 1.0), sd * (RW - 1.1), WATER_Y + .03, ICE, jag=.9, seed=3 + sd)
# above the lip: the stream in its channel, from the rocks at the back of the ridge to the edge
UP = np.stack([np.full(20, FALL_X), np.linspace(-90.5, FALL_Z0, 20)], 1)
strip('NoColStreamWater', UP, -1.8, 1.8, FALL_TOP, WATER)
pv = [BL(POOL[0] + (POOL[2] + 1.2) * math.cos(k * TAU_ / 24), POOL[1] + (POOL[2] + 1.2) * math.sin(k * TAU_ / 24), WATER_Y) for k in range(24)]
put(poly('NoColPoolWater', [BL(POOL[0], POOL[1], WATER_Y)] + pv, [(0, 1 + (k + 1) % 24, 1 + k) for k in range(24)], WATER), gr)
# the falls: a curtain off the lip that bends out as it drops, UV v down the fall (town.gd scrolls it)
fv, ff = [], []; NC, NR = 12, 20
for rr_ in range(NR + 1):
    t = rr_ / NR
    for c in range(NC + 1):
        u = c / NC; xx = FALL_X - 2.2 + 4.4 * u
        zz = FALL_Z0 + 1.6 * math.sqrt(t) + 1.5 * t + .12 * math.sin(u * 9 + t * 4) - .25 * math.sin(math.pi * u)
        fv.append(BL(xx, zz, FALL_TOP + .02 - (FALL_TOP - WATER_Y + .05) * t))
for rr_ in range(NR):
    for c in range(NC):
        a = rr_ * (NC + 1) + c; ff.append((a, a + 1, a + NC + 2, a + NC + 1))
o = poly('NoColFalls', fv, ff, FALLW); me_ = o.data; uvl = me_.uv_layers.new(name='UVMap')
for li, lp in enumerate(me_.loops): k = lp.vertex_index; uvl.data[li].uv = ((k % (NC + 1)) / NC, (k // (NC + 1)) / NR * 2.0)
for p_ in me_.polygons:
    if p_.normal.y > 0: p_.flip()   # faces the town (Blender -Y)
put(o, gr)
put(blob('NoColFoam', [{'co': BL(FALL_X + a, FALL_Z1 + b, WATER_Y + .05), 'r': r, 'size': (1.6, 1.0, .35)} for a, b, r in
                       ((-1.4, .2, .45), (0, .5, .55), (1.4, .1, .45), (-.6, 1.3, .35), (.8, 1.4, .35))], FALLW, res=.08, ratio=.5), gr)
# frozen falls at the edges of the curtain: icicle columns down the cliff
IC = []
def icicle(v, f, x_, y_, z_, r, h):
    n = len(v); v += [(x_ - r, y_ - r, z_), (x_ + r, y_ - r, z_), (x_ + r, y_ + r, z_), (x_ - r, y_ + r, z_), (x_, y_, z_ - h)]
    f += [(n, n + 1, n + 4), (n + 1, n + 2, n + 4), (n + 2, n + 3, n + 4), (n + 3, n, n + 4), (n + 3, n + 2, n + 1, n)]
iv, if_ = [], []
for k in range(22):
    sx = rt.choice((-1, 1)); xx = FALL_X + sx * rt.uniform(2.3, 3.6); hh = rt.uniform(1.2, 4.2)
    icicle(iv, if_, xx, -(FALL_Z0 + .35 + rt.uniform(-.1, .2)), FALL_TOP + .2, rt.uniform(.08, .22), hh)
put(poly('FallsIce', iv, if_, ICE), gr)
# the rock face behind the falls, leaning back, rough
RV, RF = [], []; XS_ = np.arange(FALL_X - 11, FALL_X + 11.01, .75); ROWS = 9
for i, xx in enumerate(XS_):
    top = float(base_h(xx, -82.8)) + .25
    for k in range(ROWS + 1):
        t = k / ROWS; zz = -.9 + (top + .9) * t
        lean = -80.2 - 2.4 * t - .35 * math.sin(xx * 1.7 + k * 2.1) - .25 * math.sin(xx * .6 - k)
        if abs(xx - FALL_X) < 2.6 and zz > FALL_TOP - .3: lean -= .6   # the lip's notch
        RV.append(BL(xx, lean, zz))
for i in range(len(XS_) - 1):
    for k in range(ROWS):
        a = i * (ROWS + 1) + k; RF.append((a, a + ROWS + 1, a + ROWS + 2, a + 1))
o = poly('CliffFace', RV, RF, ROCK)
for p_ in o.data.polygons:
    if p_.normal.y > 0: p_.flip()
put(o, gr)
put(blob('CliffBoulders', [{'co': BL(FALL_X + a, -79.6 + b, -.2 + c), 'r': r, 'size': (1.3, 1.0, .8)} for a, b, c, r in
                           ((-6.5, .4, .1, .9), (-4.2, .9, -.2, .7), (4.4, .8, -.1, .8), (6.8, .2, .2, 1.0), (-8.6, -.2, .3, .9), (8.9, .1, .3, .8),
                            (-3.0, 1.9, -.6, .5), (3.2, 2.0, -.6, .55))], ROCK, res=.12, ratio=.4), gr)
put(blob('CliffSnow', [{'co': BL(FALL_X + a, -79.5 + b, .55 + c), 'r': r * .8, 'size': (1.4, 1.0, .35)} for a, b, c, r in
                        ((-6.5, .4, .1, .9), (4.4, .8, -.1, .8), (6.8, .2, .2, 1.0), (-8.6, -.2, .3, .9), (8.9, .1, .3, .8))], SNOW, res=.1, ratio=.4), gr)
put(blob('SpringRocks', [{'co': BL(FALL_X + a, -90.8 + b, FALL_TOP + c), 'r': r, 'size': (1.2, 1.0, .8)} for a, b, c, r in
                         ((-1.6, 0, .2, .9), (1.5, -.3, .3, 1.0), (0, -1.0, .6, 1.1), (-2.8, -.6, .4, .8), (2.9, .2, .2, .7))], ROCK, res=.1, ratio=.4), gr)
# the lake: shelf ice over dark water, open where the river comes in, snow drifted on it
lv, lf = [], []; NA, NRD = 48, 9
for k in range(NRD + 1):
    for a in range(NA):
        t = k / NRD * 1.16; ang = a * TAU_ / NA
        lv.append(BL(LAKE_C[0] + LAKE_R[0] * t * math.cos(ang), LAKE_C[1] + LAKE_R[1] * t * math.sin(ang), ICE_Y))
MOUTH = (53.0, 25.8)
for k in range(NRD):
    for a in range(NA):
        p_ = [lv[k * NA + a], lv[k * NA + (a + 1) % NA], lv[(k + 1) * NA + (a + 1) % NA], lv[(k + 1) * NA + a]]
        cx_, cz_ = sum(q[0] for q in p_) / 4, -sum(q[1] for q in p_) / 4
        if math.hypot(cx_ - MOUTH[0], cz_ - MOUTH[1]) < 3.6 or math.hypot(cx_ - 61.5, cz_ - 33.5) < .7: continue   # open water; an ice-fishing hole
        lf.append((k * NA + a, k * NA + (a + 1) % NA, (k + 1) * NA + (a + 1) % NA, (k + 1) * NA + a))
o = poly('LakeIce', lv, lf, LAKEICE)
for p_ in o.data.polygons:
    if p_.normal.z < 0: p_.flip()
put(o, gr)
wv = [BL(LAKE_C[0] + LAKE_R[0] * 1.2 * math.cos(a * TAU_ / 32), LAKE_C[1] + LAKE_R[1] * 1.2 * math.sin(a * TAU_ / 32), WATER_Y + .1) for a in range(32)]
o = poly('NoColLakeWater', [BL(LAKE_C[0], LAKE_C[1], WATER_Y + .1)] + wv, [(0, 1 + k, 1 + (k + 1) % 32) for k in range(32)], WATER)
for p_ in o.data.polygons:
    if p_.normal.z < 0: p_.flip()
put(o, gr)
put(blob('LakeSnow', [{'co': BL(LAKE_C[0] + a, LAKE_C[1] + b, ICE_Y), 'r': r, 'size': (2.6, 1.6, .12)} for a, b, r in
                      ((-5, 2, .9), (3, -2, .8), (6, 3, 1.0), (-1, 5, .7), (-8, -1, .6), (8, -3.5, .7))], SNOW, res=.08, ratio=.4), gr)

# ---------------------------------------------------------------- local frames: build at the origin, then place
def frame(name, parent):
    return empty(name, (0, 0, 0), parent)
def place(g, gx, gz, yaw, h=0.0):
    """Moves a group built at the origin (front facing Blender -Y) to Godot (gx, gz), turned so its front faces the
    Godot direction (sin yaw, cos yaw)."""
    g.location = BL(gx, gz, h); g.rotation_euler.z = yaw
def yaw_to(fx, fz): return math.atan2(fx, fz)   # Godot facing -> rotation (Blender z == Godot y)
def prism(name, us, y0, y1, zb, zt, m, parent):
    """A solid along local X: at each u its cross-section is the rectangle y0..y1 by zb(u)..zt(u)."""
    v, f = [], []
    for u in us: v += [(u, y0, zb(u)), (u, y1, zb(u)), (u, y1, zt(u)), (u, y0, zt(u))]
    for i in range(len(us) - 1):
        a = i * 4
        f += [(a, a + 4, a + 7, a + 3), (a + 1, a + 2, a + 6, a + 5), (a + 3, a + 7, a + 6, a + 2), (a, a + 1, a + 5, a + 4)]
    n = len(us) - 1; f += [(0, 3, 2, 1), (n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3)]
    return put(poly(name, v, f, m), parent)
def road_yaw(T): return math.atan2(-T[1], T[0])   # Blender rotation that turns local +X along the Godot direction T
BRIDGE_STONE = mat('BridgeStone', 0x9A948C, .9)

# the stone bridge on Main Street: a low arch, the road humped over it, walkways and parapets with snow on the caps
i_, P_, T_ = MAIN_X; g = frame('StoneBridge', gr)
hump = lambda u: MAIN.hump[2] * math.cos(math.pi * min(abs(u), SB_L) / (2 * SB_L)) ** 2
arch = lambda u: -1.15 + 1.35 * math.sqrt(max(0.0, 1 - (u / 5.0) ** 2))
US = np.linspace(-SB_L, SB_L, 57)
deck_b = lambda u: arch(u) if abs(u) < 5.0 else -1.3
prism('BridgeDeck', US, -5.15, 5.15, deck_b, lambda u: hump(u) - .04, BRIDGE_STONE, g)   # under the asphalt
for sy in (-1, 1):
    y0, y1 = sorted((sy * 3.2, sy * 4.7))
    o_ = prism('BridgeWalk', US, y0, y1, lambda u: hump(u) - .05, lambda u: hump(u) + .15, WALKS, g); uvl = o_.data.uv_layers.new(name='UVMap')
    for li, lp in enumerate(o_.data.loops): co = o_.data.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / 2.4, (abs(co.y) - 3.2) / 2.4)
    y0, y1 = sorted((sy * 4.7, sy * 5.15))
    prism('BridgeParapet', US, y0, y1, lambda u: hump(u) - .05, lambda u: hump(u) + 1.05, BRIDGE_STONE, g)
    y0, y1 = sorted((sy * 4.62, sy * 5.25))
    prism('BridgeCap', US, y0, y1, lambda u: hump(u) + 1.05, lambda u: hump(u) + 1.15, STONE2, g)
    y0, y1 = sorted((sy * 4.7, sy * 5.17))
    prism('BridgeCapSnow', US[2:-2], y0, y1, lambda u: hump(u) + 1.15, lambda u: hump(u) + 1.24, SNOW, g)
    M = Mesher()   # the arch ring's voussoirs, proud of the face
    for k in range(17):
        a = math.pi * (k + .5) / 17; u = -5.0 * math.cos(a); zz = -1.15 + 1.35 * math.sin(a)
        M.box((u, sy * 5.2, zz + .14 * math.sin(a)), (.34, .12, .3), rot=(0, -(math.pi / 2 - a) * (1 if u < 0 else 1), 0))
    stones(M, -SB_L, SB_L, sy * 5.18, hump(SB_L) + .15, hump(SB_L) + .95, d=.05, rows=3, seed=60 + sy)
    M.out('BridgeStones', STONE, g)
    for u in (-SB_L + .3, SB_L - .3):   # lantern posts at the four corners
        L_ = Mesher(); L_.box((u, sy * 4.92, hump(u) + 1.55), (.3, .3, .7)); L_.box((u, sy * 4.92, hump(u) + 1.93), (.38, .38, .06))
        L_.out('BridgePost', STONE2, g)
        put(box('BridgeLamp', (.2, .2, .3), (u, sy * 4.92, hump(u) + 2.12), LANTERN), g)
        put(box('BridgeLampCap', (.3, .3, .06), (u, sy * 4.92, hump(u) + 2.3), IRONK), g)
place(g, P_[0], P_[1], road_yaw(T_))

# the covered bridge on Maple Lane: barn-red plank walls with window slots, a snowy gable roof, lanterns at each portal
i_, P_, T_ = MAPLE_X; g = frame('CoveredBridge', gr)
BRED, BWHITE = mat('BridgeRed', 0x8E3B2E, .85), mat('BridgeTrim', 0xEFE3C8, .7)
HW, WH, RS = 4.6, 3.8, 1.9   # inner half width, wall height, roof rise
prism('CBDeck', np.linspace(-CB_L, CB_L, 3), -HW - .1, HW + .1, lambda u: -.7, lambda u: -.03, mat('CBTimber', 0x5A3A26, .8), g)
for u0 in (-CB_L - .6, CB_L - .9):
    put(box('CBAbutment', (1.5, 2 * HW + 1.2, 1.6), (u0 + .75, 0, -.85), BRIDGE_STONE), g)
for sy in (-1, 1):
    put(box('CBWalk', (2 * CB_L, 1.4, .18), (0, sy * (HW - .7), .06), mat('CBBoards', 0x7A5234, .85)), g)
    M = Mesher()
    for k in range(int(2 * CB_L / .3)):
        u = -CB_L + .15 + k * .3
        if 1.4 < (u % 2.6) < 2.2: M.box((u, sy * HW, .55), (.28, .08, 1.1)); M.box((u, sy * HW, 3.35), (.28, .08, .9))   # a window slot
        else: M.box((u, sy * HW, WH / 2), (.28, .08, WH))
    M.out('CBPlanks', BRED, g)
    T2 = Mesher()
    for u in np.arange(-CB_L, CB_L + .01, 2.6): T2.box((u, sy * (HW - .1), WH / 2), (.22, .2, WH))
    T2.box((0, sy * (HW - .1), WH - .1), (2 * CB_L, .22, .2)); T2.box((0, sy * (HW - .1), .1), (2 * CB_L, .22, .2))
    T2.out('CBFrame', mat('CBTimber', 0x5A3A26, .8), g)
    sl = math.atan2(RS, HW + .5); half = HW + .9; span = half / math.cos(sl)
    put(box('CBRoof', (2 * CB_L + 1.0, span, .16), (0, sy * half / 2, WH + RS - math.tan(sl) * half / 2), mat('ShopRoof', 0x3E2B23, .85), rot=(-sy * sl, 0, 0)), g)
    put(box('CBRoofSnow', (2 * CB_L + .9, span - .1, .12), (0, sy * (half / 2 + .1 * math.sin(sl)), WH + RS - math.tan(sl) * half / 2 + .13), SNOW, rot=(-sy * sl, 0, 0)), g)
for ux in (-CB_L, CB_L):   # the portals: gable boards above the opening, trim, a lantern each side
    v = [(ux, -HW - .4, WH), (ux, HW + .4, WH), (ux, 0, WH + RS - .05)]
    put(poly('CBGable', [(ux - .05, p[1], p[2]) for p in v] + [(ux + .05, p[1], p[2]) for p in v], [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], BRED), g)
    put(box('CBHeader', (.16, 2 * HW + .3, .3), (ux, 0, WH - .1), BWHITE), g)
    for sy in (-1, 1): lantern(g, ux, sy * (HW + .08), 2.4, out=2 if ux > 0 else -2)
place(g, P_[0], P_[1], road_yaw(T_))

# ---------------------------------------------------------------- the market square
SQ = ((PLAZA[0] + PLAZA[1]) / 2, (PLAZA[2] + PLAZA[3]) / 2)   # (64, -17.5)
g = frame('Gazebo', gr)
GW, GT = mat('GazeboWhite', 0xEFE8DA, .7), mat('GazeboRoof', 0x4C6656, .85)
put(cone('GazeboFloor', 3.3, 3.3, .4, (0, 0, .35), mat('GazeboBase', 0x8E8A84, .9), verts=8), g)
put(cone('GazeboDeck', 3.15, 3.15, .06, (0, 0, .58), mat('CBBoards', 0x7A5234, .85), verts=8), g)
for k in range(2): put(box('GazeboStep', (1.6, .4, .2 + k * .2), (0, -3.5 + k * .35, .15 + (.2 + k * .2) / 2), STONE), g)
M = Mesher()
for k in range(8):
    a = (k + .5) * TAU_ / 8; px, py = 3.0 * math.cos(a), 3.0 * math.sin(a); M.box((px, py, 1.95), (.16, .16, 2.75))
    a2 = (k + 1.5) * TAU_ / 8; qx, qy = 3.0 * math.cos(a2), 3.0 * math.sin(a2)
    mx, my = (px + qx) / 2, (py + qy) / 2; L_ = math.hypot(qx - px, qy - py); ang = math.atan2(qy - py, qx - px)
    if not (my < -2 and abs(mx) < 1): M.box((mx, my, 1.45), (L_, .08, .08), rot=(0, 0, ang)); M.box((mx, my, .75), (L_, .06, .06), rot=(0, 0, ang))
    M.box((mx, my, 3.25), (L_ + .1, .1, .2), rot=(0, 0, ang))   # the frieze
M.out('GazeboFrame', GW, g)
put(cone('GazeboRoof', 3.75, .25, 1.6, (0, 0, 4.15), GT, verts=8, rot=(0, 0, TAU_ / 16)), g)
put(cone('GazeboRoofSnow', 3.6, .2, 1.5, (0, 0, 4.27), SNOW, verts=8, rot=(0, 0, TAU_ / 16)), g)
put(cone('GazeboFinial', .1, .02, .6, (0, 0, 5.2), IRONK, verts=6), g)
Bk = {}
for k in range(8):
    a, a2 = (k + .5) * TAU_ / 8, (k + 1.5) * TAU_ / 8
    for t in np.linspace(.08, .92, 6):
        px = 3.08 * ((1 - t) * math.cos(a) + t * math.cos(a2)); py = 3.08 * ((1 - t) * math.sin(a) + t * math.sin(a2))
        Bk.setdefault(int(t * 50 + k) % 4, Mesher()).box((px, py, 3.1 - .12 * math.sin(math.pi * t)), (.05, .05, .07))
for k, m_ in Bk.items(): m_.out('GazeboBulbs', BULBS[k], g)
place(g, SQ[0], SQ[1], 0, .15)
TREE_AT = (70.6, -21.6)   # the square's big pine (town.tscn SquareTree), in a stone planter
g = frame('Planter', gr); M = Mesher()
for k in range(14):
    a = k * TAU_ / 14; M.box((1.55 * math.cos(a), 1.55 * math.sin(a), .3), (.72, .3, .3), rot=(0, 0, a + math.pi / 2))
M.out('PlanterStones', STONE, g)
put(cone('PlanterSnow', 1.45, 1.45, .06, (0, 0, .42), SNOW, verts=14), g)
place(g, TREE_AT[0], TREE_AT[1], 0, .15)
for k, (bx, bz) in enumerate(((SQ[0] - 6.4, SQ[1]), (SQ[0] + 6.6, SQ[1] + 2.4), (SQ[0] - 2.0, SQ[1] - 5.6))):
    g = frame('SquareBench', gr); bench(g, 0, 0, 1.6); place(g, bx, bz, yaw_to(SQ[0] - bx, SQ[1] - bz), .15)
def stall(label, gx, gz, canvas):
    """A market stall: a counter, four posts, a striped canvas roof with snow, a sign board and a string of bulbs."""
    g = frame('Stall_' + label, gr); W_ = mat('StallWood', 0x8A5A36, .8)
    put(box('StallCounter', (2.6, .7, 1.0), (0, -.1, .5), W_, bevel=.02), g)
    put(box('StallTop', (2.8, .85, .06), (0, -.1, 1.03), mat('ShopTrim', 0xEFE3C8, .7)), g)
    M = Mesher()
    for sx in (-1, 1):
        for sy in (-.5, 1.0): M.box((sx * 1.3, sy, 1.25), (.1, .1, 2.5))
    M.out('StallPosts', W_, g)
    for k in range(8):
        put(box('StallCanvas', (2.9 / 8 + .01, 2.0, .04), (-1.45 + (k + .5) * 2.9 / 8, .25, 2.6), canvas if k % 2 == 0 else mat('ShopTrim', 0xEFE3C8, .7), rot=(-.25, 0, 0)), g)
    put(box('StallSnow', (2.85, 1.9, .07), (0, .27, 2.68), SNOW, rot=(-.25, 0, 0)), g)
    put(box('StallSign', (1.8, .06, .4), (0, -.6, 2.15), W_, bevel=.01), g)
    empty('SignText_' + label, (0, -.64, 2.15), g)
    B = Mesher()
    for t in np.linspace(.05, .95, 9): B.box((-1.4 + 2.8 * t, -.78, 2.35 - .15 * math.sin(math.pi * t)), (.05, .05, .07))
    B.out('StallBulbs', BULBS[0], g)
    for k in range(3): put(cone('StallMug', .06, .055, .12, (-.6 + k * .3, -.25, 1.12), mat('MugRed', 0xB8322E, .5), verts=8), g)
    return g
for label, gx, canvas in (('cocoa', 58.0, mat('CanvasRed', 0xB0413A, .85)), ('nuts', 70.0, mat('CanvasGreen', 0x4E7A4F, .85))):
    place(stall(label, gx, PLAZA[3] - 1.6, canvas), gx, PLAZA[3] - 1.6, yaw_to(0, -1), .15)   # backs to the square's south edge, facing in
# the overlook: a log railing on the drop to the river and a bench facing the falls
g = frame('Overlook', gr); M = Mesher(); cx, cz, r = DISCS['Overlook']
for k in range(16):
    a = math.radians(140 + k * 9); a2 = math.radians(140 + (k + 1) * 9)
    p = (cx + (r - .3) * math.cos(a), cz + (r - .3) * math.sin(a)); q = (cx + (r - .3) * math.cos(a2), cz + (r - .3) * math.sin(a2))
    M.box(BL(*p, .65), (.14, .14, 1.0))
    m_ = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2); L_ = math.hypot(q[0] - p[0], q[1] - p[1]); ang = math.atan2(-(q[1] - p[1]), q[0] - p[0])
    M.box(BL(*m_, 1.05), (L_ + .1, .12, .12), rot=(0, 0, ang)); M.box(BL(*m_, .65), (L_ + .1, .1, .1), rot=(0, 0, ang))
M.out('OverlookRail', mat('CBTimber', 0x5A3A26, .8), g)
g2 = frame('OverlookBench', gr); bench(g2, 0, 0, 1.6); place(g2, cx - 1.5, cz - 1.0, yaw_to(FALL_X - cx, -80 - cz), .15)
# the docks: a plank pier into the lake with a lantern post, a second short one by the boathouse
def dock(name, gx, gz, length, yaw, w=2.2):
    g = frame(name, gr); M, P = Mesher(), Mesher()
    for k in range(int(length / .32)): M.box((0, -.2 - k * .32, .08), (w, .28, .08))
    for k in range(int(length / 2) + 1):
        for sx in (-1, 1): P.box((sx * (w / 2 - .1), -.3 - k * 2.0, -.45), (.18, .18, 1.2))
    M.out('DockPlanks', mat('DockWood', 0x8A6A4E, .85), g); P.out('DockPosts', mat('CBTimber', 0x5A3A26, .8), g)
    put(blob('DockSnow', [{'co': (rt.uniform(-.5, .5), -.6 - k * 1.9, .13), 'r': .3, 'size': (2.2, 1.6, .18)} for k in range(int(length / 2.2))], SNOW, res=.05, ratio=.4), g)
    place(g, gx, gz, yaw, .12)
    return g
g = dock('Dock', 58.0, 19.9, 9.4, 0.0)   # out from the north shore, south over the ice
L_ = empty('DockLamp', (0, 0, 0), g); lantern(g, .95, -8.6, 1.7, out=2)
P = Mesher(); P.box((.95, -8.6, .9), (.12, .12, 1.8)); P.out('DockLampPost', mat('CBTimber', 0x5A3A26, .8), g)
g2 = frame('DockBench', gr); bench(g2, 0, 0, 1.4); place(g2, 58.0, 28.0, 0.0, .2)
# a little ice-fishing hut out on the lake by its hole
g = frame('IceHut', gr)
put(box('HutBody', (1.6, 1.4, 1.7), (0, .7, .85), mat('HutGreen', 0x4E6B5A, .85)), g)
put(box('HutRoof', (1.9, 1.8, .1), (0, .7, 1.85), mat('ShopRoof', 0x3E2B23, .85), rot=(.18, 0, 0)), g)
put(box('HutRoofSnow', (1.85, 1.7, .1), (0, .7, 1.95), SNOW, rot=(.18, 0, 0)), g)
put(box('HutDoor', (.6, .05, 1.3), (-.3, -.01, .7), mat('ShopWood', 0x8A5A36, .75)), g)
put(cone('HutPipe', .06, .06, .7, (.5, 1.0, 2.2), IRONK, verts=8), g)
place(g, 63.5, 34.5, yaw_to(-1, -1), ICE_Y)

# ---------------------------------------------------------------- the buildings (outsides only)
bd = item('Town_buildings', 0)
WLIT, WDARK = SHOP_COMMON['WGLASS'], mat('WinDark', 0x26303A, .15)
AMBER = glow('ChapelGlass', 0xE8B060, 1.8, .2)
LAYOUT = {'buildings': [], 'place': {}, 'lamps': [], 'trees': [], 'walls': []}
FOOT = []   # (key, centre, half sizes, axes) for the overlap check
def snap(rx, rz, setback):
    """The front-wall middle for a building near (rx, rz): on the nearest road's side that point is on, `setback`
    metres back from the sidewalk, and the way it faces (toward the road)."""
    best = None
    for r in ALLR:
        dd, bi = pdist([(rx, rz)], r.P)
        if best is None or dd[0] < best[0]: best = (dd[0], r, bi[0])
    _, r, i = best; P0, N0 = r.P[i], r.N[i]
    side = 1 if (np.array([rx, rz]) - P0) @ N0 > 0 else -1
    return P0 + N0 * side * (r.half + 2.6 + setback), -N0 * side
def wb(M, axis, a, wall, z, along, out, h):
    if axis == 'x': M.box((a, wall, z), (along, out, h))
    else: M.box((wall, a, z), (out, along, h))
def icicles(v, f, pts, r_):
    for (x_, y_, z_) in pts:
        if r_.random() < .35: continue
        icicle(v, f, x_, y_, z_, r_.uniform(.025, .05), r_.uniform(.12, .45))
def join_children(g, name):
    ms = [o for o in g.children_recursive if o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    if o.parent != g: parent_keep(o, g)
    return o
FND, OV = .35, .35
def bld(key, front, f, w, d, st=1, roof='side', siding=0x6E8B74, trim=0xEFE3C8, roofc=0x3E2B23, door=0x8E2A26, porch=False,
        shutters=None, kind=None, sh=2.8, pitch=36, lap_on=True, dx=0.0, wins=None, side_wins=True, sign=None, seed=1, solid_h=None):
    if kind == 'diner': return diner_bld(key, front, f, w, d, seed)
    r_ = _r.Random(seed)
    g = frame('Bld_' + key, bd)
    SID = mat('Sid%06X' % siding, siding, .8); TR = mat('Trim%06X' % trim, trim, .7); RF = mat('Roof%06X' % roofc, roofc, .85)
    LAPM = mat('Lap%06X' % siding, darker(siding, .8), .85); DR = mat('Door%06X' % door, door, .7)
    H = FND + st * sh; a = math.radians(pitch)
    put(box('Core', (w, d, H + .8), (0, d / 2, (H - .8) / 2), SID), g)   # down past the ground: no gap on a slope
    T, GL, GD, SH, L, ST, WB = (Mesher() for _ in range(7))
    for yy in (-.03, d + .03): stones(ST, -w / 2, w / 2, yy, -.4, FND, d=.06, rows=3, seed=seed)
    for sx in (-1, 1): stones(ST, 0, d, sx * (w / 2 + .03), -.4, FND, axis='y', rows=3, seed=seed + 3 + sx)
    for sx in (-1, 1):
        for yy in (0, d): T.box((sx * (w / 2 - .01), yy, (FND + H) / 2), (.16, .16, H - FND))
    # windows: front (axis x, wall y 0, out -1), sides (axis y, wall x +-w/2), back plain
    holes = {'f': [], 's': []}
    def window(axis, a_, wall, out, zb, ww, wh, lit=None, shut=shutters, box_=False):
        lit = r_.random() < .72 if lit is None else lit
        wb(GL if lit else GD, axis, a_, wall + out * .015, zb + wh / 2, ww, .04, wh)
        for zz in (zb, zb + wh): wb(T, axis, a_, wall + out * .04, zz, ww + .14, .07, .08)
        for aa in (a_ - ww / 2, a_ + ww / 2): wb(T, axis, aa, wall + out * .04, zb + wh / 2, .08, .07, wh)
        wb(T, axis, a_, wall + out * .045, zb + wh / 2, .05, .05, wh); wb(T, axis, a_, wall + out * .045, zb + wh * .6, ww, .05, .05)
        wb(T, axis, a_, wall + out * .09, zb - .04, ww + .26, .16, .06)
        if shut:
            for sx in (-1, 1): wb(SH, axis, a_ + sx * (ww / 2 + .27), wall + out * .05, zb + wh / 2, .4, .05, wh + .04)
        if box_:
            wb(WB, axis, a_, wall + out * .2, zb - .2, ww + .1, .25, .22)
            snow_boxes.append((axis, a_, wall + out * .2, zb - .07, ww + .06))
        holes['f' if axis == 'x' else 's'].append((a_ - ww / 2 - .05, a_ + ww / 2 + .05, zb - .05, zb + wh + .05))
    snow_boxes = []
    DW_ = 1.6 if kind in ('post', 'townhall', 'library') else 1.05
    for k in range(st):
        zb = FND + k * sh + .85
        if k == 0 and wins is not None:
            for (wx, wz, ww, wh) in wins: window('x', wx, 0, -1, FND + wz, ww, wh, lit=True, shut=False)
        else:
            n = max(2, int(round((w - 1.2) / 2.3)))
            for wx in np.linspace(-w / 2 + 1.2, w / 2 - 1.2, n):
                if k == 0 and abs(wx - dx) < DW_ / 2 + .75: continue
                window('x', wx, 0, -1, zb, .9, 1.3, box_=(k == 0 and r_.random() < .5))
        if side_wins:
            for sx in (-1, 1):
                for wy in np.linspace(1.4, d - 1.4, max(1, int((d - 1.5) / 2.6))):
                    window('y', wy, sx * w / 2, sx, zb, .9, 1.3, shut=False)
    # the door, a step, a wreath and a lantern
    if kind not in ('boathouse',):
        wb(T, 'x', dx, -.03, FND + 1.12, DW_ + .2, .08, 2.25)
        for k_ in ((-.25, .25) if DW_ > 1.2 else (0,)):
            put(box('Door', (DW_ / (2 if DW_ > 1.2 else 1) - .06, .08, 2.1), (dx + k_ * DW_ * 1.0, -.07, FND + 1.05), DR, bevel=.01), g)
        wb(GL, 'x', dx, -.075, FND + 1.65, min(.5, DW_ / 3), .02, .45)
        holes['f'].append((dx - DW_ / 2 - .1, dx + DW_ / 2 + .1, 0, FND + 2.25))
        if not porch:
            for k_ in range(2 if FND > .3 else 1): ST.box((dx, -.3 - k_ * .32, FND / 2 - k_ * .1), (DW_ + .6, .32 + k_ * .32, FND - k_ * .2))
        if r_.random() < .75 and DW_ < 1.2: wreath(g, dx, -.12, FND + 1.6, r=.17)
        lantern(g, dx + DW_ / 2 + .35, -.02, FND + 1.95)
    if porch:
        pw = min(w - .6, 4.4); PD = 1.9
        put(box('PorchDeck', (pw, PD, FND), (dx, -PD / 2, FND / 2), mat('DeckWood', 0x7A5234, .8)), g)
        ST.box((dx, -PD - .25, FND / 4), (1.4, .5, FND / 2))
        for px in (dx - pw / 2 + .12, dx + pw / 2 - .12): T.box((px, -PD + .12, FND + 1.2), (.14, .14, 2.4))
        for sx in (-1, 1):
            T.box((dx + sx * (pw / 4 + .35), -PD + .12, FND + .85), (pw / 2 - .7, .06, .06)); T.box((dx + sx * (pw / 4 + .35), -PD + .12, FND + .2), (pw / 2 - .7, .06, .06))
            for k_ in range(int((pw / 2 - .7) / .3)): T.box((dx + sx * (.7 + k_ * .3), -PD + .12, FND + .52), (.04, .04, .64))
        put(box('PorchRoof', (pw + .4, PD + .5, .12), (dx, -PD / 2 - .05, FND + 2.55), RF, rot=(.24, 0, 0)), g)
        put(box('PorchRoofSnow', (pw + .3, PD + .4, .1), (dx, -PD / 2 - .05, FND + 2.67), SNOW, rot=(.24, 0, 0)), g)
    # siding boards round the holes
    if lap_on:
        lap(L, -w / 2, w / 2, -.012, FND, H, holes=holes['f'])
        lap(L, -w / 2, w / 2, d + .012, FND, H)
        for sx in (-1, 1): lap(L, 0, d, sx * (w / 2 + .012), FND, H, holes=holes['s'], axis='y')
    # the roof
    iv_, if_ = [], []
    if roof == 'side':
        RISE = d / 2 * math.tan(a); span = (d / 2 + OV) / math.cos(a)
        for s in (-1, 1):
            yc = (d / 2 + (-OV if s < 0 else d + OV)) / 2; zc = (H - OV * math.tan(a) + H + RISE) / 2
            ny, nz = s * math.sin(a), math.cos(a)
            put(box('Roof', (w + 2 * OV, span, .16), (0, yc + ny * .08, zc + nz * .08), RF, rot=(-s * a, 0, 0)), g)
            put(box('RoofSnow', (w + 2 * OV - .08, span - .06, .1), (0, yc + ny * .2, zc + nz * .2), SNOW, rot=(-s * a, 0, 0)), g)
            T.box((0, -OV + .02 if s < 0 else d + OV - .02, H - OV * math.tan(a) - .02), (w + 2 * OV, .06, .16))
        for sx in (-1, 1):
            xx = sx * w / 2
            put(poly('Gable', [(xx - .1, 0, H), (xx - .1, d, H), (xx - .1, d / 2, H + RISE), (xx + .1, 0, H), (xx + .1, d, H), (xx + .1, d / 2, H + RISE)],
                     [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], SID), g)
            for s in (-1, 1):
                T.box((xx + sx * (OV - .04), d / 2 + s * (d / 4 + OV / 2), H + RISE / 2 - OV * math.tan(a) / 2 + .05), (.06, span + .02, .16), rot=(-s * a, 0, 0))
            if r_.random() < .6: window('y', d / 2, xx, sx, H + .15, .7, .8, shut=False)
        icicles(iv_, if_, [(xx_, -OV + .05, H - OV * math.tan(a) - .05) for xx_ in np.arange(-w / 2 - OV + .2, w / 2 + OV, .3)], r_)
        ridge_z = H + RISE
        def roof_z(px, py): return H + RISE - abs(py - d / 2) * math.tan(a)
    elif roof == 'front':
        RISE = w / 2 * math.tan(a); span = (w / 2 + OV) / math.cos(a)
        for s in (-1, 1):
            xc = s * (w / 2 + OV) / 2; zc = (H - OV * math.tan(a) + H + RISE) / 2; nx, nz = s * math.sin(a), math.cos(a)
            put(box('Roof', (span, d + 2 * OV, .16), (xc + nx * .08, d / 2, zc + nz * .08), RF, rot=(0, s * a, 0)), g)
            put(box('RoofSnow', (span - .06, d + 2 * OV - .08, .1), (xc + nx * .2, d / 2, zc + nz * .2), SNOW, rot=(0, s * a, 0)), g)
            icicles(iv_, if_, [(s * (w / 2 + OV - .05), yy, H - OV * math.tan(a) - .05) for yy in np.arange(-OV + .2, d + OV, .3)], r_)
        for yy in (0, d):
            put(poly('Gable', [(-w / 2, yy - .1, H), (w / 2, yy - .1, H), (0, yy - .1, H + RISE), (-w / 2, yy + .1, H), (w / 2, yy + .1, H), (0, yy + .1, H + RISE)],
                     [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], SID), g)
            for s in (-1, 1):
                T.box((s * (w / 4 + OV / 2), yy - .14 if yy == 0 else yy + .14, H + RISE / 2 - OV * math.tan(a) / 2 + .05), (span + .02, .06, .16), rot=(0, s * a, 0))
        if kind not in ('chapel',): window('x', 0, -.1, -1, H + .25, .8, .9, shut=False)
        ridge_z = H + RISE
        def roof_z(px, py): return H + RISE - abs(px) * math.tan(a)
    else:   # flat, with a parapet
        for (cx_, cy_, sx_, sy_) in ((0, -.05, w + .2, .25), (0, d + .05, w + .2, .25), (-w / 2 - .05, d / 2, .25, d), (w / 2 + .05, d / 2, .25, d)):
            T.box((cx_, cy_, H + .3), (sx_, sy_, .6))
        put(box('RoofSnow', (w - .1, d - .1, .12), (0, d / 2, H + .06), SNOW), g)
        ridge_z = H + .6
        def roof_z(px, py): return H
    if iv_: put(poly('Icicles', iv_, if_, ICE), g)
    if kind not in ('diner', 'boathouse', 'library', 'townhall') and roof != 'flat':
        cx_ = r_.choice((-1, 1)) * (w / 2 - .8) if roof == 'side' else r_.choice((-1, 1)) * w * .22
        cy_ = d * .62
        chimney(g, cx_, cy_, roof_z(cx_, cy_) - .3, ridge_z + .6, w=.6, seed=seed)
    for M_, m_, n_ in ((T, TR, 'Trim'), (GL, WLIT, 'Glass'), (GD, WDARK, 'GlassDark'), (SH, mat('Shut%06X' % (shutters or 0), shutters or 0, .75), 'Shutters'),
                       (L, LAPM, 'Lap'), (ST, STONE, 'Stones'), (WB, mat('WinBox', 0x6E4A2E, .8), 'WinBox')):
        M_.out(n_, m_, g)
    for (axis, a_, wall, z_, ww) in snow_boxes:
        put(box('BoxSnow', (ww, .22, .08) if axis == 'x' else (.22, ww, .08), (a_, wall, z_) if axis == 'x' else (wall, a_, z_), SNOW), g)
    put(blob('Drift', [{'co': (sx * (w / 2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    if r_.random() < .6 and kind is None:
        for sx in (-1, 1): shrub(g, sx * (w / 2 - .55), -.75 - (1.9 if porch else 0), .25, r=.3)
    if sign:   # a carved board over the door with the name (town.gd writes it on SignText_<key>)
        sw_, sz_ = sign
        put(box('SignBoard', (sw_, .08, .6), (dx, -.14, sz_), mat('ShopWood', 0x8A5A36, .75), bevel=.02), g)
        put(box('SignEdge', (sw_ + .1, .05, .68), (dx, -.11, sz_), TR, bevel=.01), g)
        empty('SignText_' + key, (dx, -.19, sz_), g)
    extra = KINDS.get(kind)
    if extra: extra(g, w, d, H, ridge_z, TR, SID, RF, r_)
    join_children(g, 'Bld_' + key + 'Mesh')
    place(g, front[0], front[1], yaw_to(*f), .12)
    c = front - f * d / 2; LAYOUT['buildings'].append({'key': key, 'x': round(float(c[0]), 3), 'z': round(float(c[1]), 3), 'yaw': round(yaw_to(*f), 4),
                                                       'w': w, 'd': d, 'h': round(solid_h or ridge_z, 2)})
    FOOT.append((key, c, (w / 2, d / 2), (np.array([f[1], -f[0]]), np.array(f))))
    return g

# ---------------------------------------------------------------- what makes each special building itself
def awning(g, x0, x1, z, col, n=10, depth=.95):
    A = mat('Awn%06X' % col, col, .8); C = mat('ShopTrim', 0xEFE3C8, .7)
    for k in range(n):
        put(box('Awning', ((x1 - x0) / n + .01, depth, .03), (x0 + (k + .5) * (x1 - x0) / n, -depth / 2 + .05, z), A if k % 2 == 0 else C, rot=(math.radians(30), 0, 0)), g)
    put(box('AwningValance', (x1 - x0 + .02, .03, .2), (x0 / 2 + x1 / 2, -depth * .87, z - depth * .25 - .1), A), g)
    put(box('AwningSnow', (x1 - x0 - .05, depth - .1, .05), ((x0 + x1) / 2, -depth / 2 + .08, z + .06), SNOW, rot=(math.radians(30), 0, 0)), g)
def bulbs_along(g, x0, x1, y, z, sag=.15, n=12, cols=(0, 1, 2, 3)):
    Bk = {}
    for k in range(n):
        t = (k + .5) / n; Bk.setdefault(cols[k % len(cols)], Mesher()).box((x0 + (x1 - x0) * t, y, z - sag * math.sin(math.pi * t)), (.05, .05, .07))
    for k, m_ in Bk.items(): m_.out('Bulbs', BULBS[k], g)
def k_cafe(g, w, d, H, rz, TR, SID, RF, r_):
    awning(g, -w / 2 + .2, w / 2 - .2, FND + 2.55, 0x2F6B62)
    bulbs_along(g, -w / 2 + .2, w / 2 - .2, -.9, FND + 2.2)
    put(cone('CupSign', .2, .15, .3, (-.95, -.14, FND + 3.95), mat('ShopTrim', 0xEFE3C8, .7), verts=10), g)
    put(torus('CupHandle', .09, .025, (-.73, -.14, FND + 3.97), mat('ShopTrim', 0xEFE3C8, .7), rot=(math.pi / 2, 0, 0), seg=10, ring=4), g)
    for k in range(3): put(box('Steam', (.03, .02, .22), (-1.02 + k * .08, -.14, FND + 4.28 + .03 * (k % 2)), mat('Steam', 0xF4EEE4, .9), rot=(0, .3 * (k - 1), 0)), g)
    for tx in (-2.0, 2.0):   # two bistro tables with chairs, snow on them
        put(cone('TableLeg', .05, .05, .72, (tx, -2.1, .36), IRONK, verts=8), g)
        put(cone('TableTop', .38, .38, .04, (tx, -2.1, .74), IRONK, verts=12), g)
        put(cone('TableSnow', .34, .3, .05, (tx, -2.1, .78), SNOW, verts=12), g)
        for sx in (-1, 1):
            Cm = Mesher(); Cm.box((tx + sx * .6, -2.1, .45), (.38, .38, .04)); Cm.box((tx + sx * .78, -2.1, .7), (.04, .38, .5))
            for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)): Cm.box((tx + sx * .6 + a_ * .16, -2.1 + b_ * .16, .22), (.03, .03, .45))
            Cm.out('Chair', IRONK, g)
    aboard(g, w / 2 - .3, -1.5)
def k_bakery(g, w, d, H, rz, TR, SID, RF, r_):
    bx = -1.9   # a bay window on the left, its own little roof under snow
    put(box('BayBase', (2.3, .7, .75), (bx, -.35, FND + .2), SID), g)
    put(box('BayGlass', (2.1, .62, 1.3), (bx, -.38, FND + 1.25), WLIT), g)
    M = Mesher()
    for xx in (bx - 1.08, bx - .36, bx + .36, bx + 1.08): M.box((xx, -.7, FND + 1.25), (.07, .07, 1.35))
    M.box((bx, -.72, FND + .58), (2.3, .1, .08)); M.box((bx, -.72, FND + 1.92), (2.3, .1, .1))
    M.out('BayFrame', TR, g)
    put(box('BayRoof', (2.5, .95, .1), (bx, -.38, FND + 2.1), RF, rot=(-.35, 0, 0)), g)
    put(box('BayRoofSnow', (2.45, .85, .08), (bx, -.38, FND + 2.18), SNOW, rot=(-.35, 0, 0)), g)
    awning(g, .9, 3.4, FND + 2.55, 0xC77B8A, n=6, depth=.8)
    put(torus('Pretzel', .14, .035, (-.95, -.22, FND + 3.0), mat('Crust', 0x9A5A2E, .7), rot=(math.pi / 2, 0, 0), seg=12, ring=4), g)
    for sx in (-1, 1): put(torus('PretzelLoop', .08, .03, (-.95 + sx * .07, -.22, FND + 3.03), mat('Crust', 0x9A5A2E, .7), rot=(math.pi / 2, 0, 0), seg=10, ring=4), g)
    put(box('BreadCrate', (.6, .4, .35), (2.6, -.9, .18), mat('Crate', 0xA77A4E, .8)), g)
    for k in range(3): put(cone('Loaf', .09, .07, .4, (2.45 + k * .15, -.9, .45), mat('Crust', 0x9A5A2E, .7), verts=8, rot=(math.pi / 2, 0, 0)), g)
def k_post(g, w, d, H, rz, TR, SID, RF, r_):
    M = Mesher()   # white quoins and a cornice on the brick
    for sx in (-1, 1):
        for k in range(int((H - FND) / .45)): M.box((sx * (w / 2 + .02), .2 if k % 2 else .1, FND + .22 + k * .45), (.12, .5 if k % 2 else .3, .38))
    M.box((0, -.08, H - .15), (w + .25, .2, .25)); M.out('Quoins', TR, g)
    put(cone('FlagPole', .05, .03, 6.5, (w / 2 + .8, -2.2, 3.25), mat('Pole', 0xC9CDD2, .3), verts=8), g)
    put(box('Flag', (1.3, .02, .8), (w / 2 + .8 + .67, -2.2, 6.0), mat('FlagGreen', 0x2F5E3E, .7)), g)
    put(box('FlagLeaf', (.36, .025, .36), (w / 2 + 1.47, -2.2, 6.0), mat('FlagMaple', 0xC0392B, .6), rot=(0, math.pi / 4, 0)), g)
    MB = mat('MailBlue', 0x2E4A7A, .6); bx = -w / 2 + 1.0
    put(box('Mailbox', (.5, .5, .65), (bx, -1.7, .78), MB), g)
    put(cone('MailboxTop', .25, .25, .5, (bx, -1.7, 1.1), MB, verts=12, rot=(math.pi / 2, 0, 0)), g)
    for sx in (-1, 1):
        for sy in (-1, 1): put(box('MailboxLeg', (.05, .05, .45), (bx + sx * .2, -1.7 + sy * .2, .22), IRONK), g)
    put(box('MailboxSnow', (.48, .45, .06), (bx, -1.7, 1.37), SNOW), g)
def k_library(g, w, d, H, rz, TR, SID, RF, r_):
    M = Mesher(); stones(M, -w / 2, w / 2, -.03, FND, H, d=.04, rows=int((H - FND) / .34), seed=91)
    for sx in (-1, 1): stones(M, 0, d, sx * (w / 2 + .03), FND, H, d=.04, axis='y', rows=int((H - FND) / .34), seed=95 + sx)
    M.out('Ashlar', mat('Ashlar', 0xA8A39A, .9), g)
    COL = mat('Column', 0xE8E2D4, .7)
    for cx_ in (-2.7, -.9, .9, 2.7): put(cone('Column', .22, .19, 3.6, (cx_, -1.7, FND + .2 + 1.8), COL, verts=12), g)
    put(box('Portico', (6.6, 2.1, .4), (0, -.95, FND + .1), STONE), g)
    for k in range(3): put(box('LibStep', (5.2 - k * .4, .4, (k + 1) * .14), (0, -2.15 - (2 - k) * .38 + .38, (k + 1) * .07), STONE), g)
    put(box('Entablature', (6.8, 2.1, .55), (0, -.95, FND + 4.25), COL), g)
    put(poly('Pediment', [(-3.4, -2.0, FND + 4.52), (3.4, -2.0, FND + 4.52), (0, -2.0, FND + 5.5), (-3.4, 0, FND + 4.52), (3.4, 0, FND + 4.52), (0, 0, FND + 5.5)],
             [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], COL), g)
    put(box('PedimentSnow', (6.9, 2.2, .08), (0, -.95, FND + 4.56), SNOW), g)
    empty('SignText_library', (0, -2.03, FND + 4.25), g)
def k_townhall(g, w, d, H, rz, TR, SID, RF, r_):
    M = Mesher()
    for sx in (-1, 1):
        for k in range(int((H - FND) / .45)): M.box((sx * (w / 2 + .02), .2 if k % 2 else .1, FND + .22 + k * .45), (.12, .5 if k % 2 else .3, .38))
    M.box((0, -.08, FND + 2.95), (w + .2, .18, .2)); M.out('Quoins', TR, g)
    WT = mat('TowerWhite', 0xEFE8DA, .7); ty = 1.7; zt = rz + 2.8
    put(box('Tower', (3.2, 3.2, zt - H + .3), (0, ty, (zt + H - .3) / 2), WT), g)
    put(box('TowerBand', (3.4, 3.4, .2), (0, ty, zt - 2.3), mat('ShopTrim', 0xEFE3C8, .7)), g)
    CF = glow('ClockFace', 0xF6E7C4, 1.4, .4); HD = mat('ClockHands', 0x2A2220, .6)
    for k in range(4):
        ang = k * math.pi / 2; ox, oy = math.sin(ang), -math.cos(ang)
        put(cone('ClockFace', .75, .75, .06, (ox * 1.63, ty + oy * 1.63, zt - 1.2), CF, verts=20, rot=(math.pi / 2, 0, ang)), g)
        put(torus('ClockRim', .75, .05, (ox * 1.66, ty + oy * 1.66, zt - 1.2), IRONK, rot=(math.pi / 2, 0, ang), seg=20, ring=4), g)
        Hm = Mesher()
        Hm.box((ox * 1.7, ty + oy * 1.7, zt - 1.2 + .22), (.05 if oy else .04, .04 if oy else .05, .45))
        Hm.box((ox * 1.7 + (.15 if oy else 0), ty + oy * 1.7 + (0 if oy else .15), zt - 1.2), (.32 if oy else .04, .04 if oy else .32, .05))
        Hm.out('Hands', HD, g)
    put(cone('TowerRoof', 2.55, .05, 2.6, (0, ty, zt + 1.3), mat('Copper', 0x5E8C7A, .6), verts=4, rot=(0, 0, math.pi / 4)), g)
    put(cone('TowerRoofSnow', 2.2, .05, 1.6, (0, ty, zt + .95), SNOW, verts=4, rot=(0, 0, math.pi / 4)), g)
    put(cone('Vane', .03, .03, 1.0, (0, ty, zt + 3.0), IRONK, verts=6), g)
    put(box('VaneArrow', (.7, .03, .12), (0, ty, zt + 3.25), IRONK), g)
    for k in range(3): put(box('HallStep', (4.6 - k * .4, .4, (k + 1) * .13), (0, -1.15 + k * .38, (k + 1) * .065), STONE), g)
    for sx in (-1, 1): put(cone('HallColumn', .18, .16, 2.7, (sx * 1.35, -.45, FND + 1.35), mat('Column', 0xE8E2D4, .7), verts=12), g)
    put(box('HallCanopy', (3.4, 1.0, .25), (0, -.45, FND + 2.82), mat('Column', 0xE8E2D4, .7)), g)
    put(box('HallCanopySnow', (3.3, .95, .07), (0, -.45, FND + 2.98), SNOW), g)
def k_chapel(g, w, d, H, rz, TR, SID, RF, r_):
    WT = mat('Sid%06X' % 0xEDEAE2, 0xEDEAE2, .8); TW = 2.8; ty = -1.2
    put(box('Steeple', (TW, TW, 8.2), (0, ty, 4.1 - .4), WT), g)
    M = Mesher(); lap(M, -TW / 2, TW / 2, ty - TW / 2 - .012, FND, 7.6, holes=[(-.6, .6, 0, FND + 2.6)])
    for sx in (-1, 1): lap(M, ty - TW / 2, ty + TW / 2, sx * (TW / 2 + .012), FND, 7.6, axis='y')
    M.out('SteepleLap', mat('Lap%06X' % 0xEDEAE2, darker(0xEDEAE2, .85), .85), g)
    put(box('ChapelDoor', (1.1, .08, 2.4), (0, ty - TW / 2 - .04, FND + 1.2), mat('Door8E2A26', 0x8E2A26, .7), bevel=.01), g)
    put(cone('DoorArch', .55, .55, .06, (0, ty - TW / 2 - .03, FND + 2.4), AMBER, verts=12, rot=(math.pi / 2, 0, 0)), g)
    for k in range(2): put(box('ChapelStep', (2.2 - k * .4, .45, (k + 1) * .17), (0, ty - TW / 2 - .55 + k * .3, (k + 1) * .085), STONE), g)
    B = Mesher()   # the belfry: four posts, floor and roof
    for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)): B.box((a_ * 1.2, ty + b_ * 1.2, 8.75), (.3, .3, 1.5))
    B.box((0, ty, 7.9), (TW + .2, TW + .2, .2)); B.box((0, ty, 9.55), (TW + .3, TW + .3, .2))
    B.out('Belfry', mat('ShopTrim', 0xEFE3C8, .7), g)
    put(cone('Bell', .45, .2, .7, (0, ty, 8.65), mat('Bronze', 0xA97A3A, .35), verts=12), g)
    put(cone('Spire', 2.1, .04, 5.2, (0, ty, 9.65 + 2.6), RF, verts=4, rot=(0, 0, math.pi / 4)), g)
    put(cone('SpireSnow', 1.9, .5, 1.6, (0, ty, 9.85 + .8), SNOW, verts=4, rot=(0, 0, math.pi / 4)), g)
    put(ico('SpireBall', .14, (0, ty, 15.0), mat('Bronze', 0xA97A3A, .35), sub=1), g)
    G2 = Mesher()   # tall lit windows down both sides, with a round head
    for sx in (-1, 1):
        for wy in np.linspace(2.2, d - 2.0, 4):
            G2.box((sx * (w / 2 + .02), wy, FND + 2.0), (.04, .9, 2.4))
    G2.out('ChapelWindows', AMBER, g)
    for sx in (-1, 1):
        for wy in np.linspace(2.2, d - 2.0, 4):
            put(cone('ChapelArch', .45, .45, .04, (sx * (w / 2 + .02), wy, FND + 3.2), AMBER, verts=12, rot=(0, math.pi / 2, 0)), g)
    put(cone('RoseWindow', .7, .7, .05, (0, -.05, FND + 5.4), AMBER, verts=16, rot=(math.pi / 2, 0, 0)), g)
def k_mill(g, w, d, H, rz, TR, SID, RF, r_):
    M = Mesher(); rows = 8
    stones(M, -w / 2, w / 2, -.035, 0, FND + 2.8, d=.06, rows=rows, seed=71)
    for sx in (-1, 1): stones(M, 0, d, sx * (w / 2 + .035), 0, FND + 2.8, d=.06, axis='y', rows=rows, seed=72 + sx)
    M.out('MillStone', STONE, g)
    WD = mat('WheelWood', 0x5A3A26, .85); cx, cy, cz, R = 1.6, -1.1, .85, 2.0
    for yy in (-.7, -1.5): put(torus('WheelRim', R, .07, (cx, yy, cz), WD, rot=(math.pi / 2, 0, 0), seg=24, ring=4), g)
    put(cone('Axle', .12, .12, 1.6, (cx, -.75, cz), IRONK, verts=8, rot=(math.pi / 2, 0, 0)), g)
    W_ = Mesher()
    for k in range(16):
        a_ = k * TAU_ / 16
        W_.box((cx + (R - .2) * math.cos(a_), cy, cz + (R - .2) * math.sin(a_)), (.45, .95, .06), rot=(0, -a_, 0))
        if k % 2 == 0: W_.box((cx + R / 2 * math.cos(a_), cy, cz + R / 2 * math.sin(a_)), (R, .1, .08), rot=(0, -a_, 0))
    W_.out('WheelPaddles', WD, g)
    iv_, if_ = [], []
    for k in range(10):
        a_ = math.pi + .2 + k * .27; px, pz = cx + R * math.cos(a_), cz + R * math.sin(a_)
        if pz < .1: continue
        icicle(iv_, if_, px, cy + r_.uniform(-.4, .4), pz, .04, r_.uniform(.2, .5))
    if iv_: put(poly('WheelIce', iv_, if_, ICE), g)
    put(box('WheelSnow', (1.4, 1.0, .08), (cx, cy, cz + R + .05), SNOW), g)
def k_boathouse(g, w, d, H, rz, TR, SID, RF, r_):
    BD = mat('BoatDoor', 0x7A2E26, .8); M = Mesher()
    for sx in (-1, 1):
        put(box('BarnDoor', (1.45, .08, 2.6), (sx * .75, -.05, FND + 1.3), BD), g)
        M.box((sx * .75, -.1, FND + 1.3), (1.45, .04, .12)); M.box((sx * .75, -.1, FND + .1), (1.45, .04, .12)); M.box((sx * .75, -.1, FND + 2.5), (1.45, .04, .12))
        M.box((sx * .75, -.1, FND + 1.3), (.1, .04, 2.75), rot=(0, sx * .5, 0))
    M.out('DoorBrace', TR, g)
    put(torus('LifeRing', .32, .08, (w / 2 + .05, 2.0, FND + 1.6), mat('LifeRed', 0xD04A3A, .6), rot=(0, math.pi / 2, 0), seg=16, ring=6), g)
    put(blob('Canoe', [{'co': (w / 2 + .35, 3.4 + k * .5, FND + .9 + .04 * math.sin(k)), 'r': .2, 'size': (1.0, 2.2, .55)} for k in range(7)], mat('CanoeGreen', 0x3E6B4A, .6), res=.04, ratio=.5), g)
    P = Mesher()
    for k in range(9): P.box((0, -.3 - k * .32, FND - .05), (3.0, .28, .08))
    for sx in (-1, 1): P.box((sx * 1.35, -1.7, -.3), (.16, .16, 1.2))
    P.out('BoatDock', mat('DockWood', 0x8A6A4E, .85), g)
KINDS = {'cafe': k_cafe, 'bakery': k_bakery, 'post': k_post, 'library': k_library, 'townhall': k_townhall,
         'chapel': k_chapel, 'mill': k_mill, 'boathouse': k_boathouse}


# ---------------------------------------------------------------- the diner: a stainless streamliner (Christian's reference)
def metal(name, hexcol, rough=.25, metallic=.85):
    m = mat(name, hexcol, rough); b = m.node_tree.nodes.get('Principled BSDF')
    if b: b.inputs['Metallic'].default_value = metallic
    return m
def diner_bld(key, front, f, w, d, seed=1):
    """A 1950s dining car: a rounded stainless body with horizontal fluting on a brick base, a window band all along the
    front and round the ends, a cream fascia with a red neon stripe under a lit canopy, a chrome vestibule with steps and
    rails, newspaper boxes, roof floodlights and a big rooftop sign (a neon maple leaf, then DINER in red neon letter tiles)."""
    g = frame('Bld_' + key, bd); r_ = _r.Random(seed)
    STEEL, CHR = metal('DinerSteel', 0xB9BEC4, .3), metal('Chrome', 0xD8DCE0, .15, .95)
    CREAM, RED = mat('DinerCream', 0xEFE6D2, .55), mat('DinerRed', 0xB33A30, .55)
    BRICK, MORTAR = mat('Brick', 0x8A3E2E, .9), mat('Mortar', 0x6A625A, .95)
    NEON, BLUE = glow('NeonRed', 0xFF4A3A, 3.0, .3), glow('NeonBlue', 0x7FD8FF, 2.2, .3)
    CANLIT = glow('CanopyLight', 0xFFE2B0, 2.4, .3)
    RC, BASE, WIN0, WIN1, FAS1, H = 1.4, .6, 1.3, 2.35, 2.9, 3.15
    def outline(off, n_arc=8):   # the rounded footprint, counter-clockwise seen from above, pushed out by `off`
        pts = []
        for cx, cy, a0 in ((w / 2 - RC, d - RC, 0), (-w / 2 + RC, d - RC, 90), (-w / 2 + RC, RC, 180), (w / 2 - RC, RC, 270)):
            for k in range(n_arc + 1):
                a = math.radians(a0 + 90 * k / n_arc); pts.append((cx + (RC + off) * math.cos(a), cy + (RC + off) * math.sin(a)))
        return pts
    def band(name, off0, z0, off1, z1, m, keep=None, caps=False):
        """The wall between two rings of the outline (faces kept where keep(x, y) of their middle is true)."""
        A, B = outline(off0), outline(off1); n = len(A); v = [(x, y, z0) for x, y in A] + [(x, y, z1) for x, y in B]; fs = []
        for k in range(n):
            k2 = (k + 1) % n; mx, my = (A[k][0] + A[k2][0]) / 2, (A[k][1] + A[k2][1]) / 2
            if keep is None or keep(mx, my): fs.append((k, k2, n + k2, n + k))
        if caps: fs += [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
        if fs: put(poly(name, v, fs, m), g)
    glassy = lambda x, y: y < d - RC + .3   # the window band runs along the front and round both ends, not the back
    # the body: brick base, fluted steel, the window band, the fascia, the roof
    band('DinerCore', -.02, -.4, -.02, H, STEEL, caps=True)
    band('DinerBase', .04, -.4, .04, BASE, MORTAR)
    B = Mesher()   # brick courses round the front and the ends, staggered
    for row in range(8):
        z_ = -.05 + row * .085; pts = outline(.08, n_arc=10); acc = (row % 2) * .12
        for k in range(len(pts)):
            p0, p1 = np.array(pts[k]), np.array(pts[(k + 1) % len(pts)]); L_ = np.linalg.norm(p1 - p0)
            if L_ < .01 or not glassy(*((p0 + p1) / 2)): continue
            ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0]); t = -acc
            while t < L_:
                a_, b_ = max(t, 0), min(t + .24, L_)
                if b_ - a_ > .06:
                    c_ = p0 + (p1 - p0) * ((a_ + b_) / 2 / L_); B.box((c_[0], c_[1], z_), (b_ - a_ - .02, .05, .07), rot=(0, 0, ang))
                t += .25
    B.out('DinerBricks', BRICK, g)
    band('DinerBaseCap', .1, BASE - .02, .1, BASE + .05, CHR)
    for z_ in np.arange(BASE + .12, WIN0 - .02, .09):   # the fluting: proud stainless ribs
        band('DinerFlute', .03, z_, .03, z_ + .035, CHR)
    band('DinerSill', .09, WIN0 - .05, .09, WIN0 + .02, CHR)
    band('DinerGlass', .005, WIN0, .005, WIN1, WLIT, keep=glassy)
    M = Mesher()   # chrome mullions round the band
    pts = outline(.03, n_arc=4)
    for k in range(len(pts)):
        p0, p1 = np.array(pts[k]), np.array(pts[(k + 1) % len(pts)]); L_ = np.linalg.norm(p1 - p0)
        if not glassy(*p0): continue
        for t in np.arange(0, L_, 1.05):
            c_ = p0 + (p1 - p0) * t / max(L_, 1e-6); M.box((c_[0], c_[1], (WIN0 + WIN1) / 2), (.06, .06, WIN1 - WIN0))
    M.box((0, -.03, WIN0 + (WIN1 - WIN0) * .62), (w - 2 * RC, .05, .04))   # the transom bar
    M.out('DinerMullions', CHR, g)
    band('DinerHead', .09, WIN1 - .02, .09, WIN1 + .06, CHR)
    band('DinerFascia', .03, WIN1 + .06, .03, FAS1, CREAM)
    band('DinerStripe', .045, WIN1 + .38, .045, WIN1 + .5, RED)
    band('DinerNeon', .075, WIN1 + .2, .075, WIN1 + .24, NEON, keep=glassy)
    band('DinerCanopy', .55, FAS1, .55, FAS1 + .16, CREAM, caps=True)
    band('DinerCanopyEdge', .57, FAS1 + .02, .57, FAS1 + .14, CHR)
    band('DinerCanopyLights', .42, FAS1 - .015, .5, FAS1 - .015, CANLIT, keep=glassy)
    band('DinerParapet', -.05, H - .02, -.05, H + .28, STEEL)
    band('DinerParapetCap', 0, H + .28, 0, H + .33, CHR)
    put(box('RoofSnow', (w - 2.2, d - 1.0, .14), (0, d / 2, H + .1), SNOW), g)
    put(blob('CanopySnow', [{'co': (x_, -.35, FAS1 + .2), 'r': .12, 'size': (3.0, 1.2, .5)} for x_ in np.linspace(-w / 2 + 1.5, w / 2 - 1.5, 5)], SNOW, res=.04, ratio=.5), g)
    # the vestibule: a chrome box out from the front with a glass door, a little canopy, three steps and rails
    vx, VW, VD = -w * .2, 2.1, 1.25
    put(box('VestBody', (VW, VD, FAS1 + .1), (vx, -VD / 2, (FAS1 + .1) / 2 - .2), STEEL), g)
    F2 = Mesher()
    for z_ in np.arange(BASE + .12, WIN0 - .02, .09):
        F2.box((vx, -VD - .015, z_ + .02), (VW + .02, .03, .035))
        for sx in (-1, 1): F2.box((vx + sx * (VW / 2 + .015), -VD / 2, z_ + .02), (.03, VD, .035))
    for sx in (-1, 1): F2.box((vx + sx * (VW / 2 + .015), -VD / 2, (WIN0 + WIN1) / 2), (.04, VD - .3, WIN1 - WIN0 - .1))
    F2.out('VestFlute', CHR, g)
    for sx in (-1, 1): put(box('VestSideGlass', (.02, VD - .4, WIN1 - WIN0 - .2), (vx + sx * (VW / 2 + .04), -VD / 2, (WIN0 + WIN1) / 2), WLIT), g)
    put(box('VestDoorFrame', (1.15, .06, 2.25), (vx, -VD - .02, BASE + 1.1), RED), g)
    put(box('VestDoorGlass', (.9, .03, 1.75), (vx, -VD - .05, BASE + 1.25), WLIT), g)
    put(box('VestDoorBar', (.5, .05, .04), (vx, -VD - .08, BASE + 1.0), CHR), g)
    put(box('VestCanopy', (VW + .8, VD + .6, .12), (vx, -VD / 2 - .25, FAS1 + .16), CREAM), g)
    put(box('VestCanopyEdge', (VW + .84, .04, .14), (vx, -VD - .57, FAS1 + .16), CHR), g)
    put(box('VestCanopySnow', (VW + .6, VD + .4, .1), (vx, -VD / 2 - .25, FAS1 + .27), SNOW), g)
    ST = Mesher()
    for k in range(3): ST.box((vx, -VD - .2 - k * .32, BASE * (1 - k / 3) / 2), (1.5 + k * .1, .32 + k * .32 * 0, BASE * (1 - k / 3)))
    ST.out('VestSteps', STONE, g)
    R_ = Mesher()   # chrome handrails down both sides of the steps
    for sx in (-1, 1):
        x_ = vx + sx * .78
        for y_, z_ in ((-VD - .1, BASE + .9), (-VD - 1.0, BASE * .33 + .9)): R_.box((x_, y_, z_ - .45), (.04, .04, .9))
        L_ = math.hypot(.9, BASE * .67); R_.box((x_, -VD - .55, BASE * .67 + .9 - .02), (.04, L_ + .05, .04), rot=(math.atan2(BASE * .67, .9), 0, 0))
    R_.out('VestRails', CHR, g)
    lantern(g, vx + VW / 2 + .3, -.03, FAS1 - .55)
    # by the steps: two newspaper boxes and a bin
    for k, (col, x_) in enumerate(((0xB33A30, vx - 1.45), (0x2E5A8E, vx - 2.05))):
        NB = mat('Paper%06X' % col, col, .5)
        put(box('NewsBox', (.45, .4, .7), (x_, -.55, .45), NB, bevel=.02), g)
        put(box('NewsWindow', (.32, .02, .22), (x_, -.76, .62), WLIT), g)
        put(box('NewsLeg', (.35, .3, .1), (x_, -.55, .05), IRONK), g)
        put(box('NewsSnow', (.43, .38, .05), (x_, -.55, .83), SNOW), g)
    put(cone('Bin', .22, .2, .75, (w / 2 - 1.2, -.6, .37), mat('BinGreen', 0x2E4A3E, .7), verts=12), g)
    put(cone('BinSnow', .2, .16, .06, (w / 2 - 1.2, -.6, .77), SNOW, verts=12), g)
    # the rooftop sign (the roadside stand in Christian's reference): a teal raceway on iron legs with DINER in big red
    # neon Bungee letters, each on its own softly lit cream tile that bobs a little up or down, chaser bulbs under the
    # raceway, and a maple leaf for MAPLE at its left end
    sx0, RW, RY, RZ = w * .12, 6.3, d * .35, H + .6
    TEAL, TILE = mat('DinerTeal', 0x2F8A86, .45), glow('DinerTile', 0xF4EBD8, .7, .6)
    L2 = Mesher()
    for x_ in (sx0 - RW / 2 + .5, sx0 + RW / 2 - .5):
        L2.box((x_, RY, H + .3), (.1, .1, .62)); L2.box((x_, RY + .5, H + .3), (.08, .08, .62))
        L2.box((x_, RY + .25, RZ - .03), (.08, .6, .08))
    L2.out('SignLegs', IRONK, g)
    put(box('SignRaceway', (RW, .5, .42), (sx0, RY + .15, RZ + .21), TEAL, bevel=.04), g)
    put(box('SignRacewayCap', (RW + .06, .56, .05), (sx0, RY + .15, RZ + .44), CHR), g)
    put(box('SignRacewayStripe', (RW + .01, .02, .06), (sx0, RY - .105, RZ + .12), CREAM), g)
    BL_ = Mesher()   # chaser bulbs along the raceway's front
    for x_ in np.linspace(sx0 - RW / 2 + .2, sx0 + RW / 2 - .2, 22): BL_.box((x_, RY - .11, RZ + .29), (.06, .04, .06), rot=(0, math.pi / 4, 0))
    BL_.out('SignBulbs', glow('ChaserBulb', 0xFFD48A, 3.0, .3), g)
    TW, TH, GAP = 1.06, 1.22, .1
    for i, (ch, bob, tl) in enumerate(zip('DINER', (.08, -.02, .1, 0, .06), (2.5, -2, 1.5, -3, 2))):
        cx, cz, a = sx0 + (i - 2) * (TW + GAP), RZ + .47 + TH / 2 + bob, math.radians(tl)
        put(box('SignTileBack', (TW + .08, .1, TH + .08), (cx, RY + .06, cz), TEAL, rot=(0, -a, 0), bevel=.03), g)
        put(box('SignTile', (TW, .12, TH), (cx, RY, cz), TILE, rot=(0, -a, 0), bevel=.04), g)
        letters('SignLetter' + ch, ch, 'Bungee-Regular.ttf', 1.0, .07, (cx, RY - .095, cz - .02), NEON, g, width=TW * .72, height=TH * .7, tilt=a)
        put(box('SignTileSnow', (TW - .06, .14, .05), (cx - math.sin(a) * TH / 2, RY + .01, cz + math.cos(a) * TH / 2 + .02), SNOW, rot=(0, -a, 0)), g)
    # MAPLE is a maple leaf: a big red leaf on a pole at the raceway's left end, ringed by a warm neon rim (a larger leaf
    # behind it), with glowing veins and a stem, so the roof reads "maple DINER"
    import bmesh
    HALF = [(0, 1.0), (.1, .82), (.2, .88), (.17, .6), (.27, .66), (.36, .73), (.42, .64), (.63, .73), (.56, .54), (.69, .5),
            (.47, .33), (.53, .27), (.41, .2), (.3, .25), (.1, .12), (.035, .12)]
    LEAF = HALF + [(-a, b) for a, b in HALF[:0:-1]]   # right half down to the stem, then the left half back up
    LS, lt = 2.0, math.radians(10)
    mx_, mz = sx0 - RW / 2 - .75, RZ + 1.55
    def lp(a, b, s=1.0):   # leaf space (centred on its middle) -> the diner's x, z, turned by lt
        a, b = a * LS * s, (b - .5) * LS * s; return (mx_ + a * math.cos(lt) - b * math.sin(lt), mz + a * math.sin(lt) + b * math.cos(lt))
    def leaf_slab(name, s, y0, y1, m):
        pts = [lp(a, b, s) for a, b in LEAF]; n = len(pts)
        v = [(px, y0, pz) for px, pz in pts] + [(px, y1, pz) for px, pz in pts]
        o = poly(name, v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], m)
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
        return put(o, g)
    put(box('MaplePole', (.1, .1, mz - H - .3), (mx_ + .1, RY + .16, (mz - .3 + H) / 2), IRONK), g)
    leaf_slab('MapleRim', 1.07, RY - .02, RY + .06, glow('NeonAmber', 0xFFB84A, 3.0, .3))
    leaf_slab('MapleLeaf', 1.0, RY - .1, RY, glow('MapleLeafRed', 0xD2432C, .9, .5))
    V = Mesher(); base = (0, .1)
    for tip, wv in (((0, .9), .05), ((.56, .66), .04), ((-.56, .66), .04), ((.42, .25), .035), ((-.42, .25), .035), ((0, -.15), .06)):
        (x0, z0), (x1, z1) = lp(*base), lp(*tip); L_ = math.hypot(x1 - x0, z1 - z0)
        V.box(((x0 + x1) / 2, RY - .11, (z0 + z1) / 2), (wv, .025, L_), rot=(0, math.atan2(x1 - x0, z1 - z0), 0))
    for a, b, tip in (((0, .5), (0, .5), (.26, .7)), ((0, .5), (0, .5), (-.26, .7)), ((0, .3), (0, .3), (.3, .42)), ((0, .3), (0, .3), (-.3, .42))):
        (x0, z0), (x1, z1) = lp(*a), lp(*tip); L_ = math.hypot(x1 - x0, z1 - z0)   # side veins off the midrib
        V.box(((x0 + x1) / 2, RY - .11, (z0 + z1) / 2), (.03, .02, L_), rot=(0, math.atan2(x1 - x0, z1 - z0), 0))
    V.out('MapleVeins', glow('MapleVein', 0xFFE2A8, 2.2, .4), g)
    for x_ in (-w / 2 + 1.0, w / 2 - 1.0):   # floodlights on the roof's front corners, aimed at the sign
        put(box('FloodPost', (.06, .06, .5), (x_, .4, H + .55), IRONK), g)
        put(box('FloodHead', (.26, .22, .2), (x_, .38, H + .85), IRONK, rot=(math.radians(-25), 0, 0)), g)
        put(box('FloodLens', (.2, .02, .14), (x_, .27, H + .82), CANLIT, rot=(math.radians(-25), 0, 0)), g)
    put(box('BlueTube', (w - 2 * RC - .4, .04, .04), (0, -.6, FAS1 - .06), BLUE), g)   # a cool tube under the canopy's lip
    put(blob('Drift', [{'co': (sx * (w / 2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    join_children(g, 'Bld_' + key + 'Mesh')
    place(g, front[0], front[1], yaw_to(*f), .12)
    c = front - f * d / 2; LAYOUT['buildings'].append({'key': key, 'x': round(float(c[0]), 3), 'z': round(float(c[1]), 3), 'yaw': round(yaw_to(*f), 4),
                                                       'w': w, 'd': d, 'h': H + .4})
    FOOT.append((key, c, (w / 2, d / 2), (np.array([f[1], -f[0]]), np.array(f))))
    return g

# ---------------------------------------------------------------- where everything stands
def unit(vx, vz): n = math.hypot(vx, vz); return np.array([vx / n, vz / n])
def at(rx, rz, setback): return snap(rx, rz, setback)
SPEC = [   # key, kind, (front, facing), w, d, options
    ('cafe', 'cafe', at(-6, -9, 1.2), 7.0, 6.5, dict(st=1, sh=3.3, roof='front', siding=0x3F6E66, door=0x2E4A3E, wins=[(-2.1, .6, 1.9, 1.6), (2.1, .6, 1.9, 1.6)], sign=(3.2, FND + 3.12))),
    ('bakery', 'bakery', at(-14, -9, 1.2), 7.5, 7.0, dict(st=2, roof='side', siding=0xE9D9C0, trim=0xC77B8A, door=0xB86A7A, wins=[(2.2, .85, .9, 1.3)], dx=.4, sign=(3.4, FND + 2.95))),
    ('post', 'post', at(15.5, -9, 1.2), 8.0, 7.0, dict(st=1, sh=3.5, roof='side', pitch=28, siding=0x8E4A3A, lap_on=False, door=0x2E4A6E, wins=[(-2.6, .7, 1.1, 1.9), (2.6, .7, 1.1, 1.9)], sign=(3.8, FND + 3.05))),
    ('diner', 'diner', at(8, 9, 2.5), 12.0, 7.0, dict(st=1, sh=3.0, roof='flat', siding=0xEDE4D0, lap_on=False, door=0xB33A30, wins=[(-3.6, .85, 3.8, 1.25), (3.6, .85, 3.8, 1.25)])),
    ('library', 'library', at(88, -30, 2.4), 12.0, 9.0, dict(st=2, sh=3.2, roof='side', pitch=24, roofc=0x4A505A, siding=0x9E9A92, lap_on=False, door=0x3E2B23)),
    ('townhall', 'townhall', (np.array([67.0, -33.9]), np.array([0.0, 1.0])), 12.0, 10.0, dict(st=2, sh=3.0, roof='side', pitch=30, roofc=0x4A505A, siding=0x9A4B3C, lap_on=False, door=0x2E4A3E, sign=(3.2, FND + 3.45))),
    ('chapel', 'chapel', (np.array([101.0, -47.6]), np.array([0.0, 1.0])), 8.0, 13.0, dict(st=1, sh=4.4, roof='front', pitch=48, roofc=0x4A505A, siding=0xEDEAE2, door=0x8E2A26, wins=[], side_wins=False)),
    ('mill', 'mill', (np.array([40.4, -64.0]), unit(1, .15)), 7.0, 8.0, dict(st=2, roof='front', pitch=40, siding=0x6B4A32, door=0x5A3A26, dx=-1.8, wins=[(-1.8 + 1.6, .9, .1, .1)][:0])),
    ('boathouse', 'boathouse', (np.array([67.8, 28.0]), np.array([-1.0, 0.0])), 6.5, 8.0, dict(st=1, sh=3.2, roof='front', pitch=40, siding=0x9A3A2E, wins=[], side_wins=True)),
]
HOUSES = [(-8, -22), (-2, -33), (4, -40), (15, -48), (27, -49), (13, -21), (17, -34), (65, -48), (66, -58), (67, -67),
          (97, -15), (60, 1), (76, 10.5), (-8, 9), (24, 9), (46, 5)]
SIDINGS = [0x6E8B74, 0x4F6E8C, 0xB8573E, 0xD8C49A, 0x7A5C8C, 0x8C4A44, 0xE6E0D2, 0x5E7F8F, 0xC98E4E, 0x6F8F5E]
ROOFS = [0x3E2B23, 0x4A505A, 0x5A3A30, 0x3F4A3C]
DOORS = [0x8E2A26, 0x2E5A3E, 0x2E4A6E, 0xC9A23A, 0x5A3A26]
HOUSE_DROP = {7, 10, 11}   # their lots went to Square Street, the town hall's new spot and the inn (indices kept: the rest keep their looks)
for k, (hx, hz) in enumerate(HOUSES):
    if k in HOUSE_DROP: continue
    hr = _r.Random(200 + k); w_, d_ = hr.choice((6.5, 7.0, 7.5, 8.0)), hr.choice((6.0, 6.5, 7.0))
    sid = SIDINGS[k % len(SIDINGS)]
    SPEC.append(('house%02d' % k, None, at(hx, hz, hr.uniform(1.6, 2.6)), w_, d_, dict(
        st=hr.choice((1, 2, 2)), roof=hr.choice(('side', 'side', 'front')), siding=sid, roofc=hr.choice(ROOFS), door=hr.choice(DOORS),
        porch=hr.random() < .45, shutters=hr.choice((None, 0x2E4A3E, 0x3E2B23, 0x8E2A26, 0xEFE3C8)) if sid != 0xE6E0D2 else 0x2E4A3E,
        pitch=hr.choice((34, 38, 42)), seed=300 + k)))
for key, kind, (fr, fa), w_, d_, opt in SPEC:
    bld(key, np.array(fr, float), np.array(fa, float), w_, d_, kind=kind, **opt)
# the shops and the inn keep their own models and scenes (town.gd moves them here); their footprints count too
SHOPS = {'Grocery': (at(42.6, -11, 1.0), 6.0, 5.0), 'Hardware': (at(25.5, -7, .8), 6.0, 5.0),
         'Records': ((np.array([RING_B[0] - 5.9, -19.6]), np.array([1.0, 0.0])), 6.0, 5.0), 'Inn': (at(89.5, -8, 3.8), 12.0, 9.0)}
for k, ((fr, fa), w_, d_) in SHOPS.items():
    LAYOUT['place'][k] = {'x': round(float(fr[0]), 3), 'z': round(float(fr[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
    c = fr - fa * d_ / 2; FOOT.append((k, c, (w_ / 2 + (1.0 if k == 'Hardware' else 0), d_ / 2), (np.array([fa[1], -fa[0]]), np.array(fa))))
    if k == 'Inn':   # the for-sale sign in the inn's front yard, by the walk
        fs = fr + fa * 2.6 + np.array([fa[1], -fa[0]]) * 4.6
        LAYOUT['place']['ForSale'] = {'x': round(float(fs[0]), 3), 'z': round(float(fs[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
LAYOUT['place']['SquareTree'] = {'x': TREE_AT[0], 'z': TREE_AT[1], 'yaw': 0.0, 'y': .6}

# ---------------------------------------------------------------- checks: nothing on a road, in the river or in another building
def corners(c, hs, ax):
    u, v = ax; return [c + u * a * hs[0] + v * b * hs[1] for a in (-1, 1) for b in (-1, 1)]
def sat(A, B):
    for (c, hs, ax) in (A, B):
        for axis in ax:
            pa = [p @ axis for p in corners(*A)]; pb = [p @ axis for p in corners(*B)]
            if max(pa) < min(pb) or max(pb) < min(pa): return False
    return True
BAD = []
for i, (k, c, hs, ax) in enumerate(FOOT):
    pts = [c + ax[0] * a * hs[0] + ax[1] * b * hs[1] for a in np.linspace(-1, 1, 5) for b in np.linspace(-1, 1, 5)]
    for r in ALLR:
        dd = pdist(pts, r.P)[0].min()
        if dd < r.half + 2.55: BAD.append('%s on %s (%.1f m)' % (k, r.name, dd))
    rd = pdist(pts, RIVER)[0].min()
    if rd < RW + 2.0 and k not in ('mill',): BAD.append('%s by the river (%.1f m)' % (k, rd))
    if min(paved_sd(p[0], p[1]) for p in pts) < 0: BAD.append('%s on the square' % k)
    if any(not (TB[0] + 1 < p[0] < TB[1] - 1 and TB[2] + 1 < p[1] < TB[3] - 1) for p in pts): BAD.append('%s outside the town' % k)
    for k2, c2, hs2, ax2 in FOOT[i + 1:]:
        if sat((c, (hs[0] + .4, hs[1] + .4), ax), (c2, hs2, ax2)): BAD.append('%s overlaps %s' % (k, k2))
print('TOWN_LAYOUT', len(FOOT), 'buildings;', ('problems: ' + '; '.join(BAD)) if BAD else 'no overlaps')

# ---------------------------------------------------------------- lamps, trees, the town's walls, and the layout file
def lamp(px, pz, fx, fz):   # lamp.tscn: its head and light reach toward local -Z, so -Z faces the road
    LAYOUT['lamps'].append({'x': round(float(px), 3), 'z': round(float(pz), 3), 'yaw': round(math.atan2(-fx, -fz), 4)})
for r in ROADS:
    side = 1
    for i in range(6, len(r.P) - 3, 15):
        pw = r.P[i] + r.N[i] * side * (r.half + 1.4)   # on a sidewalk, not where another road comes in
        cl = (r.closed and side == r.inner) or walk_ok(pw[0], pw[1]) <= 0 or net_sd(pw[0], pw[1]) < .3
        if not cl:
            p = r.P[i] + r.N[i] * side * (r.half + .6); f = -r.N[i] * side; lamp(p[0], p[1], f[0], f[1])
        side = -side
for (lx, lz) in ((SQ[0] + 3.0, PLAZA[2] + .7), (PLAZA[0] + .7, SQ[1] - 3.0), (PLAZA[1] - .7, SQ[1] - 1.5), (SQ[0], PLAZA[3] - .7)):
    lamp(lx, lz, SQ[0] - lx, SQ[1] - lz)
for ang in (35.0, 215.0):   # the cul-de-sac: two lamps on its outer walk, facing in
    c_, s_ = math.cos(math.radians(ang)), math.sin(math.radians(ang)); rr_ = LOOP_R + LOOP.half + .6
    lamp(LOOP_C[0] + rr_ * c_, LOOP_C[1] + rr_ * s_, -c_, -s_)
def free_at(px, pz, clear=2.0):
    if pdist([(px, pz)], RIVER)[0][0] < RW + 3.2 or lake_q(px, pz) < 1.35 or math.hypot(px - POOL[0], pz - POOL[1]) < POOL[2] + 2.5: return False
    if paved_sd(px, pz) < 2.0: return False
    if px < 21 and abs(pz) < 6.5: return False
    for r in ALLR:
        if pdist([(px, pz)], r.P)[0][0] < r.half + 3.4: return False
    for (k, c, hs, ax) in FOOT:
        q = np.array([px, pz]) - c
        if abs(q @ ax[0]) < hs[0] + clear and abs(q @ ax[1]) < hs[1] + clear + (2.5 if k in ('cafe', 'post', 'townhall', 'library') else 0): return False
    if abs(px - FALL_X) < 12 and -86 < pz < -78: return False   # the cliff face and the falls
    return True
tr_ = _r.Random(11)
for k in range(5200):
    px, pz = tr_.uniform(TB[0] + .5, TB[1] - .5), tr_.uniform(TB[2] + .5, TB[3] - .5)
    edge = min(px - TB[0], TB[1] - px, pz - TB[2], TB[3] - pz)
    on_ridge = pz < -82
    p_keep = .9 if edge < 7 else .5 if on_ridge else .55 if edge < 14 else .06
    if px < -14 and abs(pz) < 18: p_keep = 0   # keep the view up the street from the road clear
    if tr_.random() > p_keep or not free_at(px, pz, 1.6): continue
    if any(math.hypot(px - t['x'], pz - t['z']) < (3.4 if t['kind'] != 'young' else 2.2) for t in LAYOUT['trees']): continue
    kind = 'young' if (edge > 14 and not on_ridge and tr_.random() < .7) else tr_.choice((1, 2, 3, 4))
    LAYOUT['trees'].append({'kind': kind, 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3),
                            's': round(tr_.uniform(.8, 1.25) if kind != 'young' else tr_.uniform(.75, 1.05), 2), 'r': round(tr_.uniform(0, TAU_), 2)})
LAYOUT['trees'].append({'kind': 'young', 'x': LOOP_C[0], 'z': LOOP_C[1], 'y': .2, 's': .7, 'r': 1.3})   # on the cul-de-sac's island
# invisible walls round the town (the terrain past its edge has no collider), open where the road comes in
for (cx_, cz_, sx_, sz_) in ((TB[0] - .5, (TB[2] - 7) / 2, 1, (-7 - TB[2])), (TB[0] - .5, (TB[3] + 15) / 2, 1, TB[3] - 15),
                             (TB[1] + .5, (TB[2] + TB[3]) / 2, 1, TB[3] - TB[2]), ((TB[0] + TB[1]) / 2, TB[2] - .5, TB[1] - TB[0], 1),
                             ((TB[0] + TB[1]) / 2, TB[3] + .5, TB[1] - TB[0], 1)):
    LAYOUT['walls'].append({'x': cx_, 'z': cz_, 'sx': sx_, 'sz': sz_, 'h': 24.0})
LAYOUT['box'] = list(TB)
DATA = os.path.join(OUT, '..', '..', 'data')
if os.path.isdir(DATA):
    with open(os.path.join(DATA, 'town_layout.json'), 'w', encoding='utf8', newline='\n') as fh: json.dump(LAYOUT, fh, indent=1)
print('TOWN_LAYOUT trees', len(LAYOUT['trees']), 'lamps', len(LAYOUT['lamps']))
if '--map' in ARGS:   # a top-down render of the whole town, for checking the plan
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 1400
    cam = bpy.data.objects.new('MapCam', bpy.data.cameras.new('MapCam')); coll().objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 140; cam.data.clip_end = 500
    cam.location = BL(45, -27, 120); cam.rotation_euler = (0, 0, 0)
    def _ancestors(o):
        while o.parent: o = o.parent; yield o
    for o in bpy.data.objects:   # only the town (the street and shops are built round other x offsets)
        if o.type == 'MESH': o.hide_render = not any(p_ in (gr, bd, st) for p_ in [o] + list(_ancestors(o)))
    sc.render.filepath = ARGS[ARGS.index('--map') + 1]; bpy.ops.render.render(write_still=True)
