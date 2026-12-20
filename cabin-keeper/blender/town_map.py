# Maplewood Falls, the whole town (Christian approved the map, 2026-12-06): run by build_town.py after the street, the
# shops and the inn, with its helpers in scope. A waterfall drops off a rocky ridge in the north into a river that winds
# south through town into a frozen lake with docks. The street the road comes in on carries on east as Main Street over
# a stone bridge to the market square (flagstones, gazebo, cocoa stalls, the big pine), with the town hall on its north
# side. Lanes curve off it: Maple Lane loops west through the houses and over a covered bridge, Falls Lane climbs to the
# overlook by the falls and the mill, Church Lane runs east to the chapel, Lake Lane south to the docks and boathouse.
# Every building has an outside only (no rooms): houses, town hall, chapel, mill and boathouse. The coffee
# shop, the bakery, the grocery, the library and the diner are walk-in (cafe_bld, bakery_bld, grocery_bld, library_bld, diner_bld). The post office (post_office.py), hardware store, record shop and the inn for sale keep their own
# models and scenes; this places them.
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

SPK = 5.2   # build_town.py PK: the street's parking lane each side, so its kerb is at 8.4 (back to 3.2 over its last 4 m)
def st_ke(px):   # build_town.py ke: |z| of the street's kerb face, the parking lane narrowing away over its last 4 m
    x_ = np.clip(np.asarray(px, float), -20.0, 20.0); e = np.clip(np.minimum(x_ + 20.0, 20.0 - x_) / 4.0, 0, 1); return 3.2 + SPK * e * e * (3 - 2 * e)
def street_sd(px, pz, out):   # signed distance to the street's band out to `out` past its kerb face (negative inside), x up to 20.2
    return np.maximum(np.asarray(px, float) - 20.2, np.abs(np.asarray(pz, float)) - (st_ke(px) + out))
STREET = Road('Street', 3.2 + SPK, [(-20, 0), (-10, 0), (10, 0), (20, 0)], draw=False)   # build_town.py's Town_street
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
MAPLE = Road('Maple', 3.0, [(4.1, -3.2 - SPK), (4.1, -9), (3.4, -17), (5, -26), (11, -33), (20, -38), (30, -40.5), (40, -41), (46.5, -38.7), (48.6, -31), NW_])
FALLS = Road('Falls', 3.0, [(48.5, -39.8), (51, -47), (54, -55), (56.5, -63), (58, -69)])
CHURCH = Road('Church', 3.0, [(RING_B[1], -17.5), (83, -18.5), (90, -21.5), (96, -27), (100, -33), (101, -37)])
LAKE = Road('Lake', 3.0, [(64, RING_B[3]), (65, -1), (64.5, 4), (LOOP_C[0], LOOP_C[1] - LOOP_R)])
RING = Road('Square', 3.0, rrect(*RING_B, n=12), closed=True)
LOOP = Road('LakeLoop', 3.0, circle(*LOOP_C, LOOP_R, n=40), closed=True)
SHORE = Road('Shore', 3.0, [(64.7, 3.0), (72, 4.5), (80, 7.5), (88, 11), (95, 14)])   # Shore Lane, east off Lake Lane to the ice cream parlour (Christian 2026-12-12: room for the town to grow)
ROADS = [MAIN, MAPLE, FALLS, CHURCH, LAKE, SHORE, RING, LOOP]   # later ones are drawn a hair higher: the loops lie on top at junctions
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
    inst = (Q[:, 0] < 19.6) & (np.abs(Q[:, 1]) < 15.4 + SPK) & ~((Q[:, 0] > -2.4) & (Q[:, 0] < 10.0) & (Q[:, 1] < -5.8 - SPK))   # under the street's own ground boxes and walk (build_town.py Town_street, GROUND_GAP)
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
    return np.minimum.reduce([street_sd(px, pz, .25), bridge_sd(px, pz, MAIN_X, SB_L, 6.0),
                              bridge_sd(px, pz, MAPLE_X, CB_L, 6.0), paved_sd(px, pz) + .05])
def walk_ok(px, pz):   # > 0 where a sidewalk may run: also not round the street, on the square, the cul-de-sac's island or the lake shore
    return np.minimum.reduce([no_kerb(px, pz), street_sd(px, pz, 2.7), paved_sd(px, pz) - .25,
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
FA = np.maximum(SD, -np.maximum(NX_ - 20.0, np.abs(NZ_) - (st_ke(NX_) + .05)))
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
FW = np.maximum.reduce([SD - (NET_WALK + .2), .04 - SD, -walk_ok(NX_, NZ_)])   # from just behind the kerb's face: at .1 the blended
# field (smin) ran wider than true distance at the corners and the walk pulled away from the kerb, showing snow (Christian 2026-12-12)
# where walks from opposite kerbs meet, they now pave through (the snow pockets left there read as holes, Christian
# 2026-12-12); the slab pattern's seam there is kept clean by the rigid UVs below
from mathutils.kdtree import KDTree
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
def stretched(P, U):   # a face's UVs off true scale (2.4 m a tile) by over 25%, or skewed: from its first three corners
    e1, e2 = P[1] - P[0], P[2] - P[0]; d1 = (U[1][0] - U[0][0], U[1][1] - U[0][1]); d2 = (U[2][0] - U[0][0], U[2][1] - U[0][1])
    det = d1[0] * d2[1] - d1[1] * d2[0]
    if abs(det) < 1e-9: return True
    du = (e1 * d2[1] - e2 * d1[1]) / det; dv = (e2 * d1[0] - e1 * d2[0]) / det
    s1, s2 = du.length / 2.4, dv.length / 2.4
    if min(s1, s2) < 1e-6: return True
    return not (.8 < s1 < 1.25 and .8 < s2 < 1.25) or abs(du.normalized().dot(dv.normalized())) > .25
FUV, RIG = {}, []   # each face's UVs; faces whose kerb UVs would stretch or straddle two kerbs
for f_ in me_.polygons:
    vs = [me_.loops[li].vertex_index for li in f_.loop_indices]; rs = {vuv[k][0] for k in vs}
    if len(rs) > 1: RIG.append(f_.index); continue
    uv_ = [vuv[k][1:] for k in vs]; L2 = rlen[rs.pop()] / 2.4; us = [u for u, _ in uv_]
    if max(us) - min(us) > L2 / 2: uv_ = [(u + L2 if u < L2 / 2 else u, v) for u, v in uv_]   # across a closed kerb's seam
    if stretched([me_.vertices[k].co for k in vs], uv_): RIG.append(f_.index); continue
    FUV[f_.index] = uv_
# the rigid faces in touching patches (a bend's inside, a corner, a junction): one kerb point's frame for each whole patch,
# so its slabs keep their size and run on unbroken (a frame per face read as a fan of mismatched triangles)
par = {f: f for f in RIG}
def root(f):
    while par[f] != f: par[f] = par[par[f]]; f = par[f]
    return f
by_v = {}
for f in RIG:
    for k in me_.polygons[f].vertices: by_v.setdefault(k, []).append(f)
for fs in by_v.values():
    for f in fs[1:]: par[root(f)] = root(fs[0])
patches = {}
for f in RIG: patches.setdefault(root(f), []).append(f)
for fs in patches.values():
    tops = [f for f in fs if me_.polygons[f].normal.z > .5] or fs
    A = sum(me_.polygons[f].area for f in tops) or 1.0
    c = sum((me_.polygons[f].center * me_.polygons[f].area for f in tops), Vector()) / A
    ni = kd.find((c.x, -c.y, 0.0))[1]
    for f in fs: FUV[f] = [kerb_uv(ni, me_.vertices[k].co.x, -me_.vertices[k].co.y)[1:] for k in me_.polygons[f].vertices]
for f_ in me_.polygons:
    vs = [me_.loops[li].vertex_index for li in f_.loop_indices]
    # the outer edge's drop (z < 0, extruded from the top's boundary): v runs on down it at true scale, not squashed into 2 cm
    for li, k, (u, v) in zip(f_.loop_indices, vs, FUV[f_.index]): uvl.data[li].uv = (u, v + (me_.vertices[k].co.z < 0) * .21 / 2.4)
put(o, gr)
# Main Street's centre line is drawn with every road's below (lane paint and traffic control); its old dashes' random
# draws stay, so everything placed after keeps its looks
for k in np.arange(3.0, MAIN.S[-1] - 4, 2.9):
    if MAIN.clip['bridge'][0] - 1 < k < MAIN.clip['bridge'][1] + 1: continue
    for t0 in np.arange(0, 1.4, .35): rt.random()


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
# the cul-de-sac's island: a round dry-stone planter inside its kerb, heaped with snow, the old giant maple growing out of it
# (layout maples: Maple_grand). The old flat snow cone ran out over the kerb (Christian 2026-12-12)
IR_ = LOOP_R - LOOP.half - .22   # just inside the kerb's back
isl = Mesher(); ir_ = _r.Random(77)
for row, (z0, h_) in enumerate(((.0, .2), (.2, .18), (.38, .16))):
    nb = 14; off = (row % 2) * .5
    for k in range(nb):
        a0, a1 = (k + off) / nb * TAU_, (k + off + .94) / nb * TAU_; am = (a0 + a1) / 2; rr_ = IR_ - .13 - row * .03
        isl.box((LOOP_C[0] + rr_ * math.cos(am), -(LOOP_C[1] + rr_ * math.sin(am)), z0 + h_ / 2 + ir_.uniform(-.01, .01)),
                (2 * rr_ * math.sin((a1 - a0) / 2), .26, h_ - .015), rot=(0, 0, -am + math.pi / 2))
isl.out('LoopPlanter', STONE, gr)
put(torus('LoopPlanterCap', IR_ - .14, .09, BL(*LOOP_C, .58), STONE2, seg=28, ring=6), gr)   # a rim of capstones, the snow heaped inside it
put(ico('LoopIslandSnow', IR_ - .2, BL(*LOOP_C, .48), SNOW, scale=(1, 1, .3), sub=3), gr)   # a dome heaped inside the rim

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
    y0, y1 = sorted((sy * 3.02, sy * 4.7))   # from the asphalt's edge, its side the kerb (at 3.2 a slot of deck showed between)
    o_ = prism('BridgeWalk', US, y0, y1, lambda u: hump(u) - .05, lambda u: hump(u) + .15, WALKS, g); uvl = o_.data.uv_layers.new(name='UVMap')
    for li, lp in enumerate(o_.data.loops): co = o_.data.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / 2.4, (abs(co.y) - 3.02) / 2.4)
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
    for u in (-SB_L - .25, SB_L + .25):   # end piers where the bridge meets the town's walks: they cover the step from its narrow walk to theirs
        put(box('BridgePier', (.8, 1.4, 1.75), (u, sy * 5.3, .45), STONE2, bevel=.03), g)
        put(box('BridgePierCap', (.95, 1.55, .12), (u, sy * 5.3, 1.38), STONE, bevel=.02), g)
        put(blob('BridgePierSnow', [{'co': (u, sy * 5.3, 1.44), 'r': .12, 'size': (2.6, 4.2, .5)}], SNOW, res=.03, ratio=.5), g)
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
# string lights inside (Christian, 2026-12-12): warm bulbs the colour of the street lamps (lamp.tscn), swagged post to post
# along both walls under the top plate and across the ceiling at every other post; town.gd lights each BridgeLight empty
SB, SW_ = Mesher(), Mesher()
def swag(p0, p1, sag, n):
    p0, p1 = np.array(p0, float), np.array(p1, float); pts = []
    for k in range(13):
        t = k / 12; q = p0 + (p1 - p0) * t; q[2] -= sag * 4 * t * (1 - t); pts.append(q)
    for q0, q1 in zip(pts, pts[1:]):   # the wire: thin segments
        d = q1 - q0; L_ = float(np.linalg.norm(d)); c = (q0 + q1) / 2
        SW_.box(tuple(c), (L_ + .01, .012, .012), rot=(0, -math.atan2(d[2], math.hypot(d[0], d[1])), math.atan2(d[1], d[0])))
    for k in range(n):
        t = (k + .5) / n; q = p0 + (p1 - p0) * t; q[2] -= sag * 4 * t * (1 - t)
        SB.cyl((q[0], q[1], q[2] - .045), .024, .06, n=8); SW_.cyl((q[0], q[1], q[2] - .008), .014, .025, n=6)   # bulb and its socket
posts = list(np.arange(-CB_L, CB_L + .01, 2.6))
for sy in (-1, 1):
    for u0, u1 in zip(posts, posts[1:]): swag((u0, sy * (HW - .3), WH - .3), (u1, sy * (HW - .3), WH - .3), .28, 6)
for u in posts[1:-1:2]: swag((u, -(HW - .3), WH - .3), (u, HW - .3, WH - .3), .55, 14)
SB.out('BridgeBulbs', glow('BridgeBulb', 0xFFCC8C, 3.0, .3), g); SW_.out('BridgeWire', IRONK, g)
for k, u in enumerate((-CB_L / 2, 0.0, CB_L / 2)): empty('BridgeLight_%d' % k, (u, 0, WH - .7), g)
place(g, P_[0], P_[1], road_yaw(T_))

# ---------------------------------------------------------------- the market square
def metal(name, hexcol, rough=.25, metallic=.85):
    m = mat(name, hexcol, rough); b = m.node_tree.nodes.get('Principled BSDF')
    if b: b.inputs['Metallic'].default_value = metallic
    return m
def lathe_(name, prof, m, seg=24, at=(0, 0, 0), flutes=0, fdepth=0.0, rot0=0.0):
    """A turned piece: `prof` (r, z[, fluted]) from the bottom up, revolved round z at `at`; points marked fluted get
    `flutes` shallow channels `fdepth` deep. Capped top and bottom where r > 0."""
    v, f = [], []; n = len(prof)
    for (r, z, *fl) in prof:
        for k in range(seg):
            a = rot0 + k * TAU_ / seg
            rr = r * (1 - fdepth * (.5 - .5 * math.cos(flutes * a))) if (flutes and fl and fl[0]) else r
            v.append((at[0] + rr * math.cos(a), at[1] + rr * math.sin(a), at[2] + z))
    for i in range(n - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            f.append((a, b, b + seg, a + seg))
    if prof[0][0] > 1e-4:
        v.append((at[0], at[1], at[2] + prof[0][1])); c = len(v) - 1
        for k in range(seg): f.append((c, (k + 1) % seg, k))
    if prof[-1][0] > 1e-4:
        v.append((at[0], at[1], at[2] + prof[-1][1])); c = len(v) - 1; o = (n - 1) * seg
        for k in range(seg): f.append((c, o + k, o + (k + 1) % seg))
    ob = poly(name, v, f, m)
    for p_ in ob.data.polygons: p_.use_smooth = True
    return ob

SQ = ((PLAZA[0] + PLAZA[1]) / 2, (PLAZA[2] + PLAZA[3]) / 2)   # (64, -17.5)
# the bandstand (Christian 2026-12-13: the square in the town hall's quality): an octagon on a stone plinth, turned white
# posts with fretwork brackets, a balustrade open to its steps, a frieze with bulbs, a bell-curved shingle roof under a
# little lantern and gilt finial, snow on every ledge. Names keep "Gazebo" (audio.gd's boards, snow_trails' GazeboBase).
g = frame('Gazebo', gr)
GW, GT, GB = mat('GazeboWhite', 0xEFE8DA, .7), mat('GazeboRoof', 0x3E5A4C, .85), mat('GazeboBase', 0x8E8A84, .9)
GOLD_ = metal('HallGold', 0xC9A04A, .3); R8 = 3.0; NB = 8; DZ = .58
def oct_pt(r, k, z=0.0): a = (k + .5) * TAU_ / NB; return (r * math.cos(a), r * math.sin(a), z)
put(lathe_('GazeboPlinth', [(3.22, -.2), (3.22, .36), (3.3, .4), (3.3, .5), (3.18, .52)], GB, seg=NB, rot0=TAU_ / 16), g)   # the old gazebo's 3.3 m: town life's 'square' spot stands 4 m north
put(cone('GazeboDeck', 3.17, 3.17, .06, (0, 0, DZ - .03), mat('CBBoards', 0x7A5234, .85), verts=NB, rot=(0, 0, TAU_ / 16)), g)
SP = Mesher()   # stone stair on the south side
for k in range(3): SP.box((0, -3.55 - k * .32, (DZ - k * .18) / 2 - .05), (1.9 + k * .2, .34, DZ - k * .18 + .1))
SP.out('GazeboStep', STONE, g)
M, BR_, BL_ = Mesher(), Mesher(), Mesher()
for k in range(NB):
    px, py, _ = oct_pt(R8, k)
    put(lathe_('GazeboPost', [(.11, 0), (.11, .5), (.08, .56), (.075, 2.15), (.1, 2.25), (.1, 2.35), (.075, 2.42), (.075, 2.62)], GW, seg=10, at=(px, py, DZ)), g)
    M.box((px, py, DZ + .25), (.2, .2, .5))
    q = oct_pt(R8, k + 1); mx, my = (px + q[0]) / 2, (py + q[1]) / 2; L_ = math.hypot(q[0] - px, q[1] - py); ang = math.atan2(q[1] - py, q[0] - px)
    M.box((mx, my, DZ + 2.68), (L_ + .2, .14, .3), rot=(0, 0, ang))   # the frieze beam
    for t in np.linspace(.08, .92, 9):   # a row of spindles under it
        M.box((px + (q[0] - px) * t, py + (q[1] - py) * t, DZ + 2.42), (.035, .035, .22))
    M.box((mx, my, DZ + 2.3), (L_ - .2, .06, .05), rot=(0, 0, ang))
    for s_ in (-1, 1):   # fretwork brackets either side of each post, under the frieze
        bx, by = px + s_ * .32 * math.cos(ang), py + s_ * .32 * math.sin(ang)
        BR_.box((bx, by, DZ + 2.32), (.36, .04, .05), rot=(0, s_ * .7, ang))
    if not (my < -2 and abs(mx) < 1):   # the balustrade, left open to the steps
        M.box((mx, my, DZ + .95), (L_ - .2, .12, .07), rot=(0, 0, ang)); M.box((mx, my, DZ + .12), (L_ - .2, .1, .06), rot=(0, 0, ang))
        for t in np.linspace(.12, .88, 8):
            BL_.box((px + (q[0] - px) * t, py + (q[1] - py) * t, DZ + .53), (.06, .06, .78))
        put(box('GazeboRailSnow', (L_ - .3, .1, .04), (mx, my, DZ + 1.0), SNOW, rot=(0, 0, ang)), g)
M.out('GazeboFrame', GW, g); BR_.out('GazeboBrackets', GW, g); BL_.out('GazeboBalusters', GW, g)
put(cone('GazeboCeiling', 3.2, 3.2, .05, (0, 0, DZ + 2.85), GW, verts=NB, rot=(0, 0, TAU_ / 16)), g)
roof = [(3.7, 0), (3.55, .12), (3.0, .45), (2.2, .95), (1.3, 1.45), (.6, 1.8), (.38, 1.9)]
put(lathe_('GazeboRoof', roof, GT, seg=NB, at=(0, 0, DZ + 2.83), rot0=TAU_ / 16), g)
put(lathe_('GazeboRoofSnow', [(r_ - .05, z_ + .08) for r_, z_ in roof[1:-1]] + [(.45, 1.92)], SNOW, seg=NB, at=(0, 0, DZ + 2.83), rot0=TAU_ / 16), g)
put(lathe_('GazeboLantern', [(.4, 0), (.4, .08), (.3, .1), (.3, .55), (.42, .6), (.42, .68), (.05, 1.0)], GW, seg=NB, at=(0, 0, DZ + 4.7), rot0=TAU_ / 16), g)
put(cone('GazeboLanternGlow', .27, .27, .42, (0, 0, DZ + 5.03), LANTERN, verts=NB), g)
put(ico('GazeboFinialBall', .09, (0, 0, DZ + 5.78), GOLD_, sub=2), g)
put(cone('GazeboFinial', .025, .004, .55, (0, 0, DZ + 6.1), GOLD_, verts=6), g)
Bk = {}
for k in range(NB):
    a, b = oct_pt(3.12, k), oct_pt(3.12, k + 1)
    for t in np.linspace(.08, .92, 6):
        Bk.setdefault(int(t * 50 + k) % 4, Mesher()).box((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, DZ + 2.5 - .1 * math.sin(math.pi * t)), (.05, .05, .07))
for k, m_ in Bk.items(): m_.out('GazeboBulbs', BULBS[k], g)
place(g, SQ[0], SQ[1], 0, .15)
TREE_AT = (70.6, -21.6)   # the square's big pine (town.tscn SquareTree), in a dressed stone planter
g = frame('Planter', gr)
put(lathe_('PlanterWall', [(1.75, -.1), (1.75, .42), (1.6, .42), (1.6, .2), (0, .2)], STONE, seg=12, rot0=TAU_ / 24), g)
put(lathe_('PlanterCap', [(1.82, .4), (1.84, .5), (1.52, .5), (1.52, .42)], STONE2, seg=12, rot0=TAU_ / 24), g)
put(ico('PlanterSnow', 1.5, (0, 0, .4), SNOW, scale=(1, 1, .14), sub=3), g)
place(g, TREE_AT[0], TREE_AT[1], 0, .15)
def park_bench(parent, w=1.7):
    """A park bench: cast-iron scroll ends, five oak slats (seat at .45, as bench()), a two-slat back, snow on the seat."""
    W = Mesher()
    for sx in (-1, 1):   # each iron end its own mesh: small meshes collide as hulls, and one hull of both ends would roof the seat
        I = Mesher(); x_ = sx * (w / 2 - .12)
        I.box((x_, -.2, .22), (.05, .06, .45), rot=(.12, 0, 0)); I.box((x_, .18, .4), (.05, .06, .82), rot=(-.12, 0, 0))
        I.box((x_, 0, .42), (.05, .5, .05)); I.box((x_, -.05, .64), (.05, .42, .04)); I.box((x_, -.26, .62), (.05, .05, .1))
        put(torus('BenchScroll', .07, .018, (x_, -.24, .55), IRONK, rot=(0, math.pi / 2, 0), seg=12, ring=4), parent)
        I.out('BenchIron', IRONK, parent)
    for k in range(4): W.box((0, -.16 + k * .11, .45), (w, .09, .035))
    for k in range(2): W.box((0, .21 + k * .02, .6 + k * .16), (w, .03, .1), rot=(-.18, 0, 0))
    W.out('Bench', mat('BenchWood', 0x6E4A2E, .8), parent)
    put(blob('BenchSnow', [{'co': (a * w * .3, -.02, .47), 'r': .09, 'size': (2.6, 1.6, .4)} for a in (-1, 0, 1)], SNOW, res=.02, ratio=.5), parent)
for k, (bx, bz) in enumerate(((SQ[0] - 6.4, SQ[1]), (SQ[0] + 6.6, SQ[1] + 2.4), (SQ[0] - 2.0, SQ[1] - 5.6))):
    g = frame('SquareBench', gr); park_bench(g); place(g, bx, bz, yaw_to(SQ[0] - bx, SQ[1] - bz), .15)
def square_lamp(gx, gz):
    """A Victorian lamp post: a fluted iron column on a stepped base, a crossarm with scrolls and two lantern globes."""
    g = frame('SquareLamp', gr)
    put(lathe_('SquareLampPost', [(.2, 0), (.2, .25), (.15, .32), (.13, .6), (.09, .75, True), (.07, 3.0, True), (.1, 3.08), (.06, 3.15), (.06, 3.4)], IRONK, seg=16, flutes=8, fdepth=.15), g)
    for sx in (-1, 1):
        put(box('SquareLampArm', (.5, .04, .04), (sx * .27, 0, 3.32), IRONK), g)
        put(torus('SquareLampScroll', .1, .015, (sx * .2, 0, 3.2), IRONK, rot=(math.pi / 2, 0, 0), seg=12, ring=4), g)
        put(lathe_('SquareLampCap', [(.03, 0), (.2, .05), (.16, .12), (.02, .22)], IRONK, seg=12, at=(sx * .52, 0, 3.62)), g)
        put(ico('SquareLampGlobe', .17, (sx * .52, 0, 3.5), glow('SquareLampGlow', 0xFFD9A0, 2.6, .2), sub=2), g)
        put(cone('SquareLampHolder', .06, .09, .12, (sx * .52, 0, 3.3), IRONK, verts=10), g)
        put(ico('SquareLampSnow', .16, (sx * .52, 0, 3.8), SNOW, scale=(1, 1, .3), sub=1), g)
    put(ico('SquareLampTop', .06, (0, 0, 3.48), GOLD_, sub=1), g)
    place(g, gx, gz, 0, .15)
for lx, lz in ((PLAZA[0] + 1.6, PLAZA[2] + 1.6), (PLAZA[1] - 1.6, PLAZA[2] + 1.6), (PLAZA[0] + 1.6, PLAZA[3] - 1.6), (PLAZA[1] - 1.6, PLAZA[3] - 1.6)):   # inside the rounded corners
    square_lamp(lx, lz)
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
    # ceilings stay their own meshes: audio.gd and npc_prints.gd tell "indoors" by a collider named ...Ceiling overhead
    ms = [o for o in g.children_recursive if o.type == 'MESH' and 'Ceiling' not in o.name]
    bpy.context.view_layer.update()   # join reads world matrices; the town's parent_keep no longer refreshes them
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    if o.parent != g: parent_keep(o, g)
    return o
FND, OV = .35, .35
# A home (docs/superpowers/specs/2026-12-19-town-homes-design.md): the ground floor's front room is hollow, behind clear
# panes and a door on its own hinge. Its size is godot/data/town_homes.gd's too.
HOME_RD, HOME_RH, HOME_T = 3.6, 2.65, .15   # the room's depth, height, wall thickness
def home_ax(w): return w / 2 - 1.4         # the inner door's middle, in the back wall (house 12: 2.6)
def wall_boxes(x0, x1, z0, z1, holes):
    """The rectangles (a, b, za, zb) of the wall x0..x1, z0..z1 left round the holes."""
    xs = sorted({x0, x1} | {v for h in holes for v in h[:2] if x0 < v < x1})
    for a, b in zip(xs, xs[1:]):
        z = z0
        for za, zb in sorted((h[2], h[3]) for h in holes if h[0] < (a + b) / 2 < h[1]):
            if za > z + .001: yield a, b, z, za
            z = max(z, zb)
        if z1 > z + .001: yield a, b, z, z1

def home_shell(g, w, d, H, SID, holes):
    """The house's body with the front room cut out of it: `holes` are the front wall's (a, b, za, zb)."""
    RD, RH, T, AX = HOME_RD, HOME_RH, HOME_T, home_ax(w)
    top = FND + RH
    WALL, FLOOR, CEIL, DARK, PLANK = (mat('HomeWall', 0xD8B98C, .9), mat('HomeFloor', 0x86592F, .7), mat('HomeCeil', 0xE9DCC2, .9),
                                      mat('HomeHall', 0x3A2A1E, .9), mat('HomeSeam', 0x5C3A20, .8))
    S, I, F, C, K, P = (Mesher() for _ in range(6))
    def slab(M, x0, x1, y0, y1, z0, z1): M.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))
    slab(S, -w / 2, w / 2, 0, d, -.8, FND)                      # down past the ground
    slab(S, -w / 2, w / 2, 0, d, top, H)                        # upstairs
    for a, b, za, zb in wall_boxes(-w / 2, w / 2, FND, top, holes):
        slab(S, a, b, 0, T, za, zb)
    for a, b, za, zb in wall_boxes(-w / 2 + T, w / 2 - T, FND, top, holes):
        slab(I, a, b, T, T + .01, za, zb)
    for sx in (-1, 1):
        slab(S, *sorted((sx * w / 2, sx * (w / 2 - T))), T, RD, FND, top)
        slab(I, *sorted((sx * (w / 2 - T), sx * (w / 2 - T - .01))), T, RD, FND, top)
    hall = (AX - .48, AX + .48, FND, FND + 2.05)     # the inner door's way through, and a step of hall behind it
    for a, b, za, zb in wall_boxes(-w / 2, w / 2, FND, top, [hall]):
        slab(S, a, b, RD, RD + 1.1, za, zb)
    slab(S, -w / 2, w / 2, RD + 1.1, d, FND, top)
    for a, b, za, zb in wall_boxes(-w / 2 + T, w / 2 - T, FND, top, [hall]):
        slab(I, a, b, RD - .01, RD, za, zb)
    slab(K, hall[0], hall[1], RD + 1.09, RD + 1.1, FND, FND + 2.05)
    for xx in hall[:2]: slab(K, xx - .005, xx + .005, RD, RD + 1.1, FND, FND + 2.05)
    slab(K, hall[0], hall[1], RD, RD + 1.1, FND + 2.04, FND + 2.05)
    slab(F, -w / 2 + T, w / 2 - T, T, RD + 1.1, FND, FND + .012)
    for k in range(1, int((w - 2 * T) / .26) + 1):
        x_ = -w / 2 + T + k * .26
        slab(P, x_ - .006, x_ + .006, T + .01, RD - .01, FND + .012, FND + .014)
    slab(C, -w / 2 + T, w / 2 - T, T, RD, top - .012, top)
    for a, b in ((-w / 2 + T, hall[0] - .06), (hall[1] + .06, w / 2 - T)):   # skirting along the back and the sides
        slab(P, a, b, RD - .025, RD - .01, FND, FND + .12)
    for sx in (-1, 1):
        slab(P, *sorted((sx * (w / 2 - T - .01), sx * (w / 2 - T - .025))), T, RD, FND, FND + .12)
        xx = AX + sx * .52
        slab(P, xx - .045, xx + .045, RD - .035, RD - .01, FND, FND + 2.1)
    slab(P, AX - .565, AX + .565, RD - .035, RD - .01, FND + 2.05, FND + 2.14)
    for M_, m_, n_ in ((S, SID, 'Core'), (I, WALL, 'HomeWalls'), (F, FLOOR, 'HomeBoards'), (C, CEIL, 'HomeTop'), (K, DARK, 'HomeHallway'), (P, PLANK, 'HomeWood')):
        M_.out(n_, m_, g)

def home_doors(g, dx, DW, DR, GL, TR, AX):
    """The front door and the inner one, each a leaf on a hinge at its left edge (town_home.gd swings them; after the
    house's mesh is joined, so they stay their own)."""
    BRASS = mat('HomeBrass', 0xC9A04A, .35)
    hinge = empty('HomeDoor', (dx - DW / 2, .05, FND), g)
    put(box('HomeLeaf', (DW - .03, .07, 2.12), (dx, .05, FND + 1.065), DR, bevel=.01), hinge)
    M = Mesher()
    wb(M, 'x', dx, .0, FND + 1.65, DW / 3, .02, .45)
    M.out('HomeLeafPane', GL, hinge)
    for zz in (FND + .55, FND + 1.1):
        put(box('HomeLeafRail', (DW - .25, .02, .06), (dx, .01, zz), TR), hinge)
    put(ico('HomeKnob', .035, (dx + DW / 2 - .12, -.01, FND + 1.0), BRASS), hinge)
    IN = mat('HomeInnerDoor', 0x8A5A36, .75)
    inner = empty('HomeInner', (AX - .46, HOME_RD + .02, FND), g)
    put(box('HomeInnerLeaf', (.92, .05, 2.02), (AX, HOME_RD + .02, FND + 1.015), IN, bevel=.01), inner)
    for zz in (FND + .55, FND + 1.45):
        put(box('HomeInnerPanel', (.64, .02, .62), (AX, HOME_RD - .01, zz), IN, bevel=.015), inner)
    put(ico('HomeInnerKnob', .03, (AX + .34, HOME_RD - .025, FND + 1.0), BRASS), inner)
    return hinge

def bld(key, front, f, w, d, st=1, roof='side', siding=0x6E8B74, trim=0xEFE3C8, roofc=0x3E2B23, door=0x8E2A26, porch=False,
        shutters=None, kind=None, sh=2.8, pitch=36, lap_on=True, dx=0.0, wins=None, side_wins=True, sign=None, seed=1, solid_h=None,
        home=False):
    if kind == 'diner': return diner_bld(key, front, f, w, d, seed)
    if kind == 'cafe': return cafe_bld(key, front, f, w, d, seed)
    if kind == 'bakery': return bakery_bld(key, front, f, w, d, seed)
    if kind == 'grocery': return grocery_bld(key, front, f, w, d, seed)
    if kind == 'library': return library_bld(key, front, f, w, d, seed)
    if kind == 'icecream': return icecream_bld(key, front, f, w, d, seed)
    if kind == 'townhall': return townhall_bld(key, front, f, w, d, seed)
    if kind == 'arcade': return arcade_bld(key, front, f, w, d, seed)
    if kind == 'church': return church_bld(key, front, f, w, d, seed)
    r_ = _r.Random(seed)
    g = frame('Bld_' + key, bd)
    SID = mat('Sid%06X' % siding, siding, .8); TR = mat('Trim%06X' % trim, trim, .7); RF = mat('Roof%06X' % roofc, roofc, .85)
    LAPM = mat('Lap%06X' % siding, darker(siding, .8), .85); DR = mat('Door%06X' % door, door, .7)
    H = FND + st * sh; a = math.radians(pitch)
    if not home:
        put(box('Core', (w, d, H + .8), (0, d / 2, (H - .8) / 2), SID), g)   # down past the ground: no gap on a slope
    T, GL, GD, SH, L, ST, WB, CG, BG = (Mesher() for _ in range(9))
    for yy in (-.03, d + .03): stones(ST, -w / 2, w / 2, yy, -.4, FND, d=.06, rows=3, seed=seed)
    for sx in (-1, 1): stones(ST, 0, d, sx * (w / 2 + .03), -.4, FND, axis='y', rows=3, seed=seed + 3 + sx)
    for sx in (-1, 1):
        for yy in (0, d): T.box((sx * (w / 2 - .01), yy, (FND + H) / 2), (.16, .16, H - FND))
    # windows: front (axis x, wall y 0, out -1), sides (axis y, wall x +-w/2), back plain
    holes = {'f': [], 's': []}
    def window(axis, a_, wall, out, zb, ww, wh, lit=None, shut=shutters, box_=False, glass=None):
        lit = False if home else r_.random() < .72 if lit is None else lit
        wb(glass or (GL if lit else GD), axis, a_, wall + out * .015, zb + wh / 2, ww, .04, wh)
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
        if k == 0 and home:   # wide clear panes into the front room
            wx_ = min(2.4, w / 2 - 1.15)   # town_home.gd hangs the curtains by the same rule
            for wx in (-wx_, wx_): window('x', wx, 0, -1, zb, 1.5 if w >= 7.5 else 1.3, 1.3, box_=True, glass=CG)
        elif k == 0 and wins is not None:
            for (wx, wz, ww, wh) in wins: window('x', wx, 0, -1, FND + wz, ww, wh, lit=True, shut=False)
        else:
            n = max(2, int(round((w - 1.2) / 2.3)))
            for wx in np.linspace(-w / 2 + 1.2, w / 2 - 1.2, n):
                if k == 0 and abs(wx - dx) < DW_ / 2 + .75: continue
                window('x', wx, 0, -1, zb, .9, 1.3, box_=(k == 0 and r_.random() < .5), glass=BG if home else None)
        if side_wins:
            bed_ = home and st == 1   # one storey: the bedroom is behind the inner door, and a back side window is its
            for sx in (-1, 1):
                for wy in ((d - 1.3,) if bed_ else np.linspace(1.4, d - 1.4, max(1, int((d - 1.5) / 2.6)))):
                    window('y', wy, sx * w / 2, sx, zb, .9, 1.3, shut=False, glass=BG if bed_ else None)
    # the door, a step, a wreath and a lantern
    if home:
        holes['f'].append((dx - DW_ / 2 - .01, dx + DW_ / 2 + .01, FND, FND + 2.15))
        for sx in (-1, 1): wb(T, 'x', dx + sx * (DW_ / 2 + .06), -.03, FND + 1.1, .1, .08, 2.2)
        wb(T, 'x', dx, -.03, FND + 2.21, DW_ + .22, .08, .12)
        for k_ in range(2): ST.box((dx, -.3 - k_ * .32, FND / 2 - k_ * .1), (DW_ + .6, .32 + k_ * .32, FND - k_ * .2))
        lantern(g, dx + DW_ / 2 + .35, -.02, FND + 1.95)
    elif kind not in ('boathouse',):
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
                       (L, LAPM, 'Lap'), (ST, STONE, 'Stones'), (WB, mat('WinBox', 0x6E4A2E, .8), 'WinBox'),
                       (CG, mat('ClearGlass', 0xCFE3EA, .05), 'HomeGlass'), (BG, mat('BedDark', 0x26303A, .15), 'BedGlass')):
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
    if home: home_shell(g, w, d, H, SID, [(a + .04, b - .04, za + .04, zb - .04) for a, b, za, zb in holes['f']])
    join_children(g, 'Bld_' + key + 'Mesh')
    if home:
        hinge = home_doors(g, dx, DW_, DR, WLIT, TR, home_ax(w))
        if r_.random() < .75: wreath(hinge, dx, -.02, FND + 1.6, r=.17)
    place(g, front[0], front[1], yaw_to(*f), .12)
    c = front - f * d / 2; LAYOUT['buildings'].append({'key': key, 'x': round(float(c[0]), 3), 'z': round(float(c[1]), 3), 'yaw': round(yaw_to(*f), 4),
                                                       'w': w, 'd': d, 'h': round(solid_h or ridge_z, 2), **({'porch': 1.9 if porch else 0.0} if home else {})})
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
KINDS = {'post': k_post,
         'chapel': k_chapel, 'mill': k_mill, 'boathouse': k_boathouse}


# ---------------------------------------------------------------- the diner: a stainless streamliner (Christian's reference)
def diner_inside(g, w, d, outline, band, glassy, nodoor, vx, VD, DOOR, DTOP, RC, BASE, WIN0, WIN1, H, STEEL, CHR, RED, CREAM, TEAL):
    """The diner's inside (Christian, 2026-12-08, from his references; red, white, chrome and black, no mint): a black and
    white checker floor with a red border, white subway tile to the window sills under a red band, cream walls, red check
    valances, three booths with channel-tufted red vinyl backs, piped seats and chrome trim round formica tables on fluted
    chrome pedestals, a counter with ribbed chrome stools, cherry pies in a glass case and under domes, a back bar (griddle
    under a hood, coffee urns, a milkshake mixer), a menu board, a clock and framed pictures, an arched jukebox with amber
    tubes, a gumball machine by the door, and red glass pendant lamps."""
    FL = BASE + .016   # tile tops 9 mm over the black, the black 10 mm over the base's cap: closer, they flickered in town
    RED = mat('DinerBoothRed', 0xA8211C, .4)   # inside: its own red, not the weathered outside paint (DinerRed)
    VINYL, PIPE = mat('DinerVinyl', 0xB8231E, .35), mat('DinerVinylPipe', 0xE9E2D6, .4)
    FORM, BLACK = mat('DinerFormica', 0xF0E8DA, .3), mat('DinerBlack', 0x1C1D20, .5)
    TILE_W, TILE_B = mat('DinerFloorW', 0xEDEAE2, .3), mat('DinerFloorB', 0x1E1F22, .3)
    SUBWAY, GROUT, WALL = mat('DinerSubway', 0xF4F1EA, .25), mat('DinerGrout', 0xBDB8AE, .8), mat('DinerWallIn', 0xF1E8D6, .7)
    BULB, SHADE = glow('DinerBulb', 0xFFE2B0, 2.2, .3), glow('DinerShade', 0xC8281E, .5, .3)
    LETTERC, AMBER = glow('DinerMenuText', 0xF4EBD8, .6, .5), glow('JukeAmber', 0xFF9A2E, .9, .3)
    CRUST, CHERRY = mat('PieCrust', 0xD9A35E, .7), mat('CherryFill', 0x8A0E1C, .3)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None): return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), g)
    def cherry_pie(x, y, z, r=.15):   # a lattice-top cherry pie, its base at z
        cyl('PieCrust', r, .05, (x, y, z + .025), CRUST, verts=18, r2=r * .88)
        cyl('PieFill', r * .84, .024, (x, y, z + .056), CHERRY, verts=18)   # stands proud of the crust, under the lattice
        put(torus('PieRim', r * .86, .016, (x, y, z + .064), CRUST, seg=18, ring=5), g)
        L = Mesher()
        for k in range(-2, 3):
            o_ = k * r * .3; c_ = r * .82 * math.sqrt(max(0, 1 - (o_ / (r * .82)) ** 2))
            L.box((x + o_, y, z + .07), (.014, 2 * c_, .006)); L.box((x, y + o_, z + .075), (2 * c_, .014, .006))
        L.out('PieLattice', CRUST, g)
    # the floor: white tiles on the black, a red border round the edge
    FT, FR = Mesher(), Mesher(); T_ = .3
    for i in range(int(w / T_) + 1):
        for j in range(int(d / T_) + 1):
            x_, y_ = -w / 2 + (i + .5) * T_, (j + .5) * T_
            qx, qy = max(abs(x_) - (w / 2 - RC), 0), max(abs(y_ - d / 2) - (d / 2 - RC), 0)
            inside = math.hypot(qx, qy) + T_ * .75 < RC - .1 and abs(x_) < w / 2 - .25 and .25 < y_ < d - .25
            edge = inside and not (math.hypot(max(abs(x_) - (w / 2 - RC), 0), max(abs(y_ - d / 2) - (d / 2 - RC), 0)) + T_ * 1.75 < RC - .1 and abs(x_) < w / 2 - .55 and .55 < y_ < d - .55)
            if inside and (edge or (i + j) % 2): (FR if edge and (i + j) % 2 else FT).box((x_, y_, FL), (T_ - .004, T_ - .004, .006))
    FT.out('DinerFloorTiles', TILE_W, g); FR.out('DinerFloorBorder', mat('DinerFloorR', 0xB52A22, .3), g)
    FB = Mesher(); fz = BASE + .008   # boxes and corner discs like the ceiling: as one n-gon it came out with holes
    FB.box((0, d / 2, fz), (w - 2 * RC, d - .16, .004))
    for sx in (-1, 1): FB.box((sx * (w / 2 - RC / 2 - .04), d / 2, fz), (RC - .08, d - 2 * RC, .004))
    FB.out('DinerFloorBlack', TILE_B, g)
    for sx in (-1, 1):
        for cy_ in (RC, d - RC): cyl('DinerFloorCorner', RC - .08, .004, (sx * (w / 2 - RC), cy_, fz), TILE_B, verts=24)
    # walls: white subway tile with grout courses to the sill, a red tile band, cream above, a cream ceiling with chrome strips
    band('DinerInWain', -.08, BASE, -.08, WIN0 - .12, SUBWAY, keep=nodoor)
    for z_ in np.arange(BASE + .1, WIN0 - .14, .1): band('DinerGrout', -.085, z_, -.085, z_ + .006, GROUT, keep=nodoor)
    band('DinerInBand', -.09, WIN0 - .12, -.09, WIN0, RED, keep=nodoor)
    band('DinerInBase', -.1, BASE, -.1, BASE + .1, BLACK, keep=nodoor)
    win = lambda x, y: glassy(x, y) and nodoor(x, y)
    band('DinerInLedge', -.2, WIN0, .005, WIN0, CHR, keep=win)
    band('DinerInSoffit', -.08, WIN1, .005, WIN1, WALL, keep=win)
    band('DinerInBack', -.08, WIN0, -.08, WIN1, WALL, keep=lambda x, y: not glassy(x, y))
    band('DinerInHead', -.08, WIN1, -.08, DTOP, WALL, keep=nodoor)
    band('DinerInTop', -.08, DTOP, -.08, H - .15, WALL)
    CE = Mesher(); cz = H - .16   # the ceiling as boxes and corner discs: one big n-gon came out of the export with holes
    CE.box((0, d / 2, cz), (w - 2 * RC, d - .16, .02))
    for sx in (-1, 1): CE.box((sx * (w / 2 - RC / 2 - .04), d / 2, cz), (RC - .08, d - 2 * RC, .02))
    CE.out('DinerCeiling', WALL, g)
    for sx in (-1, 1):
        for cy_ in (RC, d - RC): cyl('DinerCeilingCorner', RC - .08, .02, (sx * (w / 2 - RC), cy_, cz), WALL, verts=24)
    band('DinerCrown', -.1, H - .26, -.1, H - .2, CHR)
    for sy in (2.2, 4.8): put(box('CeilingStrip', (w - 3.2, .06, .02), (0, sy, H - .18), CHR), g)
    # red check valances along the window tops (stripes of red and white across)
    band('Valance', -.13, WIN1 - .24, -.13, WIN1 - .02, RED, keep=win)
    band('ValanceCheck', -.135, WIN1 - .24, -.135, WIN1 - .02, PIPE, keep=lambda x, y: win(x, y) and int(math.floor((x + y) * 6)) % 2 == 0)
    band('ValanceRod', -.15, WIN1 - .02, -.15, WIN1, CHR, keep=win)
    J = Mesher()
    for sx in (-1, 1): J.box((vx + sx * DOOR, .025, (BASE + DTOP) / 2), (.03, .12, DTOP - BASE))
    J.box((vx, .025, DTOP), (2 * DOOR, .12, .03))
    J.out('DinerJambs', CHR, g)
    # booths: two benches with channel-tufted backs face a formica table on a fluted chrome pedestal
    for bx in (-.75, 1.3, 3.35):
        for sx in (-1, 1):
            cx = bx + sx * .7; y0, y1 = .16, 1.4; L = y1 - y0; ym = (y0 + y1) / 2
            put(box('BoothBase', (.5, L, .3), (cx, ym, BASE + .15), RED), g)
            put(box('BoothKick', (.46, L - .02, .06), (cx - sx * .02, ym, BASE + .03), CHR), g)
            put(box('BoothTrim', (.52, L + .01, .03), (cx, ym, BASE + .3), CHR), g)
            for k_ in range(2): put(box('BoothSeat', (.5, L / 2 - .01, .11), (cx, y0 + L / 4 + k_ * L / 2, BASE + .375), VINYL, bevel=.045), g)
            cyl('BoothSeatRoll', .055, L, (cx - sx * .23, ym, BASE + .37), VINYL, verts=10, rot=(math.pi / 2, 0, 0))
            put(box('BoothBack', (.1, L, .62), (cx + sx * .23, ym, BASE + .74), RED), g)
            for yy in np.linspace(y0 + .055, y1 - .055, 12):   # the channels: one vinyl roll per pleat
                cyl('BoothPleat', .052, .56, (cx + sx * .19, yy, BASE + .74), VINYL, verts=12)
            cyl('BoothTopRoll', .075, L, (cx + sx * .22, ym, BASE + 1.07), VINYL, verts=12, rot=(math.pi / 2, 0, 0))
            put(box('BoothBackTrim', (.03, L + .01, .03), (cx + sx * .3, ym, BASE + 1.0), CHR), g)
        put(box('BoothTable', (.66, 1.06, .035), (bx, .74, BASE + .765), FORM, bevel=.012), g)
        put(box('BoothTableBand', (.68, 1.08, .04), (bx, .74, BASE + .73), CHR), g)
        for k_, (rz, hz) in enumerate(((.035, .5), (.045, .06), (.055, .04))): cyl('BoothLeg', rz, hz, (bx, .9, BASE + .45 + k_ * .25), CHR, verts=12)
        cyl('BoothBell', .07, .2, (bx, .9, BASE + .1), CHR, verts=16, r2=.24)
        cyl('BoothFoot', .25, .02, (bx, .9, BASE + .02), CHR, verts=16)
        # on the table: a napkin dispenser, salt and pepper, ketchup and mustard, menus, a mug
        put(box('Napkins', (.11, .07, .12), (bx, .3, BASE + .845), CHR, bevel=.012), g)
        put(box('NapkinPaper', (.09, .075, .05), (bx, .3, BASE + .89), PIPE), g)
        for k_, (sxx, top) in enumerate(((-.07, PIPE), (-.03, BLACK))):
            cyl('Shaker', .016, .06, (bx + sxx + .16, .32, BASE + .815), GLASS, verts=8); cyl('ShakerCap', .017, .02, (bx + sxx + .16, .32, BASE + .855), CHR, verts=8)
            cyl('ShakerSalt', .013, .035, (bx + sxx + .16, .32, BASE + .805), top, verts=8)
        cyl('Ketchup', .028, .16, (bx - .14, .33, BASE + .865), mat('Ketchup', 0xC0241C, .3), verts=10, r2=.022)
        cyl('Mustard', .028, .16, (bx - .2, .33, BASE + .865), mat('Mustard', 0xE2B22A, .3), verts=10, r2=.022)
        for k_, mx in enumerate((-.14, .14)): put(box('BoothMenu', (.22, .3, .008), (bx + mx, .98, BASE + .787), mat('MenuCard', 0xC8281E, .5), rot=(0, 0, (k_ - .5) * .3)), g)
        cyl('BoothMug', .04, .09, (bx + .2, .58, BASE + .828), mat('MugWhite', 0xF2EEE6, .4), verts=12, r2=.036)
    # the counter: a stainless front in panels with a red stripe, a rounded right end, formica top, ribbed chrome stools
    CX0, CX1, CY0, CY1, CHt = -3.7, 4.1, 4.3, 4.95, BASE + 1.05
    CB = Mesher(); CB.box(((CX0 + CX1) / 2, (CY0 + CY1) / 2, (BASE + CHt - .05) / 2), (CX1 - CX0, CY1 - CY0, CHt - BASE - .05)); CB.out('Counter', STEEL, g)
    cyl('CounterEnd', (CY1 - CY0) / 2, CHt - BASE - .05, (CX1, (CY0 + CY1) / 2, (BASE + CHt - .05) / 2), STEEL, verts=20)
    cyl('CounterEndTop', (CY1 - CY0) / 2 + .1, .045, (CX1, (CY0 + CY1) / 2 - .05, CHt - .02), FORM, verts=20)
    PS = Mesher()
    for x_ in np.arange(CX0 + .5, CX1, .6): PS.box((x_, CY0 - .006, (BASE + CHt) / 2), (.02, .012, CHt - BASE - .25))
    PS.out('CounterSeams', CHR, g)
    put(box('CounterKick', (CX1 - CX0, .05, .14), ((CX0 + CX1) / 2, CY0 - .02, BASE + .07), BLACK), g)
    put(box('CounterStripe', (CX1 - CX0, .02, .1), ((CX0 + CX1) / 2, CY0 - .012, CHt - .2), RED), g)
    put(box('CounterTop', (CX1 - CX0, CY1 - CY0 + .2, .045), ((CX0 + CX1) / 2, (CY0 + CY1) / 2 - .05, CHt - .02), FORM), g)
    put(box('CounterEdge', (CX1 - CX0, .03, .055), ((CX0 + CX1) / 2, CY0 - .155, CHt - .02), CHR), g)
    put(box('CounterFoot', (CX1 - CX0, .04, .04), ((CX0 + CX1) / 2, CY0 - .08, BASE + .22), CHR), g)
    for x_ in np.linspace(CX0 + .55, CX1 - .35, 10):   # stools: a rolled red cushion on a ribbed chrome skirt, a fluted post, a bell foot
        y_ = 3.9
        cyl('StoolFoot', .2, .03, (x_, y_, BASE + .015), CHR, verts=16)
        cyl('StoolBell', .05, .14, (x_, y_, BASE + .1), CHR, verts=14, r2=.16)
        cyl('StoolPost', .035, .45, (x_, y_, BASE + .4), CHR, verts=10)
        for k_ in range(3): cyl('StoolRib', .19 - k_ * .015, .025, (x_, y_, BASE + .67 - k_ * .035), CHR, verts=18)
        cyl('StoolSeat', .2, .08, (x_, y_, BASE + .74), VINYL, verts=18)
        put(torus('StoolRoll', .19, .035, (x_, y_, BASE + .74), VINYL, seg=18, ring=6), g)
        put(torus('StoolRing', .2, .012, (x_, y_, BASE + .7), CHR, seg=18, ring=4), g)
    # on the counter: a register, cherry pies under domes, sugar pourers, napkins, a coffee mug or two
    cash_register(g, CX0 + .45, CY0 + .3, CHt)
    for px in (2.0, 2.9):
        cyl('PieStand', .2, .02, (px, CY0 + .3, CHt + .1), CHR, verts=18)
        cyl('PieStandFoot', .05, .09, (px, CY0 + .3, CHt + .045), CHR, verts=12, r2=.07)
        cherry_pie(px, CY0 + .3, CHt + .11)
        put(ico('PieDome', .22, (px, CY0 + .3, CHt + .11), GLASS, scale=(1, 1, 1.05), sub=2), g)
        put(ico('PieDomeKnob', .025, (px, CY0 + .3, CHt + .345), CHR, sub=1), g)
    for px in (-1.6, .4, 3.7):
        cyl('Sugar', .035, .1, (px, CY0 + .1, CHt + .05), GLASS, verts=10); cyl('SugarFill', .03, .06, (px, CY0 + .1, CHt + .03), PIPE, verts=10)
        cyl('SugarTop', .03, .04, (px, CY0 + .1, CHt + .12), CHR, verts=10, r2=.012)
        put(box('CounterNapkins', (.1, .07, .11), (px + .15, CY0 + .1, CHt + .055), CHR, bevel=.012), g)
    for px in (-.6, 1.2): cyl('CounterMug', .04, .09, (px, CY0 + .2, CHt + .045), mat('MugWhite', 0xF2EEE6, .4), verts=12, r2=.036)
    # behind the counter: the back bar, the griddle under a hood, urns, a mixer, a glass pie case, the menu board
    BY = d - .45
    put(box('BackBar', (8.6, .65, .92), (.4, BY, BASE + .46), STEEL), g)
    DR = Mesher()
    for x_ in np.arange(-3.6, 4.6, .7): DR.box((x_, BY - .33, BASE + .55), (.6, .01, .55)); DR.box((x_, BY - .345, BASE + .7), (.18, .02, .025))
    DR.out('BackBarDoors', CHR, g)
    put(box('BackBarTop', (8.7, .7, .04), (.4, BY, BASE + .94), FORM), g)
    for k_, ux in enumerate((-.6, .05)):
        cyl('Urn', .16, .5, (ux, BY + .05, BASE + 1.21), CHR, verts=16)
        for zz in (BASE + 1.0, BASE + 1.44): put(torus('UrnBand', .162, .01, (ux, BY + .05, zz), BLACK, seg=16, ring=4), g)
        cyl('UrnGauge', .02, .3, (ux + .12, BY - .08, BASE + 1.2), GLASS, verts=6)
        cyl('UrnCap', .16, .1, (ux, BY + .05, BASE + 1.51), CHR, verts=16, r2=.06)
        put(ico('UrnKnob', .03, (ux, BY + .05, BASE + 1.58), BLACK, sub=1), g)
        put(box('UrnTap', (.04, .08, .04), (ux, BY - .14, BASE + 1.06), BLACK), g)
    put(box('Mixer', (.2, .18, .42), (.75, BY + .05, BASE + 1.17), RED, bevel=.03), g)
    cyl('MixerCup', .05, .2, (.75, BY - .07, BASE + 1.06), CHR, verts=12, r2=.06)
    for k_, mx in enumerate((1.05, 1.25, 1.45)): cyl('GlassStack', .04, .12, (mx, BY, BASE + 1.02), GLASS, verts=10, r2=.03)
    PC = (3.3, BY - .02, BASE + .96)   # a glass pie case on the back bar: chrome frame, two shelves of cherry pies
    put(box('PieCaseBase', (1.3, .58, .06), (PC[0], PC[1], PC[2] + .03), CHR), g)
    put(box('PieCaseGlass', (1.26, .54, .7), (PC[0], PC[1], PC[2] + .41), GLASS), g)
    PF = Mesher()
    for sx in (-1, 1):
        for sy in (-1, 1): PF.box((PC[0] + sx * .63, PC[1] + sy * .27, PC[2] + .41), (.03, .03, .7))
    PF.box((PC[0], PC[1], PC[2] + .77), (1.3, .58, .03)); PF.box((PC[0], PC[1], PC[2] + .38), (1.24, .52, .015))
    PF.out('PieCaseFrame', CHR, g)
    for k_, (z_, xs) in enumerate(((PC[2] + .06, (-.38, .02, .42)), (PC[2] + .39, (-.25, .25)))):
        for xx in xs: cherry_pie(PC[0] + xx, PC[1], z_, r=.13)
    MB = (1.4, d - .1, BASE + 1.8)
    put(box('MenuBoard', (3.4, .04, .95), MB, BLACK, bevel=.01), g)
    put(box('MenuFrame', (3.5, .03, 1.05), (MB[0], MB[1] + .02, MB[2]), CHR), g)
    letters('MenuTitle', 'MAPLE DINER', 'Bungee-Regular.ttf', 1.0, .01, (MB[0], MB[1] - .03, MB[2] + .3), mat('MenuRed', 0xE0382C, .4), g, width=2.4, height=.2)
    for k_, line in enumerate(('PANCAKES  2.50', 'CHERRY PIE  1.75', 'COFFEE  .50')):
        letters('MenuLine', line, 'Bungee-Regular.ttf', 1.0, .008, (MB[0], MB[1] - .03, MB[2] + .03 - k_ * .2), LETTERC, g, width=1.9 if k_ == 1 else 1.6, height=.12)
    # a clock over the hood's end and framed pictures on the back wall
    cx_, cz_ = -4.2, BASE + 2.0
    cyl('Clock', .26, .05, (cx_, d - .11, cz_), CHR, verts=24, rot=(math.pi / 2, 0, 0))
    cyl('ClockFace', .22, .02, (cx_, d - .14, cz_), PIPE, verts=24, rot=(math.pi / 2, 0, 0))
    put(torus('ClockNeon', .24, .012, (cx_, d - .15, cz_), glow('ClockNeonRed', 0xFF3A2A, 2.0, .3), rot=(math.pi / 2, 0, 0), seg=24, ring=4), g)
    put(box('ClockHour', (.02, .01, .12), (cx_ + .03, d - .155, cz_ + .03), BLACK, rot=(0, math.radians(30), 0)), g)
    put(box('ClockMin', (.015, .01, .17), (cx_ - .05, d - .155, cz_ + .05), BLACK, rot=(0, math.radians(-60), 0)), g)
    for k_, (fx, fz, fw, fh, cols) in enumerate(((3.8, BASE + 1.95, .55, .45, (0x3E6FA8, 0xE9DFC8, 0xC8281E)), (-4.4, BASE + 1.25, .5, .38, (0xD98A2E, 0x2E4A6E, 0xF4EBD8)))):
        put(box('PicFrame', (fw, .03, fh), (fx, d - .1, fz), BLACK), g)
        put(box('PicMat', (fw - .06, .01, fh - .06), (fx, d - .118, fz), mat('PicMat', 0xF2EBDD, .7)), g)
        put(box('PicSky', (fw - .14, .01, (fh - .14) * .55), (fx, d - .126, fz + (fh - .14) * .22), mat('Pic%06X' % cols[0], cols[0], .7)), g)
        put(box('PicGround', (fw - .14, .01, (fh - .14) * .45), (fx, d - .126, fz - (fh - .14) * .27), mat('Pic%06X' % cols[1], cols[1], .7)), g)
        put(box('PicCar', ((fw - .14) * .4, .012, (fh - .14) * .2), (fx, d - .13, fz - (fh - .14) * .08), mat('Pic%06X' % cols[2], cols[2], .5), bevel=.01), g)
    # an arched jukebox at the left end: red cabinet, chrome grille, a selector window, amber tubes up the sides and round the arch
    jx, jy, JW, JD = -w / 2 + .42, 2.9, .78, .48
    put(box('JukeBody', (JD, JW, 1.0), (jx, jy, BASE + .58), RED, bevel=.03), g)
    cyl('JukeArch', JW / 2, JD, (jx, jy, BASE + 1.08), RED, verts=20, rot=(0, math.pi / 2, 0))
    put(box('JukeBase', (JD + .04, JW + .04, .08), (jx, jy, BASE + .04), CHR), g)
    for sy in (-1, 1): put(box('JukeTube', (.06, .08, .9), (jx + JD / 2 - .01, jy + sy * (JW / 2 - .02), BASE + .58), AMBER), g)
    put(torus('JukeArchTube', JW / 2 - .02, .035, (jx + JD / 2 - .01, jy, BASE + 1.08), AMBER, rot=(0, math.pi / 2, 0), seg=24, ring=5), g)
    put(box('JukeArchGlass', (.02, JW * .65, .3), (jx + JD / 2 + .005, jy, BASE + 1.18), glow('JukeWindow', 0xFFD98A, 1.0, .3)), g)
    put(box('JukeSelector', (.03, JW * .55, .16), (jx + JD / 2, jy, BASE + .93), CHR), g)
    for k_ in range(2): put(box('JukeCards', (.01, JW * .22, .1), (jx + JD / 2 + .02, jy + (k_ - .5) * JW * .26, BASE + .93), PIPE), g)
    put(box('JukeGrille', (.02, JW * .5, .4), (jx + JD / 2, jy, BASE + .5), CHR), g)
    GR = Mesher()
    for k_ in range(7): GR.box((jx + JD / 2 + .015, jy, BASE + .33 + k_ * .055), (.01, JW * .46, .012))
    GR.out('JukeGrilleBars', BLACK, g)
    cyl('JukeButton', .045, .02, (jx + JD / 2 + .015, jy, BASE + .72), glow('JukeRed', 0xFF3A2A, 1.5, .3), verts=12, rot=(0, math.pi / 2, 0))
    # red glass pendant lamps over the counter and the booths
    for (lx, ly) in [(x_, 4.6) for x_ in np.linspace(-3.0, 3.6, 5)] + [(bx, .9) for bx in (-.75, 1.3, 3.35)]:
        put(box('PendantRod', (.012, .012, .12), (lx, ly, H - .15 - .06), BLACK), g)   # hung short: the room is only 2.4 m
        cyl('PendantCanopy', .05, .02, (lx, ly, H - .16), CHR, verts=12)
        cyl('PendantShade', .05, .17, (lx, ly, H - .15 - .2), SHADE, verts=16, r2=.18)
        put(torus('PendantRim', .18, .01, (lx, ly, H - .15 - .285), CHR, seg=16, ring=4), g)
        put(ico('PendantBulb', .05, (lx, ly, H - .15 - .26), BULB, sub=1), g)
def diner_life(g, w, d, vx, BASE, WIN1, H, STEEL, CHR):
    """What makes the diner lived in (Christian: "add some life and soul, it's really empty"): a flat-top griddle range with
    breakfast on, a ticket rail and a coffee maker behind the counter, plates, cups and a newspaper left about, a milkshake,
    a gumball machine on a pedestal, tin signs, Christmas string lights along the windows, a wreath, a little tree, a
    poinsettia, a pie-of-the-day board, a coat rack with a scarf and hat, and a mat by the door."""
    RED, RED2 = mat('DinerBoothRed', 0xA8211C, .4), mat('DinerSignRed', 0xB8281E, .5)
    BLACK, CREAMP = mat('DinerBlack', 0x1C1D20, .5), mat('DinerSignCream', 0xF2E8D2, .5)
    PLATE, GLASS = mat('DinerPlate', 0xF4F1EA, .25), mat('ClearGlass', 0xCFE3EA, .05)
    CRUST, CHERRY = mat('PieCrust', 0xD9A35E, .7), mat('CherryFill', 0x8A0E1C, .3)
    PANCAKE, PATTY, EGGW, YOLK = mat('Pancake', 0xC98A3E, .6), mat('Patty', 0x4A2A1A, .7), mat('EggWhite', 0xF6F2E8, .4), mat('Yolk', 0xF2B21E, .3)
    COFFEE, BUN, FRY = mat('CoffeeBrew', 0x2A160C, .15), mat('Bun', 0xC98A44, .6), mat('Fries', 0xE8B84A, .6)
    PINE, PINED = mat('GarlandNeedle0', 0x2F5D3A, .9), mat('GarlandNeedle2', 0x24492E, .9)
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None): return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), g)
    def plate(x, y, z, r=.11): cyl('Plate', r, .012, (x, y, z + .006), PLATE, verts=18, r2=r * .8); return z + .012
    def cup(x, y, z):   # a diner mug on a saucer, coffee in it
        cyl('Saucer', .07, .01, (x, y, z + .005), PLATE, verts=16, r2=.05)
        cyl('Cup', .042, .075, (x, y, z + .048), PLATE, verts=14, r2=.036)
        cyl('CupCoffee', .038, .004, (x, y, z + .08), COFFEE, verts=14)
        put(torus('CupHandle', .022, .007, (x + .045, y, z + .05), PLATE, rot=(math.pi / 2, 0, 0), seg=10, ring=4), g)
    BY, CY0, CHt = d - .45, 4.3, BASE + 1.05
    # ---- the griddle range, where the old flat griddle was: stainless body, knobs, an oven door, breakfast on the plate
    gx, gw, fy = -2.4, 1.8, BY - .36
    put(box('RangeBody', (gw, .72, .94), (gx, BY - .02, BASE + .47), STEEL), g)
    put(box('RangeKnobPanel', (gw, .02, .12), (gx, fy, BASE + .86), BLACK), g)
    for k in range(6): cyl('RangeKnob', .03, .035, (gx - .7 + k * .28, fy - .025, BASE + .86), CHR, verts=10, rot=(math.pi / 2, 0, 0))
    put(box('RangeDoor', (gw - .3, .02, .5), (gx, fy, BASE + .42), STEEL), g)
    put(box('RangeWindow', (gw - .8, .01, .22), (gx, fy - .012, BASE + .48), mat('OvenGlass', 0x2A2420, .1)), g)
    put(box('RangeHandle', (gw - .5, .04, .03), (gx, fy - .05, BASE + .73), CHR), g)
    for sx in (-1, 1): put(box('RangeHandlePost', (.03, .05, .03), (gx + sx * (gw / 2 - .28), fy - .025, BASE + .73), CHR), g)
    put(box('RangeToe', (gw, .03, .08), (gx, fy, BASE + .04), BLACK), g)
    put(box('GriddlePlate', (gw - .1, .6, .03), (gx, BY - .02, BASE + .955), mat('GriddleSteel', 0x2C2C2E, .45)), g)
    put(box('GriddleTrough', (gw - .1, .05, .04), (gx, fy + .02, BASE + .95), CHR), g)
    put(box('GriddleSplash', (gw, .04, .3), (gx, BY + .3, BASE + 1.1), CHR), g)
    for sx in (-1, 1): put(box('GriddleSide', (.03, .64, .12), (gx + sx * gw / 2, BY - .02, BASE + 1.01), CHR), g)
    gz = BASE + .97
    for k in range(3): cyl('Pancake', .065, .014, (gx - .55, BY - .05, gz + .007 + k * .015), PANCAKE, verts=14)
    put(box('Butter', (.03, .03, .015), (gx - .55, BY - .05, gz + .052), mat('Butter', 0xF6E08A, .4)), g)
    for k in range(2): cyl('Patty', .055, .022, (gx - .1 + k * .17, BY - .1, gz + .011), PATTY, verts=12)
    for k in range(3): put(box('Bacon', (.2, .03, .006), (gx + .4, BY - .14 + k * .045, gz + .003), mat('Bacon', 0x8E3A22, .5), rot=(0, 0, .1 * k)), g)
    cyl('Egg', .055, .005, (gx + .45, BY + .08, gz + .003), EGGW, verts=12); put(ico('EggYolk', .02, (gx + .45, BY + .08, gz + .01), YOLK, scale=(1, 1, .6), sub=1), g)
    put(box('SpatulaBlade', (.09, .1, .004), (gx + .15, BY + .12, gz + .004), CHR, rot=(0, 0, .5)), g)
    put(box('SpatulaHandle', (.025, .2, .02), (gx + .21, BY + .25, gz + .02), BLACK, rot=(math.radians(10), 0, .5)), g)
    # the hood over it, with filter panels, a heat lamp strip and a ticket rail of orders
    put(box('Hood', (2.0, .75, .4), (gx, BY + .02, H - .36), CHR), g)
    FM = Mesher()
    for k in range(5): FM.box((gx - .8 + k * .4, BY + .02, H - .565), (.36, .6, .01))
    FM.out('HoodFilters', mat('HoodFilter', 0x8A8E92, .5), g)
    put(box('HeatLamp', (1.6, .05, .03), (gx, BY - .3, H - .57), glow('HeatLamp', 0xFF7A3A, 1.6, .4)), g)
    put(box('TicketRail', (1.9, .03, .03), (gx, BY - .36, H - .62), CHR), g)
    tr = _r.Random(8)
    for k in range(6):
        tx = gx - .8 + k * .3 + tr.uniform(-.04, .04)
        put(box('Ticket', (.09, .004, .15), (tx, BY - .38, H - .7), mat('Ticket', 0xF6F0DC, .8), rot=(0, tr.uniform(-.08, .08), 0)), g)
        TL = Mesher()
        for l in range(4): TL.box((tx, BY - .383, H - .66 - l * .025), (.06 - .01 * (l % 2), .002, .006))
        TL.out('TicketLines', mat('TicketInk', 0x3A4A7A, .8), g)
    # the coffee maker: two pots on warmers, a third brewing
    cx = 2.1
    put(box('BrewerBody', (.5, .34, .5), (cx, BY + .1, BASE + 1.21), BLACK, bevel=.02), g)
    put(box('BrewerFace', (.5, .02, .12), (cx, BY - .08, BASE + 1.4), CHR), g)
    put(box('BrewerBase', (.5, .4, .04), (cx, BY - .02, BASE + .98), CHR), g)
    for k, (px, hc) in enumerate(((cx - .13, 0x2A2A2A), (cx + .13, 0xE0701E))):   # regular (black handle) and decaf (orange)
        cyl('Warmer', .07, .01, (px, BY - .1, BASE + 1.005), BLACK, verts=14)
        put(ico('PotGlass', .075, (px, BY - .1, BASE + 1.09), GLASS, scale=(1, 1, .95), sub=2), g)
        cyl('PotCoffee', .07, .07, (px, BY - .1, BASE + 1.05), COFFEE, verts=14)
        cyl('PotCollar', .05, .04, (px, BY - .1, BASE + 1.175), mat('Pot%06X' % hc, hc, .4), verts=12)
        put(box('PotHandle', (.02, .025, .11), (px, BY - .19, BASE + 1.1), mat('Pot%06X' % hc, hc, .4)), g)
    # ---- on the counter: a slice of cherry pie with a fork, mugs on saucers, a newspaper, a stack of menus
    z = plate(-1.0, CY0 + .18, CHt)
    WD = [(0, 0), (.09, -.035), (.09, .035)]
    pv = [(-1.0 - .04 + a, CY0 + .18 + b, z) for a, b in WD] + [(-1.0 - .04 + a, CY0 + .18 + b, z + .045) for a, b in WD]
    put(poly('PieSlice', pv, [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], CRUST), g)
    put(box('PieSliceFill', (.07, .055, .03), (-1.0 + .005, CY0 + .18, z + .022), CHERRY), g)
    put(box('Fork', (.15, .012, .004), (-1.0 + .01, CY0 + .09, CHt + .004), CHR, rot=(0, 0, .2)), g)
    for x_ in (-2.6, .1, 2.6): cup(x_, CY0 + .2, CHt)
    put(box('Newspaper', (.3, .38, .012), (1.55, CY0 + .3, CHt + .006), mat('Newsprint', 0xE4DED0, .9), rot=(0, 0, .25)), g)
    NP = Mesher()
    for l in range(7): NP.box((1.55 - .02 * l * .25, CY0 + .2 + l * .035, CHt + .013), (.24, .012, .002), (0, 0, .25))
    NP.out('NewsprintLines', mat('NewsInk', 0x4A4A4A, .9), g)
    put(box('MenuStack', (.24, .32, .04), (-3.0, CY0 + .3, CHt + .02), RED2, rot=(0, 0, -.1)), g)
    # ---- the booths: a milkshake with a straw and a cherry, pancakes, a burger and fries
    bys = .74
    tz = BASE + .785
    mx = -.75 + .12
    cyl('ShakeGlass', .045, .2, (mx, bys - .25, tz + .1), GLASS, verts=14, r2=.03)
    cyl('Shake', .04, .16, (mx, bys - .25, tz + .085), mat('ShakePink', 0xF2B8C8, .4), verts=14, r2=.027)
    put(ico('ShakeCream', .045, (mx, bys - .25, tz + .2), EGGW, scale=(1, 1, .7), sub=2), g)
    put(ico('ShakeCherry', .016, (mx, bys - .25, tz + .245), mat('ShakeCherry', 0xC0101E, .2), sub=1), g)
    put(box('ShakeStraw', (.008, .008, .2), (mx + .02, bys - .25, tz + .24), RED2, rot=(0, math.radians(15), 0)), g)
    cup(-.75 - .18, bys + .2, tz)
    z = plate(1.3 - .14, bys + .05, tz)
    for k in range(3): cyl('Pancake', .07, .014, (1.3 - .14, bys + .05, z + .007 + k * .015), PANCAKE, verts=14)
    cyl('Syrup', .028, .14, (1.3 + .1, bys - .25, tz + .07), mat('Syrup', 0x7A3A12, .2), verts=10, r2=.02)
    z = plate(3.35 + .12, bys + .1, tz)
    cyl('BunLow', .05, .02, (3.35 + .12, bys + .1, z + .01), BUN, verts=12)
    cyl('BurgerPatty', .052, .02, (3.35 + .12, bys + .1, z + .03), PATTY, verts=12)
    put(ico('BunTop', .052, (3.35 + .12, bys + .1, z + .045), BUN, scale=(1, 1, .55), sub=2), g)
    FR = Mesher(); fr = _r.Random(4)
    for k in range(12): FR.box((3.35 + .12 + fr.uniform(.03, .09), bys + .1 + fr.uniform(-.06, .06), z + .008 + k * .002), (.07, .012, .012), (0, 0, fr.uniform(0, 3)))
    FR.out('Fries', FRY, g)
    cup(3.35 - .18, bys + .3, tz)
    # ---- the gumball machine: a red pedestal with chrome rings, the coin works, a globe full of gumballs, a red cap
    gx, gy = vx - 1.15, .55
    cyl('GumFoot', .17, .03, (gx, gy, BASE + .015), CHR, verts=18)
    cyl('GumFootRed', .14, .06, (gx, gy, BASE + .06), RED, verts=18, r2=.1)
    cyl('GumStem', .05, .5, (gx, gy, BASE + .34), RED, verts=14)
    for zz in (BASE + .14, BASE + .58): put(torus('GumRing', .055, .012, (gx, gy, zz), CHR, seg=14, ring=4), g)
    cyl('GumBody', .1, .16, (gx, gy, BASE + .67), RED, verts=16, r2=.13)
    put(box('GumPlate', (.12, .01, .12), (gx, gy - .115, BASE + .68), CHR, bevel=.005), g)
    cyl('GumCrank', .035, .02, (gx, gy - .125, BASE + .7), CHR, verts=12, rot=(math.pi / 2, 0, 0))
    put(box('GumCrankBar', (.09, .015, .018), (gx, gy - .135, BASE + .7), CHR), g)
    put(box('GumChute', (.06, .04, .04), (gx, gy - .12, BASE + .625), CHR), g)
    cyl('GumCollar', .135, .02, (gx, gy, BASE + .76), CHR, verts=18)
    put(ico('GumGlobe', .16, (gx, gy, BASE + .92), GLASS, sub=3), g)
    gr = _r.Random(3); cols = [mat('Gum%06X' % c, c, .25) for c in (0xE2382C, 0x2F7FD0, 0xF2C230, 0x3FAF5A, 0xF2F2F2, 0xE86AA8)]
    for i_ in range(-3, 4):
        for j_ in range(-3, 4):
            for k_ in range(0, 6):
                p_ = np.array((i_ * .042 + (k_ % 2) * .021, j_ * .042 + (k_ % 2) * .021, k_ * .036))
                q = p_ + np.array((0, 0, -.12))
                if np.linalg.norm(q) < .135 and k_ <= 4:
                    put(ico('Gumball', .019, (gx + p_[0], gy + p_[1], BASE + .8 + p_[2]), cols[gr.randrange(len(cols))], sub=1), g)
    cyl('GumCap', .1, .06, (gx, gy, BASE + 1.09), RED, verts=16, r2=.06)
    put(ico('GumKnob', .03, (gx, gy, BASE + 1.13), CHR, sub=1), g)
    # ---- tin signs over the front windows (facing in), a wreath, string lights
    for x_, txt, bg, fg in ((-.6, 'HOT COFFEE', RED2, CREAMP), (1.6, 'CHERRY PIE', CREAMP, RED2), (3.8, 'EAT HERE', BLACK, CREAMP)):
        put(box('TinSign', (1.0, .02, .3), (x_, .12, WIN1 + .3), bg, bevel=.008), g)
        put(box('TinRim', (1.04, .015, .34), (x_, .105, WIN1 + .3), CHR), g)
        letters('TinText', txt, 'Bungee-Regular.ttf', 1.0, .006, (x_, .135, WIN1 + .3), fg, g, width=.82, height=.17, turn=math.pi)
    wx, wz = -.9, BASE + 1.95
    put(torus('Wreath', .2, .06, (wx, d - .13, wz), PINE, rot=(math.pi / 2, 0, 0), seg=20, ring=8), g)
    wr = _r.Random(5)
    for k in range(18):
        a = k / 18 * math.tau
        put(ico('WreathTuft', .045, (wx + .2 * math.cos(a), d - .17, wz + .2 * math.sin(a)), PINED, sub=1, scale=(1.3, .6, 1.0)), g)
        if k % 3 == 0: put(ico('WreathBerry', .016, (wx + .21 * math.cos(a + .2), d - .21, wz + .21 * math.sin(a + .2)), mat('Berry', 0xB8322E, .5), sub=1), g)
    for sx in (-1, 1): put(ico('WreathBowLoop', .045, (wx + sx * .05, d - .2, wz - .2), RED2, scale=(1.2, .5, .8), sub=1), g)
    put(box('WreathBowTail', (.03, .01, .12), (wx, d - .2, wz - .28), RED2), g)
    SL = Mesher(); bulbs = [glow('XmasBulb%d' % k, c, 2.0, .3) for k, c in enumerate((0xFF3A2A, 0x3AD05A, 0xFFB43A, 0x3A8AFF))]
    BM = [Mesher() for _ in bulbs]; k_ = 0
    for a_, b_ in ((-5.4, vx - .65), (vx + .65, 5.4)):
        n_ = int((b_ - a_) / .3)
        for i in range(n_):
            t0, t1 = i / n_, (i + 1) / n_
            x0, x1 = a_ + (b_ - a_) * t0, a_ + (b_ - a_) * t1
            sag = lambda t: -.08 * math.sin(math.pi * ((t * n_) % 4) / 4)
            z0, z1 = WIN1 + .1 + sag(t0), WIN1 + .1 + sag(t1)
            SL.box(((x0 + x1) / 2, .2, (z0 + z1) / 2), (x1 - x0, .006, .006), (0, -math.atan2(z1 - z0, x1 - x0), 0))
            BM[k_ % 4].box((x0, .2, z0 - .03), (.025, .025, .04)); k_ += 1
    SL.out('StringWire', mat('LightWire', 0x1E3A22, .6), g)
    for M_, b in zip(BM, bulbs): M_.out('StringBulbs', b, g)
    # ---- the right end: a little Christmas tree, a pie-of-the-day board; a poinsettia on the counter's end
    tx, ty = 5.15, 3.3
    cyl('TreeSkirt', .45, .02, (tx, ty, BASE + .02), RED, verts=20)
    cyl('TreeTrunk', .05, .2, (tx, ty, BASE + .1), mat('TreeTrunk', 0x5A3A26, .8), verts=8)
    for k, (r_, z_) in enumerate(((.42, .45), (.34, .75), (.25, 1.02), (.15, 1.25))):
        cyl('TreeTier', r_, .4, (tx, ty, BASE + z_), PINE if k % 2 == 0 else PINED, verts=10, r2=.02)
    tr2 = _r.Random(9)
    for k in range(26):
        h_ = tr2.uniform(.3, 1.3); r_ = max(.05, .42 * (1.45 - h_) / 1.15) * .92; a = tr2.uniform(0, math.tau)
        put(ico('TreeBulb', .022, (tx + r_ * math.cos(a), ty + r_ * math.sin(a), BASE + h_), bulbs[k % 4], sub=1), g)
    put(ico('TreeStar', .06, (tx, ty, BASE + 1.5), glow('TreeStar', 0xFFD24A, 2.5, .3), scale=(1, .4, 1), sub=1), g)
    for k, (ox, oy, c) in enumerate(((.2, -.3, 0xC8281E), (-.25, -.28, 0x2F5D9E), (.05, -.38, 0xE9DFC8))):
        put(box('Present', (.16, .16, .14), (tx + ox, ty + oy, BASE + .08), mat('Present%06X' % c, c, .6), rot=(0, 0, k)), g)
        put(box('PresentRibbon', (.17, .03, .15), (tx + ox, ty + oy, BASE + .081), mat('Ribbon', 0xD9B04A, .4), rot=(0, 0, k)), g)
    ex, ey = 5.2, 1.9   # the A-frame chalkboard
    for sy in (-1, 1):
        put(box('BoardFrame', (.05, .55, .85), (ex + sy * .1, ey, BASE + .42), mat('BoardWood', 0x6E4A2E, .7), rot=(0, sy * .12, 0)), g)
    put(box('BoardFace', (.012, .47, .72), (ex - .132, ey, BASE + .45), BLACK, rot=(0, -.12, 0)), g)
    for k, (txt, hh, zz, m_) in enumerate((('PIE OF', .07, .66, CREAMP), ('THE DAY', .07, .57, CREAMP), ('CHERRY', .09, .42, mat('ChalkRed', 0xE0584A, .8)), ('1.75', .08, .28, CREAMP))):
        letters('BoardText', txt, 'Bungee-Regular.ttf', 1.0, .004, (ex - .142 - (zz - .45) * .12, ey, BASE + zz), m_, g, width=.36, height=hh, turn=-math.pi / 2)
    px_, py_ = 4.1, CY0 + .32
    cyl('PoinsettiaPot', .08, .12, (px_, py_, CHt + .06), mat('PotFoil', 0xB8281E, .3), verts=12, r2=.1)
    pr = _r.Random(2)
    for k in range(14):
        a = k / 14 * math.tau + pr.uniform(-.2, .2); L_ = .12 if k % 2 else .09
        put(box('PoinsettiaLeaf', (L_, .045, .008), (px_ + math.cos(a) * L_ * .55, py_ + math.sin(a) * L_ * .55, CHt + .15 + (k % 2) * .015), mat('Poinsettia', 0xC8141E, .5), rot=(.2, 0, a)), g)
    for k in range(5): put(ico('PoinsettiaHeart', .012, (px_ + pr.uniform(-.02, .02), py_ + pr.uniform(-.02, .02), CHt + .17), YOLK, sub=1), g)
    # ---- by the door: a coat rack with a scarf and a hat, a mat
    rx, ry = -4.5, .5
    cyl('RackFoot', .18, .03, (rx, ry, BASE + .015), BLACK, verts=12)
    cyl('RackPole', .025, 1.75, (rx, ry, BASE + .88), mat('BoardWood', 0x6E4A2E, .7), verts=8)
    for k in range(4):
        a = k * math.pi / 2
        put(box('RackHook', (.16, .02, .02), (rx + .07 * math.cos(a), ry + .07 * math.sin(a), BASE + 1.62), CHR, rot=(0, -.4, a)), g)
    put(box('Scarf', (.07, .02, .55), (rx + .11, ry, BASE + 1.38), mat('ScarfRed', 0xB0262A, .8), rot=(0, .15, 0), bevel=.01), g)
    for k in range(4): put(box('ScarfStripe', (.072, .022, .03), (rx + .11 + .006 * k, ry, BASE + 1.2 + k * .1), CREAMP, rot=(0, .15, 0)), g)
    cyl('HatBrim', .13, .015, (rx - .05, ry - .06, BASE + 1.72), mat('HatGrey', 0x4A4A52, .8), verts=14, rot=(.25, 0, 0))
    cyl('HatCrown', .085, .11, (rx - .05, ry - .045, BASE + 1.78), mat('HatGrey', 0x4A4A52, .8), verts=14, rot=(.25, 0, 0), r2=.075)
    put(box('DoorMat', (1.0, .6, .012), (vx, .45, BASE + .022), mat('Mat', 0x2A2A2C, .95), bevel=.01), g)
    put(box('DoorMatRed', (.9, .5, .013), (vx, .45, BASE + .026), RED, bevel=.01), g)

def diner_bld(key, front, f, w, d, seed=1):
    """A 1950s dining car: a rounded stainless body with horizontal fluting on a brick base, a window band all along the
    front and round the ends, a cream fascia with a red neon stripe under a lit canopy, a chrome vestibule with steps and
    rails, newspaper boxes, roof floodlights and a big rooftop sign (a neon maple leaf, then DINER in red neon letter tiles)."""
    g = empty('DinerBody', (0, 0, 0)); r_ = _r.Random(seed)   # walk-in: its own model, Town_diner (shop_diner.tscn)
    STEEL, CHR = metal('DinerSteel', 0xB9BEC4, .3), metal('Chrome', 0xD8DCE0, .15, .95)
    CREAM, RED = mat('DinerCream', 0xEFE6D2, .55), mat('DinerRed', 0xB33A30, .55)
    BRICK, MORTAR = mat('Brick', 0x8A3E2E, .9), mat('Mortar', 0x6A625A, .95)
    NEON, BLUE = glow('NeonRed', 0xFF4A3A, 3.0, .3), glow('NeonBlue', 0x7FD8FF, 2.2, .3)
    CANLIT = glow('CanopyLight', 0xFFE2B0, 2.4, .3)
    RC, BASE, WIN0, WIN1, FAS1, H = 1.4, .6, 1.3, 2.35, 2.9, 3.15
    def outline(off, n_arc=8, step=None):   # the rounded footprint, counter-clockwise seen from above, pushed out by `off`
        pts = []
        for cx, cy, a0 in ((w / 2 - RC, d - RC, 0), (-w / 2 + RC, d - RC, 90), (-w / 2 + RC, RC, 180), (w / 2 - RC, RC, 270)):
            for k in range(n_arc + 1):
                a = math.radians(a0 + 90 * k / n_arc); pts.append((cx + (RC + off) * math.cos(a), cy + (RC + off) * math.sin(a)))
        if step:   # cut the straight runs into `step` pieces, so a doorway can be left out of a band
            q = []
            for k in range(len(pts)):
                p0, p1 = pts[k], pts[(k + 1) % len(pts)]; L_ = math.hypot(p1[0] - p0[0], p1[1] - p0[1]); q.append(p0)
                if L_ > .5:
                    m_ = round(L_ / step); q += [(p0[0] + (p1[0] - p0[0]) * i / m_, p0[1] + (p1[1] - p0[1]) * i / m_) for i in range(1, m_)]
            pts = q
        return pts
    def band(name, off0, z0, off1, z1, m, keep=None, caps=False):
        """The wall between two rings of the outline (faces kept where keep(x, y) of their middle is true)."""
        A, B = outline(off0, step=.1), outline(off1, step=.1); n = len(A); v = [(x, y, z0) for x, y in A] + [(x, y, z1) for x, y in B]; fs = []
        for k in range(n):
            k2 = (k + 1) % n; mx, my = (A[k][0] + A[k2][0]) / 2, (A[k][1] + A[k2][1]) / 2
            if keep is None or keep(mx, my): fs.append((k, k2, n + k2, n + k))
        if caps: fs += [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
        if fs: put(poly(name, v, fs, m), g)
    glassy = lambda x, y: y < d - RC + .3   # the window band runs along the front and round both ends, not the back
    vx, VW, VD, DOOR, DTOP = -w * .2, 2.1, 1.25, .5, BASE + 2.1   # the vestibule and its doorway (half width, top)
    nodoor = lambda x, y: not (y < .5 and abs(x - vx) < DOOR)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    # the body: brick base, fluted steel, the window band (real glass), the fascia, the roof; open where the doorway is
    band('DinerCore', -.02, -.4, -.02, BASE, STEEL, caps=True)
    band('DinerCoreLow', -.02, BASE, -.02, WIN0, STEEL, keep=nodoor)
    band('DinerCoreBack', -.02, WIN0, -.02, WIN1, STEEL, keep=lambda x, y: not glassy(x, y))
    band('DinerCoreHead', -.02, WIN1, -.02, DTOP, STEEL, keep=nodoor)
    band('DinerCoreTop', -.02, DTOP, -.02, H, STEEL)
    rp = outline(-.02, step=.1); put(poly('DinerRoof', [(x, y, H) for x, y in rp], [tuple(range(len(rp)))], STEEL), g)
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
    band('DinerBaseCap', .1, BASE - .02, .1, BASE + .05, CHR, keep=nodoor)
    for z_ in np.arange(BASE + .12, WIN0 - .02, .09):   # the fluting: proud stainless ribs
        band('DinerFlute', .03, z_, .03, z_ + .035, CHR, keep=nodoor)
    band('DinerSill', .09, WIN0 - .05, .09, WIN0 + .02, CHR, keep=nodoor)
    band('DinerGlass', .005, WIN0, .005, WIN1, GLASS, keep=lambda x, y: glassy(x, y) and nodoor(x, y))
    M = Mesher()   # chrome mullions round the band
    pts = outline(.03, n_arc=4)
    for k in range(len(pts)):
        p0, p1 = np.array(pts[k]), np.array(pts[(k + 1) % len(pts)]); L_ = np.linalg.norm(p1 - p0)
        if not glassy(*p0): continue
        for t in np.arange(0, L_, 1.05):
            c_ = p0 + (p1 - p0) * t / max(L_, 1e-6)
            if not (c_[1] < .3 and abs(c_[0] - vx) < DOOR + .1):
                M.box((c_[0], c_[1], (WIN0 + WIN1) / 2), (.06, .06, WIN1 - WIN0))
    for sx in (-1, 1): M.box((vx + sx * DOOR, -.03, (WIN0 + WIN1) / 2), (.06, .06, WIN1 - WIN0))   # mullions either side of the doorway
    for a_, b_ in ((-w / 2 + RC, vx - DOOR), (vx + DOOR, w / 2 - RC)):   # the transom bar
        M.box(((a_ + b_) / 2, -.03, WIN0 + (WIN1 - WIN0) * .62), (b_ - a_, .05, .04))
    M.out('DinerMullions', CHR, g)
    band('DinerHead', .09, WIN1 - .02, .09, WIN1 + .06, CHR, keep=nodoor)
    band('DinerFascia', .03, WIN1 + .06, .03, DTOP, CREAM, keep=nodoor)
    band('DinerFasciaTop', .03, DTOP, .03, FAS1, CREAM)
    band('DinerStripe', .045, WIN1 + .38, .045, WIN1 + .5, RED)
    band('DinerNeon', .075, WIN1 + .2, .075, WIN1 + .24, NEON, keep=lambda x, y: glassy(x, y) and nodoor(x, y))
    band('DinerCanopy', .55, FAS1, .55, FAS1 + .16, CREAM)   # a ring: filled caps made a second ceiling inside at FAS1
    band('DinerCanopyTop', -.02, FAS1 + .16, .55, FAS1 + .16, CREAM)
    band('DinerCanopyUnder', -.02, FAS1, .55, FAS1, CREAM)
    band('DinerCanopyEdge', .57, FAS1 + .02, .57, FAS1 + .14, CHR)
    band('DinerCanopyLights', .42, FAS1 - .015, .5, FAS1 - .015, CANLIT, keep=glassy)
    band('DinerParapet', -.05, H - .02, -.05, H + .28, STEEL)
    band('DinerParapetCap', 0, H + .28, 0, H + .33, CHR)
    put(box('RoofSnow', (w - 2.2, d - 1.0, .14), (0, d / 2, H + .1), SNOW), g)
    put(blob('CanopySnow', [{'co': (x_, -.35, FAS1 + .2), 'r': .12, 'size': (3.0, 1.2, .5)} for x_ in np.linspace(-w / 2 + 1.5, w / 2 - 1.5, 5)], SNOW, res=.04, ratio=.5), g)
    # the vestibule: a chrome box out from the front with a glass door, a little canopy, three steps and rails
    VB = Mesher(); VT = FAS1 - .1   # hollow: a floor, two side walls, a front wall round the doorway, a roof
    VB.box((vx, -VD / 2, (BASE - .2) / 2), (VW, VD, BASE + .2))
    for sx in (-1, 1): VB.box((vx + sx * (VW / 2 - .03), -VD / 2, (VT - .2) / 2), (.06, VD, VT + .2))
    for sx in (-1, 1): VB.box((vx + sx * (VW / 2 + DOOR) / 2, -VD + .03, (VT - .2) / 2), (VW / 2 - DOOR, .06, VT + .2))
    VB.box((vx, -VD + .03, (DTOP + VT) / 2), (2 * DOOR, .06, VT - DTOP))
    VB.box((vx, -VD / 2, VT - .03), (VW, VD, .06))
    VB.out('VestBody', STEEL, g)
    F2 = Mesher()
    for z_ in np.arange(BASE + .12, WIN0 - .02, .09):
        for sx in (-1, 1): F2.box((vx + sx * (VW / 2 + DOOR + .16) / 2, -VD - .015, z_ + .02), ((VW - 2 * DOOR - .16) / 2 + .01, .03, .035))
        for sx in (-1, 1): F2.box((vx + sx * (VW / 2 + .015), -VD / 2, z_ + .02), (.03, VD, .035))
    for sx in (-1, 1): F2.box((vx + sx * (VW / 2 + .015), -VD / 2, (WIN0 + WIN1) / 2), (.04, VD - .3, WIN1 - WIN0 - .1))
    F2.out('VestFlute', CHR, g)
    for sx in (-1, 1): put(box('VestSideGlass', (.02, VD - .4, WIN1 - WIN0 - .2), (vx + sx * (VW / 2 + .04), -VD / 2, (WIN0 + WIN1) / 2), mat('DinerFrost', 0xA9C4CC, .2)), g)
    DC = Mesher()   # a red casing round the doorway (the door itself hangs on ShopDoor, made after the join)
    for sx in (-1, 1): DC.box((vx + sx * (DOOR + .04), -VD - .01, (BASE + DTOP + .1) / 2), (.08, .1, DTOP + .1 - BASE))
    DC.box((vx, -VD - .01, DTOP + .05), (2 * DOOR + .16, .1, .1))
    DC.out('VestDoorCasing', RED, g)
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
    ox, oz = .125, WIN0 + .38   # a neon OPEN in the window right of the door, on a dark backer
    put(box('OpenBacker', (.9, .02, .38), (ox, -.07, oz), mat('OpenBacker', 0x14161A, .6), bevel=.01), g)
    put(box('OpenRim', (.94, .015, .42), (ox, -.065, oz), BLUE), g)
    put(box('OpenBack', (.98, .01, .46), (ox, -.052, oz), mat('OpenBacker', 0x14161A, .6)), g)   # dark from inside
    letters('OpenLetters', 'OPEN', 'Bungee-Regular.ttf', 1.0, .03, (ox, -.095, oz), NEON, g, width=.74, height=.24)
    put(box('EatBoard', (1.5, .05, .42), (vx, -VD - .5, FAS1 + .44), RED, bevel=.02), g)   # EAT up on the vestibule canopy
    letters('EatLetters', 'EAT', 'Bungee-Regular.ttf', 1.0, .03, (vx, -VD - .54, FAS1 + .44), CREAM, g, width=1.2, height=.3)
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
    LETTER = glow('DinerLetter', 0xC81E16, 1.3, .35)   # deep red reads from the street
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
        letters('SignLetter' + ch, ch, 'Bungee-Regular.ttf', 1.0, .07, (cx, RY - .095, cz - .02), LETTER, g, width=TW * .72, height=TH * .7, tilt=a)
        put(box('SignTileSnow', (TW - .06, .14, .05), (cx - math.sin(a) * TH / 2, RY + .01, cz + math.cos(a) * TH / 2 + .02), SNOW, rot=(0, -a, 0)), g)
    # MAPLE is a maple leaf: a big red leaf on a pole at the raceway's left end, ringed by a warm neon rim (a larger leaf
    # behind it), with glowing veins and a stem, so the roof reads "maple DINER"
    import bmesh
    HALF = [(0, .99), (.04, .9), (.07, .91), (.08, .83), (.12, .84), (.11, .75), (.13, .64),   # the toothed centre lobe
            (.18, .69), (.2, .74), (.25, .72), (.3, .78), (.34, .76), (.42, .81),               # up to the upper lobe's tip
            (.4, .73), (.44, .71), (.37, .64), (.33, .55),                                      # down its outer edge to the notch
            (.4, .52), (.43, .47), (.4, .45), (.49, .36), (.4, .34), (.36, .3),                  # the lower lobe
            (.27, .21), (.22, .14), (.16, .18), (.08, .22), (.03, .27)]                         # in to the stem (Christian's reference)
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
    leaf_slab('MapleLeaf', 1.0, RY - .1, RY, glow('MapleLeafRed', 0xD9481E, .9, .5))
    V = Mesher(); base = (0, .28)
    for tip, wv in (((0, .94), .05), ((.4, .78), .04), ((-.4, .78), .04), ((.46, .37), .035), ((-.46, .37), .035), ((.21, .17), .025),
                    ((-.21, .17), .025), ((-.03, -.02), .06)):
        (x0, z0), (x1, z1) = lp(*base), lp(*tip); L_ = math.hypot(x1 - x0, z1 - z0)
        V.box(((x0 + x1) / 2, RY - .11, (z0 + z1) / 2), (wv, .025, L_), rot=(0, math.atan2(x1 - x0, z1 - z0), 0))
    for a, b, tip in (((0, .6), (0, .6), (.1, .8)), ((0, .6), (0, .6), (-.1, .8)), ((.18, .45), (0, 0), (.3, .62)), ((-.18, .45), (0, 0), (-.3, .62))):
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
    diner_inside(g, w, d, outline, band, glassy, nodoor, vx, VD, DOOR, DTOP, RC, BASE, WIN0, WIN1, H, STEEL, CHR, RED, CREAM, TEAL)
    diner_life(g, w, d, vx, BASE, WIN1, H, STEEL, CHR)
    print('DINER_TEXTURED', weather(g, 0.0, 'Diner'), 'materials')   # post_office.py's texture pass
    body = join_children(g, 'DinerMesh')
    root = item('Town_diner', 230); g.location = (230, 0, 0); parent_keep(g, root)
    # the door: a red leaf with a tall pane and a chrome push bar on ShopDoor, its hinge (shop.gd swings it)
    dp = empty('ShopDoor', (230 + vx - DOOR, -VD + .03, BASE), root)
    DL = Mesher(); L0 = 230 + vx - DOOR + .02; LW = 2 * DOOR - .04
    for (a_, b_, z0, z1) in ((0, .1, 0, 2.08), (LW - .1, LW, 0, 2.08), (0, LW, 1.94, 2.08), (0, LW, 0, .32)):
        DL.box((L0 + (a_ + b_) / 2, -VD + .03, BASE + (z0 + z1) / 2), (b_ - a_, .045, z1 - z0))
    DL.out('DoorLeaf', RED, dp)
    put(box('DoorGlass', (LW - .2, .02, 1.94 - .32), (L0 + LW / 2, -VD + .03, BASE + (1.94 + .32) / 2), GLASS), dp)
    DB = Mesher()
    for sy in (-1, 1): DB.box((L0 + LW / 2, -VD + .03 + sy * .05, BASE + 1.05), (LW - .26, .03, .04))
    DB.out('DoorBar', CHR, dp)
    put(box('DoorSign', (.34, .012, .12), (L0 + LW / 2, -VD - .006, BASE + 1.62), CREAM), dp)
    letters('DoorSignText', 'PUSH', 'Bungee-Regular.ttf', 1.0, .004, (L0 + LW / 2, -VD - .014, BASE + 1.62), RED, dp, width=.26, height=.07)
    empty('ShopLight', (230, 3.0, H - .5), root); empty('Shopkeeper', (230, 5.6, BASE), root)
    return g

# ---------------------------------------------------------------- the coffee shop: walk-in (Christian's references, 2026-12-09)
CAFE_X = 260   # its model's spot in the blend (Town_cafe, shop_cafe.tscn)
def cafe_bld(key, front, f, w, d, seed=1):
    """A false-front clapboard coffee shop: butter yellow with slate-blue trim, fluted pilasters, raised panels and a
    dentil cornice, a panelled door under a transom, tall sash windows of real glass with a red neon CAPPUCCINO ring in one
    and OPEN in the other, a red neon COFFEE blade sign on the corner, gooseneck lamps over the name board, string lights,
    a green bench and a chalk board. Inside: a dark plank floor, oak wainscot under butter plaster, a pressed-tin ceiling
    with white globe pendants, a long oak counter with a tall copper and brass espresso machine, a grinder, a pastry case
    and the register, a chalk menu over the back bar, bistro tables with bentwood chairs, a window bar with stools, and
    newspapers and mugs left about."""
    g = empty('CafeBody', (0, 0, 0)); r_ = _r.Random(seed)
    SID, TRM, SASH = mat('CafeSiding', 0xE6CF84, .8), mat('CafeTrim', 0x5E7A8E, .7), mat('CafeSash', 0xF2EEE4, .6)
    DOORW, FLOORW, OAK, TBL = mat('CafeDoor', 0xA2552C, .6), mat('CafeFloor', 0x5E3E26, .7), mat('CafeOak', 0x4A2E1C, .6), mat('CafeTable', 0x3E2618, .5)
    WALL, TIN, CHALK = mat('CafeWall', 0xE9D9A8, .8), mat('CafeTin', 0xEFE6CF, .5), mat('CafeChalk', 0x2B2E2C, .9)
    COPPER, BRASS = metal('CafeCopper', 0xB8693C, .3), metal('CafeBrass', 0xC9A052, .3)
    IRON, ROOFM, SEAM = mat('CafeIron', 0x1E1D1C, .5), mat('CafeRoof', 0x3A3634, .85), mat('CafeFloorSeam', 0x24160E, .9)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    NEON, NEONP, NEONY = glow('CafeNeonRed', 0xFF3A2E, 3.2, .3), glow('CafeNeonPink', 0xFFE2DA, 2.6, .3), glow('CafeNeonAmber', 0xFFC24A, 2.8, .3)
    GLOBE, LAMPLIT = glow('CafeGlobe', 0xFFF2D8, 2.0, .3), glow('CafeLampLit', 0xFFE2B0, 2.6, .3)
    CUPM, BREW, PAPER = mat('CafeCup', 0xF4F0E6, .3), mat('CafeCoffee', 0x2A160C, .15), mat('CafePaper', 0xE8E2D2, .9)
    INK, CHALKL, CRUST = mat('CafeInk', 0x4A4A48, .9), mat('ChalkLines', 0xE8E2D4, .9), mat('CafePastry', 0xD49A4E, .7)
    BENCHG = mat('CafeBenchGreen', 0x355E44, .7)
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None, parent=None):
        return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), parent or g)
    X2, T, FL = w / 2, .16, FND
    CH, RF, FH = FL + 3.0, FL + 3.4, FL + 4.4   # ceiling, flat roof, the false front's top
    IX, IY0, IY1 = X2 - T, T, d - T            # the room: x within +-IX, y from IY0 to IY1
    LW = (-X2 + .45, -X2 + 1.55, FL + .8, FL + 2.45)       # the front's openings (x0, x1, z0, z1)
    DR = (-1.55, -.55, FL, FL + 2.15); TRAN = (DR[0], DR[1], FL + 2.22, FL + 2.45)
    RW = (-.15, X2 - .45, FL + .8, FL + 2.45)
    HOLES = [LW, (DR[0], DR[1], FL, TRAN[3]), RW]
    def holed(M, y0, y1, x0, x1, z0, z1, holes):
        """A wall along x between y0 and y1, from x0 to x1 and z0 to z1, with rectangular holes (x0, x1, z0, z1)."""
        hs = sorted(h for h in holes if h[1] > x0 and h[0] < x1 and h[3] > z0 and h[2] < z1)
        xs = [x0] + [c for h in hs for c in (max(h[0], x0), min(h[1], x1))] + [x1]
        for a_, b_ in zip(xs[0::2], xs[1::2]):
            if b_ - a_ > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (b_ - a_, y1 - y0, z1 - z0))
        for h in hs:
            a_, b_ = max(h[0], x0), min(h[1], x1)
            if h[2] - z0 > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + h[2]) / 2), (b_ - a_, y1 - y0, h[2] - z0))
            if z1 - h[3] > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (h[3] + z1) / 2), (b_ - a_, y1 - y0, z1 - h[3]))
    # ---- the shell: walls (open at the door and windows), a floor on a foundation, a flat roof behind the false front
    W = Mesher()
    holed(W, 0, T, -X2, X2, -.4, FH, HOLES)
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RF - .4) / 2), (T, d, RF + .4))
    W.box((0, d - T / 2, (RF - .4) / 2), (w - 2 * T, T, RF + .4))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), .45, (RF + FH) / 2), (T, .9, FH - RF))   # the false front's returns
    W.out('CafeWalls', SID, g)
    put(box('CafeFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)   # its top under the floor's: level with it, they flickered
    put(box('CafeFloor', (2 * IX, IY1 - IY0, .03), (0, d / 2, FL - .015), FLOORW), g)
    FS = Mesher()   # plank seams, the boards running front to back, butt joints staggered
    for k, x_ in enumerate(np.arange(-IX + .14, IX, .14)):
        FS.box((x_, d / 2, FL + .004), (.008, IY1 - IY0, .006))   # seams stand 7 mm proud: at 2 mm they flickered in town
        for y_ in np.arange(IY0 + .4 + (k % 3) * .55, IY1, 1.65): FS.box((x_ + .07, y_, FL + .004), (.14, .008, .006))
    FS.out('CafeFloorSeams', SEAM, g)
    put(box('CafeThreshold', (DR[1] - DR[0] + .1, T + .04, .04), ((DR[0] + DR[1]) / 2, T / 2, FL - .01), STONE2), g)   # step to floor, no gap
    ST = Mesher()
    ST.box(((DR[0] + DR[1]) / 2, -.2, FL / 2), (DR[1] - DR[0] + .6, .4, FL))
    ST.box(((DR[0] + DR[1]) / 2, -.55, FL / 4), (DR[1] - DR[0] + .9, .3, FL / 2))
    ST.out('CafeSteps', STONE, g)
    SB = Mesher()   # a fieldstone footing round the base
    stones(SB, -X2, X2, -.03, -.4, FL, d=.06, rows=3, seed=seed)
    stones(SB, -X2, X2, d + .03, -.4, FL, d=.06, rows=3, seed=seed + 1)
    for sx in (-1, 1): stones(SB, 0, d, sx * (X2 + .03), -.4, FL, axis='y', rows=3, seed=seed + 3 + sx)
    SB.out('CafeFooting', STONE, g)
    put(box('CafeRoof', (w + .1, d - .3, .18), (0, d / 2 + .2, RF + .09), ROOFM), g)
    put(box('CafeRoofSnow', (w - .2, d - .7, .14), (0, d / 2 + .3, RF + .23), SNOW), g)
    cyl('CafeStovepipe', .09, 1.1, (X2 - 1.2, d - 1.0, RF + .55), IRON, verts=10)
    cyl('CafeStovepipeCap', .17, .12, (X2 - 1.2, d - 1.0, RF + 1.18), IRON, verts=10, r2=.04)
    # ---- clapboards: proud courses over the walls, cut round the openings; corner boards
    CB = Mesher()
    for z_ in np.arange(FL, FH - .1, .18):
        band = [h for h in HOLES if h[3] > z_ and h[2] < z_ + .17]
        holed(CB, -.025, 0, -X2, X2, z_, z_ + .16, [(h[0] - .1, h[1] + .1, z_ - 1, z_ + 1) for h in band])
        if z_ < RF - .1:
            for sx in (-1, 1): CB.box((sx * (X2 + .0125), d / 2, z_ + .08), (.025, d, .16))
            CB.box((0, d + .0125, z_ + .08), (w, .025, .16))
    CB.out('CafeClapboards', SID, g)
    # ---- the slate-blue trim: fluted pilasters, a frieze, raised panels, a name board, a dentil cornice
    TR, FLT = Mesher(), Mesher()
    PIL = (-X2 + .14, (LW[1] + DR[0]) / 2, (DR[1] + RW[0]) / 2, X2 - .14)
    for i, px in enumerate(PIL):
        pw = .3 if i in (0, 3) else .32
        TR.box((px, -.05, (FL + FL + 2.78) / 2), (pw, .1, 2.78))
        TR.box((px, -.07, FL + .15), (pw + .08, .14, .3))     # its plinth
        TR.box((px, -.07, FL + 2.72), (pw + .08, .14, .1))    # its capital
        for sx in (-1, 1): FLT.box((px + sx * .065, -.102, FL + 1.45), (.025, .01, 1.9))
    TR.box((0, -.06, FL + 2.88), (w + .06, .12, .2))          # the frieze over the storefront
    TR.box((0, -.09, FL + 2.99), (w + .14, .12, .05))
    for x0_, x1_ in ((-X2 + .35, -1.95), (1.95, X2 - .35)):   # raised panels either side of the name board
        cx_ = (x0_ + x1_) / 2; pw_ = x1_ - x0_; z0_, z1_ = FL + 3.2, FL + 3.95
        for (bx, bz, sw, sh) in ((cx_, z0_, pw_, .06), (cx_, z1_, pw_, .06), (x0_, (z0_ + z1_) / 2, .06, z1_ - z0_), (x1_, (z0_ + z1_) / 2, .06, z1_ - z0_)):
            TR.box((bx, -.04, bz), (sw, .05, sh))
    put(box('CafeNameBoard', (3.6, .08, .78), (0, -.05, FL + 3.58), TRM, bevel=.02), g)
    put(box('CafeNameEdge', (3.74, .05, .9), (0, -.025, FL + 3.58), SASH, bevel=.01), g)
    letters('CafeNameText', 'COFFEE HOUSE', 'Ultra-Regular.ttf', 1.0, .03, (0, -.105, FL + 3.58), SASH, g, width=3.1, height=.42)
    TR.box((0, -.14, FH - .12), (w + .34, .3, .2))            # the cornice and its cap
    TR.box((0, -.18, FH + .02), (w + .44, .38, .08))
    for x_ in np.arange(-X2 - .05, X2 + .1, .22): TR.box((x_, -.24, FH - .27), (.09, .1, .1))   # dentils
    TR.box((0, -.06, FH - .32), (w + .2, .12, .08))
    for sx in (-1, 1): TR.box((sx * (X2 + .02), d / 2, (FL + RF) / 2), (.1, d + .04, .06))   # corner boards along the sides' foot
    TR.out('CafeTrimWork', TRM, g); FLT.out('CafeFlutes', SASH, g)
    put(box('CorniceSnow', (w + .36, .4, .08), (0, -.17, FH + .1), SNOW), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -.33, FH - .3) for x_ in np.arange(-X2 - .1, X2 + .1, .26)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    # ---- the windows: white sashes in slate casings, real glass, sills with snow
    SA, GL = Mesher(), Mesher()
    def sash_window(x0, x1, z0, z1, panes, kick=True):
        ww, wh = x1 - x0, z1 - z0; cx_ = (x0 + x1) / 2
        GL.box((cx_, T / 2, (z0 + z1) / 2), (ww, .02, wh))
        for x_ in (x0 + .035, x1 - .035): SA.box((x_, T / 2, (z0 + z1) / 2), (.07, T - .02, wh))
        for z_ in (z0 + .04, z1 - .035): SA.box((cx_, T / 2, z_), (ww, T - .02, .07))
        mz = z0 + wh * .58
        SA.box((cx_, T / 2 - .02, mz), (ww, .07, .07))          # the meeting rail
        for k in range(1, panes): SA.box((x0 + ww * k / panes, T / 2, (z0 + z1) / 2), (.07 if panes > 2 else .05, T - .03, wh))
        if panes <= 2:
            SA.box((cx_, T / 2 - .02, (mz + z1) / 2), (.03, .03, z1 - mz))   # muntins in the upper sash
        TR.box((cx_, -.03, z1 + .08), (ww + .2, .06, .14))      # head casing
        for x_ in (x0 - .05, x1 + .05): TR.box((x_, -.03, (z0 + z1) / 2), (.1, .06, wh))
        if kick: TR.box((cx_, -.06, z0 - .03), (ww + .26, .16, .05))      # the sill
        if kick: put(box('SillSnow', (ww + .16, .12, .04), (cx_, -.07, z0 - .005), SNOW), g)
        if kick: TR.box((cx_, -.02, (FL + .1 + z0 - .06) / 2), (ww, .04, z0 - .06 - FL - .1))   # a slate kick panel under it
    TR = Mesher()
    sash_window(*LW, 2); sash_window(*RW, 3)
    sash_window(TRAN[0], TRAN[1], TRAN[2], TRAN[3], 1, kick=False)
    for x_ in (DR[0] - .05, DR[1] + .05): TR.box((x_, -.03, (FL + TRAN[3]) / 2), (.1, .06, TRAN[3] - FL))
    TR.box(((DR[0] + DR[1]) / 2, -.03, TRAN[3] + .08), (DR[1] - DR[0] + .2, .06, .14))
    TR.box(((DR[0] + DR[1]) / 2, T / 2, TRAN[2] - .035), (DR[1] - DR[0], T - .02, .07))   # the transom bar
    TR.out('CafeCasings', TRM, g); SA.out('CafeSashes', SASH, g); GL.out('CafeGlass', GLASS, g)
    # ---- neon: CAPPUCCINO in an oval ring with a cup in the big window, OPEN in the small one, COFFEE down the blade sign
    ncx, ncz, ny = (RW[0] + RW[1]) / 2, FL + 1.75, T + .14
    NR = Mesher(); n_ = 32; ra, rb = .78, .42
    for k in range(n_):
        a0, a1 = k * math.tau / n_, (k + 1) * math.tau / n_
        p0 = (ncx + ra * math.cos(a0), ncz + rb * math.sin(a0)); p1 = (ncx + ra * math.cos(a1), ncz + rb * math.sin(a1))
        L_ = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        NR.box(((p0[0] + p1[0]) / 2, ny, (p0[1] + p1[1]) / 2), (L_ + .01, .025, .025), rot=(0, -math.atan2(p1[1] - p0[1], p1[0] - p0[0]), 0))
    NR.out('NeonRing', NEON, g)
    letters('NeonCappuccino', 'CAPPUCCINO', 'Bungee-Regular.ttf', 1.0, .02, (ncx, ny, ncz + .14), NEONP, g, width=1.12, height=.17)
    NC = Mesher(); cz_ = ncz - .16   # the cup: a bowl in three strokes, a handle, a saucer line, steam
    NC.box((ncx, ny, cz_ - .1), (.22, .02, .02)); NC.box((ncx, ny, cz_ - .135), (.36, .02, .02))
    for sx in (-1, 1): NC.box((ncx + sx * .13, ny, cz_), (.02, .02, .2), rot=(0, -sx * .25, 0))
    NC.box((ncx + .2, ny, cz_ + .02), (.08, .02, .02)); NC.box((ncx + .23, ny, cz_ - .02), (.02, .02, .08))
    NC.box((ncx - .04, ny, cz_ + .16), (.02, .02, .09), rot=(0, .3, 0)); NC.box((ncx + .05, ny, cz_ + .17), (.02, .02, .09), rot=(0, -.3, 0))
    NC.out('NeonCup', NEONY, g)
    for x_ in (ncx - .5, ncx + .5): put(box('NeonHanger', (.008, .008, RW[3] - ncz - .25), (x_, ny, (RW[3] + ncz + .25) / 2 - .05), IRON), g)
    ox_, oz_ = (LW[0] + LW[1]) / 2, FL + 1.12
    put(box('OpenBacker', (.66, .02, .26), (ox_, T + .12, oz_), mat('OpenBacker', 0x14161A, .6), bevel=.01), g)
    letters('CafeOpenLetters', 'OPEN', 'Bungee-Regular.ttf', 1.0, .02, (ox_, T + .1, oz_), NEON, g, width=.52, height=.16)
    bx, by0, by1, bz0, bz1 = -X2 + .14, -.25, -.95, FL + 2.0, FL + 4.15   # the blade sign, out from the left pilaster
    put(box('BladeBoard', (.12, by0 - by1, bz1 - bz0), (bx, (by0 + by1) / 2, (bz0 + bz1) / 2), mat('CafeBlade', 0x3A1E1A, .6), bevel=.02), g)
    BO = Mesher()
    for sx in (-1, 1):
        xx = bx + sx * .07
        BO.box((xx, (by0 + by1) / 2, bz0 + .06), (.02, by0 - by1 - .1, .02)); BO.box((xx, (by0 + by1) / 2, bz1 - .06), (.02, by0 - by1 - .1, .02))
        for yy in (by0 - .05, by1 + .05): BO.box((xx, yy, (bz0 + bz1) / 2), (.02, .02, bz1 - bz0 - .1))
    BO.out('BladeOutline', NEONP, g)
    for i, ch in enumerate('COFFEE'):
        zz = bz1 - .25 - i * .335
        for sx in (-1, 1): letters('Blade' + ch + str(i), ch, 'Bungee-Regular.ttf', 1.0, .02, (bx + sx * .075, (by0 + by1) / 2, zz), NEON, g, height=.26, turn=sx * math.pi / 2)
    BA = Mesher()
    for zz in (bz0 + .2, bz1 - .2): BA.box((bx, -.13, zz), (.04, .3, .04))
    BA.box((bx, -.5, bz1 + .08), (.03, .9, .03), rot=(-.2, 0, 0))
    BA.out('BladeArms', IRON, g)
    put(box('BladeSnow', (.12, by0 - by1 - .04, .05), (bx, (by0 + by1) / 2, bz1 + .03), SNOW), g)
    # ---- gooseneck lamps over the name board, string lights under the frieze
    GN = Mesher()
    for x_ in (-1.2, 1.2):
        GN.box((x_, -.05, FH - .45), (.04, .06, .14)); GN.box((x_, -.22, FH - .38), (.03, .34, .03), rot=(-.5, 0, 0))
        GN.box((x_, -.4, FH - .3), (.03, .03, .08))
        put(cone('GooseShade', .05, .16, .14, (x_, -.42, FH - .4), IRON, verts=12), g)
        put(cone('GooseBulb', .12, .12, .01, (x_, -.42, FH - .475), LAMPLIT, verts=12), g)
    GN.out('GooseArms', IRON, g)
    bulbs_along(g, -X2 + .2, X2 - .2, -.16, FL + 2.72, sag=.14, n=18, cols=(0,))
    # ---- out front: a green bench under the big window, a chalk board, a planter, drifts
    BM = Mesher(); bxc, byc, bw = 1.6, -.55, 1.5
    for k in range(3): BM.box((bxc, byc - .12 + k * .13, .45), (bw, .11, .04))
    for k in range(3): BM.box((bxc, byc + .2, .6 + k * .12), (bw, .03, .08), rot=(-.15, 0, 0))
    for sx in (-1, 1):
        BM.box((bxc + sx * (bw / 2 - .08), byc - .1, .22), (.06, .06, .45)); BM.box((bxc + sx * (bw / 2 - .08), byc + .2, .45), (.06, .06, .9))
        BM.box((bxc + sx * (bw / 2 - .08), byc + .03, .62), (.05, .32, .04))
    BM.out('CafeBench', BENCHG, g)
    put(blob('BenchSnow', [{'co': (bxc + a * bw * .3, byc + .02, .47), 'r': .09, 'size': (2.6, 1.6, .4)} for a in (-1, 0, 1)], SNOW, res=.02, ratio=.5), g)
    aboard(g, -2.55, -1.05)
    put(cone('Planter', .2, .16, .38, (-X2 + .35, -.4, .19), mat('Terracotta', 0x9A5A3A, .9), verts=12), g)
    shrub(g, -X2 + .35, -.4, .5, r=.2)
    put(blob('Drift', [{'co': (sx * (X2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    # ---- inside: wainscot, plaster, a pressed-tin ceiling, crown moulding
    IN, WS, WP = Mesher(), Mesher(), Mesher()
    holed(IN, T, T + .015, -IX, IX, FL + .9, CH, HOLES)
    holed(WS, T, T + .02, -IX, IX, FL, FL + .9, HOLES)
    for sx in (-1, 1):
        IN.box((sx * (IX - .0075), d / 2, (FL + .9 + CH) / 2), (.015, IY1 - IY0, CH - FL - .9))
        WS.box((sx * (IX - .01), d / 2, FL + .45), (.02, IY1 - IY0, .9))
    IN.box((0, IY1 - .0075, (FL + .9 + CH) / 2), (2 * IX, .015, CH - FL - .9))
    WS.box((0, IY1 - .01, FL + .45), (2 * IX, .02, .9))
    for sx in (-1, 1):   # raised panels and a chair rail
        for y_ in np.arange(IY0 + .45, IY1 - .2, .62): WP.box((sx * (IX - .03), y_, FL + .48), (.02, .48, .52))
        WP.box((sx * (IX - .03), d / 2, FL + .92), (.05, IY1 - IY0, .05)); WP.box((sx * (IX - .025), d / 2, FL + .05), (.04, IY1 - IY0, .1))
    for x_ in np.arange(-IX + .35, IX - .2, .62): WP.box((x_, IY1 - .03, FL + .48), (.48, .02, .52))
    WP.box((0, IY1 - .03, FL + .92), (2 * IX, .05, .05)); WP.box((0, IY1 - .025, FL + .05), (2 * IX, .04, .1))
    IN.out('CafeWallIn', WALL, g); WS.out('CafeWainscot', OAK, g); WP.out('CafeWainscotRails', OAK, g)
    put(box('CafeCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), TIN), g)
    CT = Mesher()
    for x_ in np.arange(-IX + .32, IX - .2, .6):
        for y_ in np.arange(IY0 + .32, IY1 - .2, .6):
            CT.box((x_, y_, CH - .008), (.5, .5, .016)); CT.box((x_, y_, CH - .02), (.22, .22, .012))
    CT.out('CafeCeilingTiles', TIN, g)
    CR = Mesher()
    for sx in (-1, 1): CR.box((sx * (IX - .05), d / 2, CH - .06), (.1, IY1 - IY0, .12))
    for yy in (IY0 + .05, IY1 - .05): CR.box((0, yy, CH - .06), (2 * IX, .1, .12))
    CR.out('CafeCrown', SASH, g)
    # ---- the counter along the back, the back bar and its shelves, the chalk menu
    CY0, CY1, CX0, CX1, CTOP = 4.9, 5.5, -2.7, 2.3, FL + 1.02
    put(box('CounterBody', (CX1 - CX0, CY1 - CY0, CTOP - FL), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, (FL + CTOP) / 2), OAK), g)
    put(box('CounterTop', (CX1 - CX0 + .1, CY1 - CY0 + .1, .05), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, CTOP + .025), TBL, bevel=.01), g)
    CP = Mesher()
    for x_ in np.arange(CX0 + .35, CX1 - .2, .62): CP.box((x_, CY0 - .012, FL + .55), (.48, .025, .6))
    CP.box(((CX0 + CX1) / 2, CY0 - .015, FL + .06), (CX1 - CX0, .03, .12))
    CP.out('CounterPanels', OAK, g)
    cyl('FootRail', .025, CX1 - CX0 - .2, ((CX0 + CX1) / 2, CY0 - .18, FL + .22), BRASS, verts=8, rot=(0, math.pi / 2, 0))
    FR_ = Mesher()
    for x_ in np.linspace(CX0 + .2, CX1 - .2, 5): FR_.box((x_, CY0 - .09, FL + .22), (.03, .18, .03))
    FR_.out('FootRailBrackets', BRASS, g)
    BB0 = IY1 - .34   # the back bar against the back wall: 2 m behind the counter for whoever works it (the room is 8 m deep for that)
    put(box('BackBar', (2 * IX - .2, IY1 - BB0, .9), (0, (BB0 + IY1) / 2, FL + .45), OAK), g)
    put(box('BackBarTop', (2 * IX - .16, IY1 - BB0 + .04, .04), (0, (BB0 + IY1) / 2, FL + .92), TBL), g)
    SHV = Mesher()
    for zz in (FL + 1.4, FL + 1.8): SHV.box((0, IY1 - .12, zz), (2 * IX - .3, .24, .035))
    for x_ in (-IX + .2, IX - .2): SHV.box((x_, IY1 - .12, FL + 1.6), (.035, .24, .5))
    SHV.out('BackShelves', OAK, g)
    for x_ in np.arange(-IX + .35, IX - .3, .16):   # mugs along the lower shelf
        if abs(x_) < .15: continue
        cyl('ShelfMug', .04, .1, (x_, IY1 - .12, FL + 1.47), CUPM, verts=10)
    for x_ in np.arange(-IX + .4, IX - .3, .3):   # glass jars of beans on the upper shelf, cork lids
        cyl('BeanJar', .065, .22, (x_, IY1 - .15, FL + 1.93), GLASS, verts=12)
        cyl('Beans', .058, .15, (x_, IY1 - .15, FL + 1.9), BREW, verts=12)
        cyl('JarLid', .055, .03, (x_, IY1 - .15, FL + 2.055), mat('Cork', 0xB08A5A, .9), verts=12)
    put(box('MenuBoard', (2.6, .03, .85), (0, IY1 - .02, FL + 2.45), CHALK), g)
    MF = Mesher()
    for zz in (FL + 2.03, FL + 2.87): MF.box((0, IY1 - .035, zz), (2.72, .05, .06))
    for x_ in (-1.33, 1.33): MF.box((x_, IY1 - .035, FL + 2.45), (.06, .05, .9))
    MF.out('MenuFrame', OAK, g)
    letters('MenuTitle', 'TODAY', 'Bungee-Regular.ttf', 1.0, .004, (0, IY1 - .04, FL + 2.74), CHALKL, g, width=.7, height=.12)
    for k, (item_, price) in enumerate((('COFFEE', '1.50'), ('CAPPUCCINO', '2.75'), ('LATTE', '2.75'), ('MOCHA', '3.00'))):
        zz = FL + 2.55 - k * .14
        letters('MenuItem%d' % k, item_, 'Bungee-Regular.ttf', 1.0, .004, (-.55, IY1 - .04, zz), CHALKL, g, height=.08)
        letters('MenuPrice%d' % k, price, 'Bungee-Regular.ttf', 1.0, .004, (.85, IY1 - .04, zz), CHALKL, g, height=.08)
    # ---- on the counter: the copper espresso machine, a grinder, a pastry case, the register (facing the staff), cups
    ex, ey, ez = 1.25, 5.22, CTOP + .05
    put(box('EspressoBase', (.62, .46, .14), (ex, ey, ez + .07), COPPER, bevel=.02), g)
    put(box('EspressoTray', (.5, .22, .03), (ex, ey - .3, ez + .1), BRASS), g)
    cyl('EspressoBoiler', .21, .62, (ex, ey, ez + .45), COPPER, verts=20)
    for zz in (ez + .18, ez + .46, ez + .74): put(torus('EspressoBand', .215, .018, (ex, ey, zz), BRASS, seg=20, ring=5), g)
    cyl('EspressoDome', .21, .18, (ex, ey, ez + .85), BRASS, verts=20, r2=.07)
    put(ico('EspressoKnob', .07, (ex, ey, ez + .98), BRASS), g)
    cyl('EspressoSpire', .02, .2, (ex, ey, ez + 1.13), BRASS, verts=8, r2=.005)
    put(ico('EspressoFinial', .05, (ex, ey, ez + 1.06), COPPER, scale=(1.6, .6, .8)), g)   # a little eagle's spread
    for sx in (-1, 1):   # two group heads with black portafilters
        cyl('GroupHead', .055, .1, (ex + sx * .13, ey - .25, ez + .3), BRASS, verts=12)
        cyl('Portafilter', .045, .05, (ex + sx * .13, ey - .25, ez + .23), BRASS, verts=12)
        put(box('PortafilterHandle', (.03, .18, .03), (ex + sx * .13, ey - .38, ez + .23), IRON, rot=(.15, 0, 0)), g)
        put(box('GroupLever', (.025, .025, .22), (ex + sx * .13, ey - .24, ez + .48), IRON, rot=(-.35, 0, 0)), g)
    cyl('EspressoGauge', .055, .02, (ex, ey - .21, ez + .62), SASH, verts=14, rot=(math.pi / 2, 0, 0))
    put(torus('EspressoGaugeRim', .057, .01, (ex, ey - .222, ez + .62), BRASS, rot=(math.pi / 2, 0, 0), seg=14, ring=4), g)
    put(box('SteamWand', (.015, .015, .26), (ex + .27, ey - .18, ez + .25), BRASS, rot=(0, .25, 0)), g)
    gx = .55
    put(box('GrinderBody', (.16, .2, .3), (gx, ey, ez + .15), IRON, bevel=.01), g)
    cyl('GrinderHopper', .09, .2, (gx, ey, ez + .42), GLASS, verts=12, r2=.05)
    cyl('GrinderBeans', .07, .1, (gx, ey, ez + .37), BREW, verts=12, r2=.05)
    px0, px1 = -1.75, -.55   # the pastry case
    put(box('PastryBase', (px1 - px0, .46, .1), ((px0 + px1) / 2, ey, ez + .05), OAK), g)
    put(box('PastryCase', (px1 - px0 - .04, .42, .4), ((px0 + px1) / 2, ey, ez + .3), GLASS), g)
    put(box('PastryShelf', (px1 - px0 - .08, .38, .015), ((px0 + px1) / 2, ey, ez + .28), GLASS), g)
    MUF = mat('CafeMuffin', 0x8A5A30, .7)
    for k, x_ in enumerate(np.linspace(px0 + .15, px1 - .15, 5)):
        a_ = .3 * (k % 2 - .5)   # croissants on the case's floor: a fat middle and two tapering horns
        put(ico('Croissant', .045, (x_, ey - .06, ez + .13), CRUST, scale=(1.3, .8, .6), rot=(0, 0, a_)), g)
        for sx in (-1, 1):
            put(ico('CroissantHorn', .028, (x_ + sx * .065 * math.cos(a_), ey - .06 + sx * .065 * math.sin(a_) + .015, ez + .12), CRUST, scale=(1.4, .8, .7), rot=(0, 0, a_ - sx * .5)), g)
        cyl('MuffinCup', .03, .04, (x_, ey + .07, ez + .31), MUF, verts=10, r2=.036)   # muffins on the shelf, domed tops
        put(ico('MuffinTop', .042, (x_, ey + .07, ez + .345), CRUST, scale=(1, 1, .7)), g)
    rx_ = -2.35   # the register: its keys and drawer toward the staff (+y), its back to the customers
    put(box('RegisterBody', (.38, .34, .16), (rx_, ey, ez + .08), BRASS, bevel=.015), g)
    put(box('RegisterKeys', (.34, .18, .05), (rx_, ey + .12, ez + .18), IRON, rot=(-.5, 0, 0)), g)
    put(box('RegisterTop', (.3, .12, .14), (rx_, ey - .06, ez + .27), BRASS, bevel=.01), g)
    for k in range(3): cyl('CounterMug', .04, .09, (-.2 + k * .14, ey - .1, ez + .045), CUPM, verts=12)
    put(cone('TipJar', .06, .06, .14, (-2.0, ey - .12, ez + .07), GLASS, verts=12), g)
    # ---- pendant globes on rods from the tin ceiling
    for (gx_, gy_) in ((-2.55, 1.9), (-2.55, 3.6), (1.2, 2.5), (-1.0, 4.55), (1.2, 4.55)):
        put(box('PendantRod', (.012, .012, .6), (gx_, gy_, CH - .3), IRON), g)
        cyl('PendantCap', .06, .05, (gx_, gy_, CH - .62), BRASS, verts=12, r2=.03)
        put(ico('PendantGlobe', .15, (gx_, gy_, CH - .78), GLOBE, sub=2), g)
    # ---- bistro tables and bentwood chairs; a window bar with stools under the big window
    def table(tx, ty, chairs):
        put(box('CafeTableTop', (.66, .66, .04), (tx, ty, FL + .74), TBL, bevel=.01), g)
        cyl('CafeTablePost', .03, .66, (tx, ty, FL + .38), IRON, verts=8)
        cyl('CafeTableFoot', .22, .04, (tx, ty, FL + .02), IRON, verts=12, r2=.18)
        for (cx_, cy_, face) in chairs:
            put(cone('ChairSeat', .2, .2, .04, (cx_, cy_, FL + .46), TBL, verts=14), g)
            CL = Mesher()
            for a_ in (.6, 2.2, 3.8, 5.4): CL.box((cx_ + .15 * math.cos(a_), cy_ + .15 * math.sin(a_), FL + .22), (.025, .025, .45))
            CL.out('ChairLegs', TBL, g)
            put(torus('ChairRing', .14, .01, (cx_, cy_, FL + .18), TBL, seg=14, ring=4), g)
            bx_, by_ = cx_ - .17 * math.cos(face), cy_ - .17 * math.sin(face)   # the hoop back, away from the table
            put(torus('ChairBack', .17, .014, (bx_, by_, FL + .64), TBL, rot=(math.pi / 2, 0, face + math.pi / 2), seg=16, ring=4), g)
    table(-2.55, 1.9, [(-2.55, 1.3, math.pi / 2), (-2.55, 2.5, -math.pi / 2)])
    table(-2.55, 3.6, [(-2.55, 3.0, math.pi / 2), (-2.55, 4.2, -math.pi / 2)])
    table(.85, 2.6, [(.25, 2.6, 0), (1.45, 2.6, math.pi)])
    table(2.55, 2.6, [(1.95, 2.6, 0)])
    table(1.65, 3.95, [(1.05, 3.95, 0), (2.25, 3.95, math.pi)])
    put(box('WindowBar', (RW[1] - RW[0] + .1, .32, .05), ((RW[0] + RW[1]) / 2, T + .17, FL + 1.0), OAK, bevel=.01), g)
    WBk = Mesher()
    for x_ in (RW[0] + .15, (RW[0] + RW[1]) / 2, RW[1] - .15): WBk.box((x_, T + .1, FL + .9), (.04, .16, .16))
    WBk.out('WindowBarBrackets', IRON, g)
    for x_ in (.45, 1.45, 2.45):
        put(cone('StoolSeat', .17, .17, .05, (x_, .72, FL + .76), OAK, verts=14), g)
        cyl('StoolPost', .025, .72, (x_, .72, FL + .38), IRON, verts=8)
        put(torus('StoolRing', .13, .012, (x_, .72, FL + .3), IRON, seg=14, ring=4), g)
        cyl('StoolFoot', .18, .03, (x_, .72, FL + .015), IRON, verts=12)
    # ---- life: mugs and a folded paper on the tables, a paper on the bar, pictures and a clock, a fern
    def mug(x, y, z):
        cyl('TableMug', .04, .09, (x, y, z + .045), CUPM, verts=12)
        cyl('TableMugCoffee', .034, .004, (x, y, z + .085), BREW, verts=12)
        put(torus('TableMugHandle', .025, .007, (x + .045, y, z + .045), CUPM, rot=(math.pi / 2, 0, 0), seg=8, ring=4), g)
    for (mx, my) in ((-2.4, 1.7), (-2.7, 3.8), (.7, 2.45), (1.0, 2.75), (1.8, 4.1), (1.45, T + .2)):
        mug(mx, my, FL + .76 if my > .5 else FL + 1.025)
    NP, NL = Mesher(), Mesher()
    for (nx, ny_, nz, rot_) in ((-2.6, 2.05, FL + .765, .3), (2.5, 2.5, FL + .765, -.2), (.95, T + .2, FL + 1.03, .1)):
        NP.box((nx, ny_, nz), (.38, .28, .008), rot=(0, 0, rot_))
        for k in range(4): NL.box((nx + (k - 1.5) * .07 * math.cos(rot_), ny_ + (k - 1.5) * .07 * math.sin(rot_), nz + .005), (.05, .2, .002), rot=(0, 0, rot_))
    NP.out('Newspapers', PAPER, g); NL.out('NewsPrint', INK, g)
    for (py_, pz_, pw_, ph_, col) in ((1.6, FL + 1.85, .7, .5, 0x6F8A7A), (3.2, FL + 1.85, .5, .65, 0xA0663A)):   # two pictures on the left wall
        put(box('PictureFrame', (.03, pw_ + .08, ph_ + .08), (-IX + .03, py_, pz_), OAK), g)
        put(box('PictureCanvas', (.01, pw_, ph_), (-IX + .05, py_, pz_), mat('Canvas%06X' % col, col, .9)), g)
    cyl('ClockFace', .2, .03, (IX - .03, 3.4, FL + 2.1), SASH, verts=20, rot=(0, math.pi / 2, 0))
    put(torus('ClockRim', .2, .02, (IX - .04, 3.4, FL + 2.1), BRASS, rot=(0, math.pi / 2, 0), seg=20, ring=4), g)
    put(box('ClockHands', (.01, .02, .15), (IX - .05, 3.4, FL + 2.15), IRON, rot=(.6, 0, 0)), g)
    put(cone('FernPot', .17, .13, .3, (-IX + .25, IY1 - .5, FL + .15), mat('Terracotta', 0x9A5A3A, .9), verts=12), g)
    put(blob('Fern', [{'co': (-IX + .25 + a * .12, IY1 - .5 + b * .12, FL + .45 + c * .1), 'r': .16} for a, b, c in ((0, 0, 0), (1, 0, -.4), (-1, .5, -.3), (.4, -1, -.2))], EVER, res=.03, ratio=.5), g)
    # ---- textures, then one mesh; the door on its hinge (shop.gd swings ShopDoor)
    print('CAFE_TEXTURED', weather(g, 0.0, 'Cafe'), 'materials')
    join_children(g, 'CafeMesh')
    root = item('Town_cafe', CAFE_X); g.location = (CAFE_X, 0, 0); parent_keep(g, root)
    L0, LW_, DH = CAFE_X + DR[0] + .02, DR[1] - DR[0] - .04, 2.11
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    DL = Mesher()   # a panelled leaf: stiles, rails, a tall glazed upper, a raised panel under it
    for (a_, b_, z0, z1) in ((0, .12, 0, DH), (LW_ - .12, LW_, 0, DH), (0, LW_, DH - .12, DH), (0, LW_, 0, .2), (0, LW_, .78, .9)):
        DL.box((L0 + (a_ + b_) / 2, T / 2, FL + (z0 + z1) / 2), (b_ - a_, .05, z1 - z0))
    DL.box((L0 + LW_ / 2, T / 2 - .03, FL + .49), (LW_ - .34, .02, .44))
    DL.out('DoorLeaf', DOORW, dp)
    put(box('DoorGlass', (LW_ - .24, .02, DH - .12 - .9), (L0 + LW_ / 2, T / 2, FL + (DH - .12 + .9) / 2), GLASS), dp)
    put(ico('DoorKnob', .03, (L0 + LW_ - .1, T / 2 - .05, FL + 1.0), BRASS), dp)
    put(box('DoorPlate', (.05, .01, .2), (L0 + LW_ - .1, T / 2 - .03, FL + 1.02), BRASS), dp)
    put(box('DoorSign', (.3, .01, .12), (L0 + LW_ / 2, T / 2 - .04, FL + 1.55), SASH), dp)
    letters('DoorSignText', 'WELCOME', 'Bungee-Regular.ttf', 1.0, .003, (L0 + LW_ / 2, T / 2 - .047, FL + 1.55), TRM, dp, width=.24, height=.06)
    print('CAFE_DOOR_TEXTURED', weather(dp, CAFE_X, 'Cafe'), 'materials')
    empty('ShopLight', (CAFE_X, 3.0, CH - .5), root); empty('Shopkeeper', (CAFE_X, 5.75, FL), root)
    return g

# ---------------------------------------------------------------- the bakery: walk-in, like the coffee shop (Christian, 2026-12-10)
BAKE_X = 290   # its model's spot in the blend (Town_bakery, shop_bakery.tscn)
def bakery_bld(key, front, f, w, d, seed=1):
    """A two-storey false-front bakery in cream clapboard with rose trim: a glazed bay window full of bread on the left
    under its own little roof, a panelled rose door under a transom, a sash window with gold FRESH BREAD lettering under a
    striped awning, BAKERY on the name board, two lit upstairs windows with window boxes, a pediment, a gilt pretzel hung
    from an iron bracket, a bread crate and a chalk board out front. Inside: terracotta and cream tiles, rose beadboard
    under cream plaster, a beamed ceiling with enamel pendants, a long counter with a glass case of pastries, a cake on a
    stand and the register; behind it 2 m of floor for the baker, then a brick bread oven glowing on the back wall with
    racks of loaves either side; a chalk menu, a little table by the window and flour sacks in the corner."""
    g = empty('BakeBody', (0, 0, 0)); r_ = _r.Random(seed)
    SID, TRM, SASH = mat('BakeSiding', 0xEDE0C6, .8), mat('BakeTrim', 0xC2707E, .7), mat('BakeSash', 0xF6F1E6, .6)
    DOORW, OAK, TOP = mat('BakeDoor', 0x9A4656, .6), mat('BakeOak', 0x6E4A30, .6), mat('BakeTop', 0xEDE6DA, .35)
    WALL, BEAD, BEAM = mat('BakeWall', 0xF1E6CE, .8), mat('BakeBead', 0xC98490, .7), mat('BakeBeam', 0x5A3C26, .7)
    TILE_T, TILE_C, GROUT = mat('BakeTileT', 0xB0603E, .6), mat('BakeTileC', 0xEADFC8, .5), mat('BakeGrout', 0x8E8678, .9)
    BRICK, BRICKD, MORT = mat('BakeBrick', 0x9A4A34, .85), mat('BakeBrickDark', 0x6A3020, .85), mat('BakeMortar', 0xB8AE9C, .95)
    CHALK, CHALKL, IRON = mat('BakeChalk', 0x2B2E2C, .9), mat('ChalkLines', 0xE8E2D4, .9), mat('BakeIron', 0x1E1D1C, .5)
    GILT, ROOFM = metal('BakeGilt', 0xD9A93E, .3), mat('BakeRoof', 0x3A3634, .85)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    EMBER, SHADEM, BULB = glow('OvenEmber', 0xFF7A2A, 3.0, .4), mat('BakeShade', 0xF2ECDF, .35), glow('BakeBulb', 0xFFE2B0, 2.4, .3)
    CRUST, CRUSTD, CRUSTL = mat('BakeCrust', 0xC98A44, .7), mat('BakeCrustDark', 0x8E5226, .7), mat('BakeCrustLight', 0xE2B46A, .7)
    ICING, CHERRY, CREAM = mat('BakeIcing', 0xF8F2EA, .4), mat('BakeCherry', 0xA8142A, .3), mat('BakeCream', 0xF3D9DE, .5)
    SACK, PAPERB = mat('BakeSack', 0xD9CBA8, .95), mat('BakeBag', 0xC9A97A, .9)
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None, parent=None):
        return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), parent or g)
    X2, T, FL = w / 2, .16, FND
    CH, RF, FH = FL + 3.0, FL + 3.4, FL + 5.2   # ceiling, flat roof, the false front's top (a pediment above it)
    IX, IY0, IY1 = X2 - T, T, d - T
    BAY = (-X2 + .5, -.95, FL + .75, FL + 2.35)            # the front's openings (x0, x1, z0, z1)
    DR = (-.55, .45, FL, FL + 2.15); TRAN = (DR[0], DR[1], FL + 2.22, FL + 2.45)
    RW = (.95, X2 - .5, FL + .8, FL + 2.4)
    HOLES = [BAY, (DR[0], DR[1], FL, TRAN[3]), RW]
    def holed(M, y0, y1, x0, x1, z0, z1, holes):
        """A wall along x between y0 and y1, from x0 to x1 and z0 to z1, with rectangular holes (x0, x1, z0, z1)."""
        hs = sorted(h for h in holes if h[1] > x0 and h[0] < x1 and h[3] > z0 and h[2] < z1)
        xs = [x0] + [c for h in hs for c in (max(h[0], x0), min(h[1], x1))] + [x1]
        for a_, b_ in zip(xs[0::2], xs[1::2]):
            if b_ - a_ > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (b_ - a_, y1 - y0, z1 - z0))
        for h in hs:
            a_, b_ = max(h[0], x0), min(h[1], x1)
            if h[2] - z0 > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + h[2]) / 2), (b_ - a_, y1 - y0, h[2] - z0))
            if z1 - h[3] > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (h[3] + z1) / 2), (b_ - a_, y1 - y0, z1 - h[3]))
    # ---- the shell: walls (open at the bay, the door and the window), a floor on a foundation, a flat roof
    W = Mesher()
    holed(W, 0, T, -X2, X2, -.4, FH, HOLES)
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RF - .4) / 2), (T, d, RF + .4))
    W.box((0, d - T / 2, (RF - .4) / 2), (w - 2 * T, T, RF + .4))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), .45, (RF + FH) / 2), (T, .9, FH - RF))   # the false front's returns
    W.out('BakeWalls', SID, g)
    PA = math.atan2(.8, X2 + .1)   # the pediment over the false front
    pv = [(-X2 - .1, y_, FH) for y_ in (-.02, T)] + [(X2 + .1, y_, FH) for y_ in (-.02, T)] + [(0, y_, FH + .8) for y_ in (-.02, T)]
    put(poly('BakePediment', pv, [(0, 2, 4), (1, 5, 3), (0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 1, 0)], SID), g)
    put(box('BakeFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)   # its top under the floor's
    put(box('BakeFloorBase', (2 * IX, IY1 - IY0, .03), (0, d / 2, FL - .015), GROUT), g)
    TT, TC = Mesher(), Mesher(); TS = .3   # tiles 12 mm proud of the grout: closer, floors flickered in town
    for i, x_ in enumerate(np.arange(-IX + TS / 2, IX - .05, TS)):
        for j, y_ in enumerate(np.arange(IY0 + TS / 2, IY1 - .05, TS)):
            (TT if (i + j) % 2 else TC).box((x_, y_, FL + .007), (TS - .012, TS - .012, .01))
    TT.out('BakeTilesT', TILE_T, g); TC.out('BakeTilesC', TILE_C, g)
    put(box('BakeThreshold', (DR[1] - DR[0] + .1, T + .04, .04), ((DR[0] + DR[1]) / 2, T / 2, FL - .01), STONE2), g)
    ST = Mesher()
    ST.box(((DR[0] + DR[1]) / 2, -.2, FL / 2), (DR[1] - DR[0] + .6, .4, FL))
    ST.box(((DR[0] + DR[1]) / 2, -.55, FL / 4), (DR[1] - DR[0] + .9, .3, FL / 2))
    ST.out('BakeSteps', STONE, g)
    SB = Mesher()
    stones(SB, -X2, X2, -.03, -.4, FL, d=.06, rows=3, seed=seed)
    stones(SB, -X2, X2, d + .03, -.4, FL, d=.06, rows=3, seed=seed + 1)
    for sx in (-1, 1): stones(SB, 0, d, sx * (X2 + .03), -.4, FL, axis='y', rows=3, seed=seed + 3 + sx)
    SB.out('BakeFooting', STONE, g)
    put(box('BakeRoof', (w + .1, d - .3, .18), (0, d / 2 + .2, RF + .09), ROOFM), g)
    put(box('BakeRoofSnow', (w - .2, d - .7, .14), (0, d / 2 + .3, RF + .23), SNOW), g)
    CM = Mesher()   # the oven's brick chimney through the roof
    CM.box((0, d - .55, RF + .7), (.6, .5, 1.6)); CM.box((0, d - .55, RF + 1.53), (.72, .62, .08))
    CM.out('BakeChimney', BRICK, g)
    put(box('ChimneySnow', (.66, .56, .06), (0, d - .55, RF + 1.6), SNOW), g)
    # ---- clapboards, cut round the openings; corner boards
    CB = Mesher()
    for z_ in np.arange(FL, FH - .1, .18):
        band = [h for h in HOLES if h[3] > z_ and h[2] < z_ + .17]
        holed(CB, -.025, 0, -X2, X2, z_, z_ + .16, [(h[0] - .1, h[1] + .1, z_ - 1, z_ + 1) for h in band])
        if z_ < RF - .1:
            for sx in (-1, 1): CB.box((sx * (X2 + .0125), d / 2, z_ + .08), (.025, d, .16))
            CB.box((0, d + .0125, z_ + .08), (w, .025, .16))
    CB.out('BakeClapboards', SID, g)
    # ---- rose trim: pilasters, a frieze, the name board, upstairs casings, a cornice with dentils, the pediment's rakes
    TR = Mesher()
    for i, px in enumerate((-X2 + .14, (BAY[1] + DR[0]) / 2, (DR[1] + RW[0]) / 2, X2 - .14)):
        pw = .28 if i in (0, 3) else .3
        TR.box((px, -.05, FL + 1.39), (pw, .1, 2.78)); TR.box((px, -.07, FL + .15), (pw + .08, .14, .3)); TR.box((px, -.07, FL + 2.72), (pw + .08, .14, .1))
    TR.box((0, -.06, FL + 2.98), (w + .06, .12, .16)); TR.box((0, -.09, FL + 3.08), (w + .14, .12, .05))
    put(box('BakeNameBoard', (3.4, .08, .62), (0, -.05, FL + 3.45), TRM, bevel=.02), g)
    put(box('BakeNameEdge', (3.54, .05, .74), (0, -.025, FL + 3.45), SASH, bevel=.01), g)
    letters('BakeNameText', 'BAKERY', 'Ultra-Regular.ttf', 1.0, .03, (0, -.105, FL + 3.47), SASH, g, width=2.4, height=.36)
    TR.box((0, -.14, FH - .12), (w + .34, .3, .2)); TR.box((0, -.18, FH + .02), (w + .44, .38, .08))
    for x_ in np.arange(-X2 - .05, X2 + .1, .22): TR.box((x_, -.24, FH - .27), (.09, .1, .1))
    TR.box((0, -.06, FH - .32), (w + .2, .12, .08))
    for sx in (-1, 1):
        TR.box((sx * (X2 + .1) / 2, -.06, FH + .42), (X2 + .3, .14, .1), rot=(0, sx * PA, 0))
        put(box('RakeSnow', (X2 + .2, .2, .05), (sx * (X2 + .1) / 2, -.04, FH + .5), SNOW, rot=(0, sx * PA, 0)), g)
        TR.box((sx * (X2 + .02), d / 2, (FL + RF) / 2), (.1, d + .04, .06))
    cyl('PedimentRound', .22, .04, (0, -.04, FH + .33), TRM, verts=20, rot=(math.pi / 2, 0, 0))
    cyl('PedimentRoundIn', .15, .02, (0, -.065, FH + .33), SASH, verts=20, rot=(math.pi / 2, 0, 0))
    put(box('CorniceSnow', (w + .36, .4, .08), (0, -.17, FH + .1), SNOW), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -.33, FH - .3) for x_ in np.arange(-X2 - .1, X2 + .1, .26)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    # ---- the sash window and the transom (real glass), two lit upstairs windows with window boxes
    SA, GL = Mesher(), Mesher()
    def sash_window(x0, x1, z0, z1, panes, kick=True):
        ww, wh = x1 - x0, z1 - z0; cx_ = (x0 + x1) / 2
        GL.box((cx_, T / 2, (z0 + z1) / 2), (ww, .02, wh))
        for x_ in (x0 + .035, x1 - .035): SA.box((x_, T / 2, (z0 + z1) / 2), (.07, T - .02, wh))
        for z_ in (z0 + .04, z1 - .035): SA.box((cx_, T / 2, z_), (ww, T - .02, .07))
        mz = z0 + wh * .58
        SA.box((cx_, T / 2 - .02, mz), (ww, .07, .07))
        for k in range(1, panes): SA.box((x0 + ww * k / panes, T / 2, (z0 + z1) / 2), (.07 if panes > 2 else .05, T - .03, wh))
        TR.box((cx_, -.03, z1 + .08), (ww + .2, .06, .14))
        for x_ in (x0 - .05, x1 + .05): TR.box((x_, -.03, (z0 + z1) / 2), (.1, .06, wh))
        if kick:
            TR.box((cx_, -.06, z0 - .03), (ww + .26, .16, .05))
            put(box('SillSnow', (ww + .16, .12, .04), (cx_, -.07, z0 - .005), SNOW), g)
            TR.box((cx_, -.02, (FL + .1 + z0 - .06) / 2), (ww, .04, z0 - .06 - FL - .1))
    sash_window(*RW, 3)
    sash_window(TRAN[0], TRAN[1], TRAN[2], TRAN[3], 1, kick=False)
    for x_ in (DR[0] - .05, DR[1] + .05): TR.box((x_, -.03, (FL + TRAN[3]) / 2), (.1, .06, TRAN[3] - FL))
    TR.box(((DR[0] + DR[1]) / 2, -.03, TRAN[3] + .08), (DR[1] - DR[0] + .2, .06, .14))
    TR.box(((DR[0] + DR[1]) / 2, T / 2, TRAN[2] - .035), (DR[1] - DR[0], T - .02, .07))
    UP = Mesher(); BOXM = Mesher()
    for ux in (-1.9, 1.9):   # upstairs: lit panes set in the false front, white sashes, rose casings, window boxes
        uz0, uz1 = FL + 3.95, FL + 4.75
        put(box('UpstairsGlass', (1.0, .02, uz1 - uz0), (ux, -.035, (uz0 + uz1) / 2), WLIT), g)
        for x_ in (ux - .48, ux, ux + .48): UP.box((x_, -.055, (uz0 + uz1) / 2), (.05, .05, uz1 - uz0))
        for z_ in (uz0 + .02, (uz0 + uz1) / 2, uz1 - .02): UP.box((ux, -.055, z_), (1.0, .05, .05))
        TR.box((ux, -.07, uz1 + .08), (1.24, .08, .12))
        for x_ in (ux - .58, ux + .58): TR.box((x_, -.07, (uz0 + uz1) / 2), (.1, .08, uz1 - uz0 + .1))
        BOXM.box((ux, -.18, uz0 - .1), (1.1, .26, .2))
        put(blob('WindowBoxGreens', [{'co': (ux + a * .34, -.18, uz0 + .03), 'r': .09} for a in (-1, -.3, .4, 1)], EVER, res=.03, ratio=.5), g)
        put(box('WindowBoxSnow', (1.06, .24, .04), (ux, -.18, uz0 + .12), SNOW), g)
    UP.out('UpstairsSashes', SASH, g); BOXM.out('WindowBoxes', OAK, g)
    letters('BakeWindowGold', 'FRESH BREAD', 'Ultra-Regular.ttf', 1.0, .004, ((RW[0] + RW[1]) / 2, T / 2 + .02, FL + 1.95), GILT, g, width=1.7, height=.2)
    letters('BakeWindowGold2', 'CAKES  PIES', 'Bungee-Regular.ttf', 1.0, .004, ((RW[0] + RW[1]) / 2, T / 2 + .02, FL + 1.68), GILT, g, width=1.2, height=.1)
    # ---- the bay window: glass on three sides on a rose base, its own roof under snow, bread on the shelf inside
    x0, x1, z0, z1, BD = BAY[0], BAY[1], BAY[2], BAY[3], .55
    bcx, ww, wh, zm = (x0 + x1) / 2, x1 - x0, z1 - z0, (z0 + z1) / 2
    put(box('BayBase', (ww + .1, BD, z0 - .05), (bcx, -BD / 2, (z0 + .05) / 2), TRM), g)
    for k in range(3): TR.box((x0 + ww * (k + .5) / 3, -BD - .005, (z0 + .1) / 2 + .02), (ww / 3 - .12, .03, z0 - .4))   # raised panels
    put(box('BayShelf', (ww, BD + T + .25, .04), (bcx, (T + .25 - BD) / 2, z0 + .02), OAK), g)
    GL.box((bcx, -BD + .03, zm), (ww - .1, .02, wh - .06))
    for sx in (-1, 1): GL.box((bcx + sx * (ww / 2 - .03), -BD / 2, zm), (.02, BD - .06, wh - .06))
    for (px, py) in ((x0 + .035, -BD + .035), (x1 - .035, -BD + .035), (x0 + .035, -.02), (x1 - .035, -.02)): SA.box((px, py, zm), (.07, .07, wh))
    for k in (1, 2): SA.box((x0 + ww * k / 3, -BD + .03, zm), (.05, .05, wh))
    for z_ in (z0 + .04, z1 - .04, z0 + wh * .62):
        SA.box((bcx, -BD + .03, z_), (ww, .06, .06))
        for sx in (-1, 1): SA.box((bcx + sx * (ww / 2 - .035), -BD / 2, z_), (.06, BD, .06))
    put(box('BayRoof', (ww + .3, .8, .07), (bcx, -.3, z1 + .15), ROOFM, rot=(.35, 0, 0)), g)
    put(box('BayRoofSnow', (ww + .24, .72, .06), (bcx, -.32, z1 + .21), SNOW, rot=(.35, 0, 0)), g)
    TR.box((bcx, -.02, z1 + .32), (ww + .3, .06, .1))
    for k, bx_ in enumerate(np.linspace(x0 + .25, x1 - .25, 5)):   # loaves on the bay shelf: boules and a few baguettes
        put(ico('BayBoule', .12, (bx_, -.25 + .12 * (k % 2), z0 + .1), CRUST if k % 2 else CRUSTD, scale=(1, 1, .62), sub=2), g)
    for k in range(3): cyl('BayBaguette', .035, .55, (x0 + .5 + k * .7, .02, z0 + .09), CRUSTL, verts=8, rot=(0, math.pi / 2, .15 * (k - 1)), r2=.03)
    SA.out('BakeSashes', SASH, g); GL.out('BakeGlass', GLASS, g)
    awning(g, DR[0] - .2, X2 - .2, FL + 2.75, 0xC2707E, n=8, depth=.8)
    # ---- the gilt pretzel on an iron bracket off the left pilaster, above the bay's roof
    BR_ = Mesher(); px_, pz_ = -X2 + .14, FL + 3.3
    BR_.box((px_, -.45, pz_), (.04, .9, .04)); BR_.box((px_, -.3, pz_ - .2), (.03, .45, .03), rot=(.6, 0, 0))
    for k in range(2): BR_.box((px_, -.6 - k * .2, pz_ - .08), (.015, .015, .16))
    BR_.out('PretzelBracket', IRON, g)
    pcx, pcz = px_, pz_ - .42
    put(torus('Pretzel', .2, .05, (pcx, -.7, pcz), GILT, rot=(0, math.pi / 2, 0), seg=20, ring=6), g)
    for sy in (-1, 1): put(torus('PretzelLoop', .11, .045, (pcx, -.7 + sy * .1, pcz + .05), GILT, rot=(0, math.pi / 2, 0), seg=14, ring=6), g)
    put(box('PretzelTwist', (.05, .3, .05), (pcx, -.7, pcz - .1), GILT, rot=(.7, 0, 0)), g)
    # ---- out front: a bread crate and a chalk board, drifts
    put(box('BreadCrate', (.6, .4, .35), (2.6, -.95, .18), mat('Crate', 0xA77A4E, .8)), g)
    for k in range(3): cyl('CrateLoaf', .045, .5, (2.45 + k * .15, -.95, .42), CRUSTL, verts=8, rot=(math.pi / 2 - .3, 0, 0), r2=.035)
    put(box('CrateSnow', (.56, .36, .03), (2.6, -.95, .37), SNOW), g)
    aboard(g, -2.0, -1.15)
    put(blob('Drift', [{'co': (sx * (X2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    # ---- inside: rose beadboard, cream plaster, a beamed ceiling
    IN, WS, WB = Mesher(), Mesher(), Mesher()
    holed(IN, T, T + .015, -IX, IX, FL + 1.0, CH, HOLES)
    holed(WS, T, T + .02, -IX, IX, FL, FL + 1.0, HOLES)
    for sx in (-1, 1):
        IN.box((sx * (IX - .0075), d / 2, (FL + 1.0 + CH) / 2), (.015, IY1 - IY0, CH - FL - 1.0))
        WS.box((sx * (IX - .01), d / 2, FL + .5), (.02, IY1 - IY0, 1.0))
        for y_ in np.arange(IY0 + .1, IY1 - .05, .1): WB.box((sx * (IX - .024), y_, FL + .5), (.008, .012, .98))
        WB.box((sx * (IX - .03), d / 2, FL + 1.02), (.05, IY1 - IY0, .05)); WB.box((sx * (IX - .025), d / 2, FL + .05), (.04, IY1 - IY0, .1))
    IN.box((0, IY1 - .0075, (FL + 1.0 + CH) / 2), (2 * IX, .015, CH - FL - 1.0))
    WS.box((0, IY1 - .01, FL + .5), (2 * IX, .02, 1.0))
    for x_ in np.arange(-IX + .1, IX - .05, .1):
        WB.box((x_, IY1 - .024, FL + .5), (.012, .008, .98))
        if not any(h[0] - .02 < x_ < h[1] + .02 for h in HOLES): WB.box((x_, T + .024, FL + .5), (.012, .008, .98))
    WB.box((0, IY1 - .03, FL + 1.02), (2 * IX, .05, .05)); WB.box((0, IY1 - .025, FL + .05), (2 * IX, .04, .1))
    IN.out('BakeWallIn', WALL, g); WS.out('BakeWainscot', BEAD, g); WB.out('BakeBeads', TRM, g)
    put(box('BakeCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), WALL), g)
    BM = Mesher()
    for y_ in np.arange(IY0 + .7, IY1 - .3, 1.2): BM.box((0, y_, CH - .08), (2 * IX, .14, .16))
    BM.out('BakeBeams', BEAM, g)
    # ---- the counter: oak with rose panels, a cream top, a glass case of pastries, a cake on a stand, the register
    CX0, CX1, CY0, CY1, CTOP = -2.7, 1.5, 3.0, 3.65, FL + .95
    put(box('BakeCounter', (CX1 - CX0, CY1 - CY0, CTOP - FL), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, (FL + CTOP) / 2), OAK), g)
    put(box('BakeCounterTop', (CX1 - CX0 + .08, CY1 - CY0 + .08, .04), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, CTOP + .02), TOP, bevel=.008), g)
    CP = Mesher()
    for x_ in np.arange(CX0 + .35, CX1 - .2, .6): CP.box((x_, CY0 - .012, FL + .5), (.46, .025, .6))
    CP.box(((CX0 + CX1) / 2, CY0 - .015, FL + .06), (CX1 - CX0, .03, .12))
    CP.out('BakeCounterPanels', TRM, g)
    ez = CTOP + .04; cx0, cx1, cy_ = CX0 + .15, CX0 + 2.35, (CY0 + CY1) / 2   # the glass case
    put(box('CaseBase', (cx1 - cx0, CY1 - CY0 - .1, .06), ((cx0 + cx1) / 2, cy_, ez + .03), OAK), g)
    put(box('CaseGlass', (cx1 - cx0 - .04, CY1 - CY0 - .14, .46), ((cx0 + cx1) / 2, cy_, ez + .29), GLASS), g)
    put(box('CaseShelf', (cx1 - cx0 - .08, CY1 - CY0 - .18, .015), ((cx0 + cx1) / 2, cy_, ez + .27), GLASS), g)
    CF = Mesher()
    for sx in (-1, 1):
        for sy in (-1, 1): CF.box(((cx0 + cx1) / 2 + sx * ((cx1 - cx0) / 2 - .02), cy_ + sy * ((CY1 - CY0 - .1) / 2 - .02), ez + .29), (.025, .025, .46))
    CF.box(((cx0 + cx1) / 2, cy_, ez + .53), (cx1 - cx0, CY1 - CY0 - .1, .025))
    CF.out('CaseFrame', GILT, g)
    for k, x_ in enumerate(np.linspace(cx0 + .2, cx1 - .2, 7)):   # croissants below, cinnamon rolls and cupcakes on the shelf
        a_ = .3 * (k % 2 - .5)
        put(ico('Croissant', .05, (x_, cy_ - .07, ez + .1), CRUST, scale=(1.3, .8, .6), rot=(0, 0, a_)), g)
        for sx in (-1, 1): put(ico('CroissantHorn', .03, (x_ + sx * .07 * math.cos(a_), cy_ - .07 + sx * .07 * math.sin(a_) + .016, ez + .09), CRUST, scale=(1.4, .8, .7), rot=(0, 0, a_ - sx * .5)), g)
        if k % 2:
            put(torus('CinnamonRoll', .045, .022, (x_, cy_ + .06, ez + .3), CRUSTD, seg=12, ring=5), g)
            cyl('RollIcing', .04, .008, (x_, cy_ + .06, ez + .325), ICING, verts=10)
        else:
            cyl('CupcakeCup', .032, .04, (x_, cy_ + .06, ez + .3), CREAM, verts=10, r2=.038)
            put(ico('CupcakeTop', .042, (x_, cy_ + .06, ez + .34), ICING, scale=(1, 1, .75), sub=1), g)
            put(ico('CupcakeCherry', .012, (x_, cy_ + .06, ez + .375), CHERRY, sub=1), g)
    kx = .55   # a layer cake on a stand
    cyl('CakeStandFoot', .07, .02, (kx, cy_, ez + .01), GILT, verts=14); cyl('CakeStandStem', .02, .16, (kx, cy_, ez + .1), GILT, verts=8)
    cyl('CakeStandPlate', .2, .015, (kx, cy_, ez + .185), GILT, verts=18)
    cyl('Cake', .15, .16, (kx, cy_, ez + .27), CREAM, verts=18); cyl('CakeTop', .152, .02, (kx, cy_, ez + .355), ICING, verts=18)
    for k in range(8): put(ico('CakeCherry', .016, (kx + .11 * math.cos(k * math.tau / 8), cy_ + .11 * math.sin(k * math.tau / 8), ez + .375), CHERRY, sub=1), g)
    cash_register(g, CX1 - .4, cy_, CTOP + .04)
    cyl('CounterBell', .035, .03, (CX1 - .85, CY0 + .12, ez + .015), GILT, verts=12, r2=.01)
    for k in range(4): put(box('PaperBag', (.16, .1, .02), (1.0, cy_ + .08, ez + .01 + k * .02), PAPERB, rot=(0, 0, .1 * k)), g)
    # ---- the back wall: a brick bread oven with an arched mouth glowing, racks of loaves either side
    OX, OY0, OH = 1.3, IY1 - .95, FL + 2.3
    put(box('OvenMortar', (2 * OX, IY1 - OY0, OH - FL), (0, (OY0 + IY1) / 2, (FL + OH) / 2), MORT), g)
    BK = Mesher(); BD_ = Mesher()   # bricks a hair proud of the mortar on the front and both sides
    for row, z_ in enumerate(np.arange(FL + .04, OH - .03, .075)):
        off = .11 * (row % 2)
        for x_ in np.arange(-OX + .06 + off, OX - .05, .22):
            mouth = abs(x_) < .62 and FL + .72 < z_ < FL + 1.92
            if not mouth: (BD_ if r_.random() < .2 else BK).box((x_, OY0 - .006, z_), (.2, .012, .062))
        for sx in (-1, 1):
            for y_ in np.arange(OY0 + .12 + off, IY1 - .05, .22): BK.box((sx * (OX + .006), y_, z_), (.012, .2, .062))
    BK.out('OvenBricks', BRICK, g); BD_.out('OvenBricksDark', BRICKD, g)
    put(box('OvenMouthDark', (.9, .02, .55), (0, OY0 - .005, FL + 1.06), BRICKD), g)
    put(box('OvenEmbers', (.8, .02, .3), (0, OY0 - .012, FL + .95), EMBER), g)
    cyl('OvenMouthArch', .45, .02, (0, OY0 - .008, FL + 1.33), BRICKD, verts=20, rot=(math.pi / 2, 0, 0))
    cyl('OvenGlowArch', .36, .02, (0, OY0 - .014, FL + 1.25), EMBER, verts=20, rot=(math.pi / 2, 0, 0))
    VS = Mesher()   # the arch's voussoirs
    for k in range(9):
        a_ = math.pi * k / 8; VS.box((.52 * math.cos(a_), OY0 - .02, FL + 1.33 + .52 * math.sin(a_)), (.08, .03, .14), rot=(0, -(a_ - math.pi / 2), 0))
    VS.out('OvenArch', BRICKD, g)
    put(box('OvenLedge', (1.5, .28, .06), (0, OY0 - .12, FL + .78), STONE2), g)
    put(box('OvenHood', (2 * OX + .1, .12, .1), (0, OY0 - .03, OH + .02), BEAM), g)
    put(box('OvenBreast', (1.4, IY1 - OY0 - .3, CH - OH), (0, (OY0 + .3 + IY1) / 2, (OH + CH) / 2), BRICK), g)
    for k in range(3): put(ico('LedgeBoule', .1, (-.45 + k * .45, OY0 - .14, FL + .86), CRUSTD, scale=(1, 1, .6), sub=2), g)
    PL = Mesher()   # the baker's peel leaning on the oven
    PL.box((OX + .2, OY0 - .05, FL + .9), (.03, .03, 1.8), rot=(0, .12, 0)); PL.box((OX + .3, OY0 - .05, FL + .12), (.3, .015, .24), rot=(0, .12, 0))
    PL.out('Peel', OAK, g)
    RK = Mesher()
    for (ra, rb) in ((-IX + .05, -OX - .15), (OX + .45, IX - .05)):
        for x_ in (ra + .03, rb - .03):
            for y_ in (IY1 - .38, IY1 - .04): RK.box((x_, y_, FL + 1.0), (.04, .04, 2.0))
        for z_ in (FL + .3, FL + .75, FL + 1.2, FL + 1.65): RK.box(((ra + rb) / 2, IY1 - .21, z_), (rb - ra, .4, .03))
        for z_ in (FL + .3, FL + .75, FL + 1.2, FL + 1.65):
            for k, x_ in enumerate(np.arange(ra + .18, rb - .12, .26)):
                if (k + int(z_ * 10)) % 3 == 0:
                    for q in range(3): cyl('RackBaguette', .03, .32, (x_ - .05 + q * .05, IY1 - .21, z_ + .045), CRUSTL, verts=8, rot=(math.pi / 2, 0, 0), r2=.025)
                else: put(ico('RackBoule', .1, (x_, IY1 - .21, z_ + .075), CRUST if (k + int(z_ * 10)) % 3 == 1 else CRUSTD, scale=(1.1, 1, .65), sub=2), g)
    RK.out('BreadRacks', OAK, g)
    for (sx_, sy_, sz_, lie) in ((IX - .3, 4.25, 0, False), (IX - .3, 4.8, 0, False), (IX - .32, 4.52, .5, True)):   # flour sacks in the corner behind the counter
        if lie:
            put(blob('FlourSack', [{'co': (sx_, sy_ + a * .16, FL + sz_ + .1), 'r': .14, 'size': (1.5, 1.2, .8)} for a in (-1, 0, 1)], SACK, res=.03, ratio=.5), g)
            continue
        put(blob('FlourSack', [{'co': (sx_ + a * .07, sy_ + b * .06, FL + .12 + c * .16), 'r': .13, 'size': (1.2, 1.0, 1.0)} for a in (-1, 1) for b in (-1, 1) for c in (0, 1)], SACK, res=.03, ratio=.5), g)
        cyl('SackNeck', .05, .12, (sx_, sy_, FL + .5), SACK, verts=8, r2=.07)
        put(torus('SackTie', .055, .012, (sx_, sy_, FL + .47), mat('Twine', 0x8E6A3E, .9), seg=10, ring=4), g)
    # ---- the customers' side: a chalk menu, a little table and two chairs by the window, pendants
    MB = (-IX + .02, 2.0, FL + 1.85)
    put(box('BakeMenu', (.03, 1.3, .9), MB, CHALK), g)
    MF = Mesher()
    for z_ in (MB[2] - .46, MB[2] + .46): MF.box((MB[0] + .01, MB[1], z_), (.05, 1.4, .05))
    for y_ in (MB[1] - .68, MB[1] + .68): MF.box((MB[0] + .01, y_, MB[2]), (.05, .05, .96))
    MF.out('BakeMenuFrame', OAK, g)
    letters('BakeMenuTitle', 'FROM THE OVEN', 'Bungee-Regular.ttf', 1.0, .004, (MB[0] + .02, MB[1], MB[2] + .3), CHALKL, g, width=1.0, height=.1, turn=math.pi / 2)
    for k, (it_, pr_) in enumerate((('CINNAMON ROLL', '2'), ('LOAF OF BREAD', '4'), ('BOX OF COOKIES', '9'))):
        letters('BakeMenuItem%d' % k, it_, 'Bungee-Regular.ttf', 1.0, .004, (MB[0] + .02, MB[1] - .12, MB[2] + .08 - k * .16), CHALKL, g, height=.065, turn=math.pi / 2)
        letters('BakeMenuPrice%d' % k, pr_, 'Bungee-Regular.ttf', 1.0, .004, (MB[0] + .02, MB[1] + .5, MB[2] + .08 - k * .16), CHALKL, g, height=.065, turn=math.pi / 2)
    tx, ty = 2.45, 1.35
    cyl('BakeTableTop', .38, .04, (tx, ty, FL + .74), TOP, verts=18); cyl('BakeTablePost', .03, .7, (tx, ty, FL + .38), IRON, verts=8)
    cyl('BakeTableFoot', .22, .04, (tx, ty, FL + .02), IRON, verts=12, r2=.18)
    cyl('TablePlate', .1, .01, (tx - .1, ty - .05, FL + .765), ICING, verts=14)
    put(torus('TableRoll', .04, .02, (tx - .1, ty - .05, FL + .79), CRUSTD, seg=12, ring=5), g)
    for (cx_, cy2, face) in ((tx - .62, ty, 0.0), (tx + .62, ty, math.pi)):
        cyl('ChairSeat', .2, .04, (cx_, cy2, FL + .46), OAK, verts=14)
        CL = Mesher()
        for a_ in (.6, 2.2, 3.8, 5.4): CL.box((cx_ + .15 * math.cos(a_), cy2 + .15 * math.sin(a_), FL + .22), (.025, .025, .45))
        CL.out('ChairLegs', OAK, g)
        bx_, by_ = cx_ - .17 * math.cos(face), cy2 - .17 * math.sin(face)
        put(torus('ChairBack', .17, .014, (bx_, by_, FL + .66), OAK, rot=(math.pi / 2, 0, face + math.pi / 2), seg=16, ring=4), g)
        for q in (-1, 0, 1): put(box('ChairSpindle', (.014, .014, .32 - .06 * abs(q)), (bx_ - q * .07 * math.sin(face), by_ + q * .07 * math.cos(face), FL + .66), OAK), g)
    for (lx, ly) in ((-1.6, 1.7), (1.2, 1.7), (-1.6, 3.3), (.2, 3.3), (0, 4.9)):
        put(box('PendantCord', (.01, .01, .5), (lx, ly, CH - .25), IRON), g)
        cyl('PendantShade', .05, .14, (lx, ly, CH - .57), SHADEM, verts=14, r2=.2)
        put(ico('PendantBulb', .045, (lx, ly, CH - .65), BULB, sub=1), g)
    # ---- textures, then one mesh; the door on its hinge (shop.gd swings ShopDoor)
    print('BAKERY_TEXTURED', weather(g, 0.0, 'Bake'), 'materials')
    join_children(g, 'BakeMesh')
    root = item('Town_bakery', BAKE_X); g.location = (BAKE_X, 0, 0); parent_keep(g, root)
    L0, LW_, DH = BAKE_X + DR[0] + .02, DR[1] - DR[0] - .04, 2.11
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    DL = Mesher()
    for (a_, b_, z0_, z1_) in ((0, .12, 0, DH), (LW_ - .12, LW_, 0, DH), (0, LW_, DH - .12, DH), (0, LW_, 0, .2), (0, LW_, .78, .9)):
        DL.box((L0 + (a_ + b_) / 2, T / 2, FL + (z0_ + z1_) / 2), (b_ - a_, .05, z1_ - z0_))
    DL.box((L0 + LW_ / 2, T / 2 - .03, FL + .49), (LW_ - .34, .02, .44))
    DL.out('DoorLeaf', DOORW, dp)
    put(box('DoorGlass', (LW_ - .24, .02, DH - .12 - .9), (L0 + LW_ / 2, T / 2, FL + (DH - .12 + .9) / 2), GLASS), dp)
    put(ico('DoorKnob', .03, (L0 + LW_ - .1, T / 2 - .05, FL + 1.0), GILT), dp)
    put(box('DoorPlate', (.05, .01, .2), (L0 + LW_ - .1, T / 2 - .03, FL + 1.02), GILT), dp)
    put(torus('DoorWreath', .17, .045, (L0 + LW_ / 2, T / 2 - .06, FL + 1.55), EVER, rot=(math.pi / 2, 0, 0), seg=16, ring=6), dp)
    put(box('DoorWreathBow', (.12, .03, .07), (L0 + LW_ / 2, T / 2 - .1, FL + 1.4), mat('Bow', 0xB0302A, .6)), dp)
    print('BAKERY_DOOR_TEXTURED', weather(dp, BAKE_X, 'Bake'), 'materials')
    empty('ShopLight', (BAKE_X, 2.5, CH - .5), root); empty('Shopkeeper', (BAKE_X - .6, 4.6, FL), root)
    return g

GRO_X = 320   # its model's spot in the blend (Town_grocery, shop_grocery.tscn)
def grocery_bld(key, front, f, w, d, seed=1):
    """A false-front corner grocery in mustard clapboard with green trim, walk-in like the bakery: two big display windows
    of real glass either side of a green door under a transom, FRESH PRODUCE and GROCERIES in gold on the glass, a green and
    cream striped awning the width of the front over two crate stands of apples, oranges and cabbages, GROCERY on the name
    board, a red apple on the parapet, a wall lantern, a bushel of apples and a chalk board. Inside: a green and cream
    checker floor, cream beadboard under sage plaster, a beamed ceiling with schoolhouse globes, canned goods up the left
    wall, two low aisles of tins, boxes and jars, an enamel cooler of milk and cheese on the right, a produce stand under
    the right window, potatoes, a pickle barrel and flour sacks; at the back a long oak counter with the register, a brass
    scale, candy jars and a paper roll, 1.9 m of floor behind it for the grocer and shelves of stock up the back wall."""
    g = empty('GroBody', (0, 0, 0)); r_ = _r.Random(seed)
    SID, TRM, SASH = mat('GroSiding', 0xD8B76A, .8), mat('GroTrim', 0x3E6A48, .7), mat('GroSash', 0xF2ECDC, .6)
    DOORW, OAK, TOP = mat('GroDoor', 0x2F5A3C, .6), mat('GroOak', 0x6E4A30, .6), mat('GroTop', 0x8A6038, .45)
    WALL, BEAD, BEAM, SHELF = mat('GroWall', 0xC9D2B4, .8), mat('GroBead', 0xEDE6D2, .7), mat('GroBeam', 0x5A3C26, .7), mat('GroShelf', 0x8E6A44, .7)
    LINO_G, LINO_C, GROUT = mat('GroLinoG', 0x3E5E46, .55), mat('GroLinoC', 0xE6DCC2, .5), mat('GroGrout', 0x7E786C, .9)
    CHALK, CHALKL, IRON = mat('GroChalk', 0x2B2E2C, .9), mat('ChalkLines', 0xE8E2D4, .9), mat('GroIron', 0x1E1D1C, .5)
    GILT, ROOFM = metal('GroGilt', 0xD9A93E, .3), mat('GroRoof', 0x3A3634, .85)
    ENAMEL, COOLIN = mat('GroEnamel', 0xF1EEE6, .35), glow('GroCoolerLight', 0xDCEBF2, .9, .3)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    SHADEM, BULB = glow('GroGlobe', 0xFFF2D8, 1.8, .3), glow('GroBulb', 0xFFE2B0, 2.4, .3)
    APPLE, ORANGE, CABB = mat('AppleRed', 0xB8322E, .5), mat('Orange', 0xE08A2E, .55), mat('Cabbage', 0x7FA35A, .7)
    POTATO, PICKLE, MILK = mat('GroPotato', 0xB08A5A, .9), mat('GroPickle', 0x5E7A34, .6), mat('GroMilk', 0xF6F4EE, .3)
    CHEESE, SACK, PAPERB = mat('GroCheese', 0xE8B84A, .6), mat('GroSack', 0xD9CBA8, .95), mat('GroBag', 0xC9A97A, .9)
    CRATEW, BASKET, JARG = mat('CrateWood', 0xA77A4E, .8), mat('Basket', 0xC79A5C, .8), mat('ClearGlassJar', 0xB8CCC4, .15)   # shop.gd: see-through
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None, parent=None):
        return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), parent or g)
    X2, T, FL = w / 2, .16, FND
    CH, RF, FH = FL + 3.0, FL + 3.4, FL + 4.5   # ceiling, flat roof, the false front's top
    IX, IY0, IY1 = X2 - T, T, d - T
    LW = (-X2 + .45, -.95, FL + .55, FL + 2.4)          # the front's openings (x0, x1, z0, z1)
    DR = (-.5, .5, FL, FL + 2.15); TRAN = (DR[0], DR[1], FL + 2.22, FL + 2.45)
    RW = (.95, X2 - .45, FL + .55, FL + 2.4)
    HOLES = [LW, (DR[0], DR[1], FL, TRAN[3]), RW]
    def holed(M, y0, y1, x0, x1, z0, z1, holes):
        """A wall along x between y0 and y1, from x0 to x1 and z0 to z1, with rectangular holes (x0, x1, z0, z1)."""
        hs = sorted(h for h in holes if h[1] > x0 and h[0] < x1 and h[3] > z0 and h[2] < z1)
        xs = [x0] + [c for h in hs for c in (max(h[0], x0), min(h[1], x1))] + [x1]
        for a_, b_ in zip(xs[0::2], xs[1::2]):
            if b_ - a_ > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (b_ - a_, y1 - y0, z1 - z0))
        for h in hs:
            a_, b_ = max(h[0], x0), min(h[1], x1)
            if h[2] - z0 > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + h[2]) / 2), (b_ - a_, y1 - y0, h[2] - z0))
            if z1 - h[3] > 1e-3: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (h[3] + z1) / 2), (b_ - a_, y1 - y0, z1 - h[3]))
    # ---- the shell: walls (open at the two windows and the door), a floor on a foundation, a flat roof
    W = Mesher()
    holed(W, 0, T, -X2, X2, -.4, FH, HOLES)
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RF - .4) / 2), (T, d, RF + .4))
    W.box((0, d - T / 2, (RF - .4) / 2), (w - 2 * T, T, RF + .4))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), .45, (RF + FH) / 2), (T, .9, FH - RF))   # the false front's returns
    W.out('GroWalls', SID, g)
    put(box('GroFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)
    put(box('GroFloorBase', (2 * IX, IY1 - IY0, .03), (0, d / 2, FL - .015), GROUT), g)
    TG, TC = Mesher(), Mesher(); TS = .4   # linoleum squares 12 mm proud of the base, as the bakery's tiles
    for i, x_ in enumerate(np.arange(-IX + TS / 2, IX - .05, TS)):
        for j, y_ in enumerate(np.arange(IY0 + TS / 2, IY1 - .05, TS)):
            sx_ = min(TS, IX - (x_ - TS / 2)) if x_ + TS / 2 > IX else TS; sy_ = min(TS, IY1 - (y_ - TS / 2)) if y_ + TS / 2 > IY1 else TS
            (TG if (i + j) % 2 else TC).box((x_ - (TS - sx_) / 2, y_ - (TS - sy_) / 2, FL + .007), (sx_ - .008, sy_ - .008, .01))
    TG.out('GroLinoG', LINO_G, g); TC.out('GroLinoC', LINO_C, g)
    put(box('GroThreshold', (DR[1] - DR[0] + .1, T + .04, .04), ((DR[0] + DR[1]) / 2, T / 2, FL - .01), STONE2), g)
    ST = Mesher()
    ST.box(((DR[0] + DR[1]) / 2, -.2, FL / 2), (DR[1] - DR[0] + .7, .4, FL))
    ST.box(((DR[0] + DR[1]) / 2, -.55, FL / 4), (DR[1] - DR[0] + 1.0, .3, FL / 2))
    ST.out('GroSteps', STONE, g)
    SB = Mesher()
    stones(SB, -X2, X2, -.03, -.4, FL, d=.06, rows=3, seed=seed)
    stones(SB, -X2, X2, d + .03, -.4, FL, d=.06, rows=3, seed=seed + 1)
    for sx in (-1, 1): stones(SB, 0, d, sx * (X2 + .03), -.4, FL, axis='y', rows=3, seed=seed + 3 + sx)
    SB.out('GroFooting', STONE, g)
    put(box('GroRoof', (w + .1, d - .3, .18), (0, d / 2 + .2, RF + .09), ROOFM), g)
    put(box('GroRoofSnow', (w - .2, d - .7, .14), (0, d / 2 + .3, RF + .23), SNOW), g)
    chimney(g, X2 - 1.2, d - .8, RF, RF + 1.3, w=.55, seed=seed + 7)   # the stovepipe's brick flue at the back
    # ---- clapboards, cut round the openings; corner boards
    CB = Mesher()
    for z_ in np.arange(FL, FH - .1, .18):
        band = [h for h in HOLES if h[3] > z_ and h[2] < z_ + .17]
        holed(CB, -.025, 0, -X2, X2, z_, z_ + .16, [(h[0] - .1, h[1] + .1, z_ - 1, z_ + 1) for h in band])
        if z_ < RF - .1:
            for sx in (-1, 1): CB.box((sx * (X2 + .0125), d / 2, z_ + .08), (.025, d, .16))
            CB.box((0, d + .0125, z_ + .08), (w, .025, .16))
    CB.out('GroClapboards', SID, g)
    # ---- green trim: pilasters, a frieze, the name board, a bracketed cornice
    TR = Mesher()
    for i, px in enumerate((-X2 + .14, (LW[1] + DR[0]) / 2, (DR[1] + RW[0]) / 2, X2 - .14)):
        pw = .28 if i in (0, 3) else .3
        TR.box((px, -.05, FL + 1.39), (pw, .1, 2.78)); TR.box((px, -.07, FL + .15), (pw + .08, .14, .3)); TR.box((px, -.07, FL + 2.72), (pw + .08, .14, .1))
    TR.box((0, -.06, FL + 2.98), (w + .06, .12, .16)); TR.box((0, -.09, FL + 3.08), (w + .14, .12, .05))
    put(box('GroNameBoard', (4.6, .08, .66), (0, -.05, FL + 3.45), TRM, bevel=.02), g)
    put(box('GroNameEdge', (4.76, .05, .8), (0, -.025, FL + 3.45), SASH, bevel=.01), g)
    letters('GroNameText', 'GROCERY', 'Ultra-Regular.ttf', 1.0, .03, (0, -.105, FL + 3.47), SASH, g, width=3.6, height=.4)
    TR.box((0, -.14, FH - .12), (w + .34, .3, .2)); TR.box((0, -.18, FH + .02), (w + .44, .38, .08))
    for x_ in np.arange(-X2 + .1, X2, .55): TR.box((x_, -.2, FH - .34), (.08, .22, .24))   # cornice brackets
    TR.box((0, -.06, FH - .3), (w + .2, .12, .08))
    for sx in (-1, 1): TR.box((sx * (X2 + .02), d / 2, (FL + RF) / 2), (.1, d + .04, .06))
    put(box('CorniceSnow', (w + .36, .4, .08), (0, -.17, FH + .1), SNOW), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -.33, FH - .3) for x_ in np.arange(-X2 - .1, X2 + .1, .26)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    for sx in (-1, 1):   # a red apple on a green disc either side of the name board
        ax_ = sx * 3.05
        cyl('AppleDisc', .27, .05, (ax_, -.05, FL + 3.45), TRM, verts=24, rot=(math.pi / 2, 0, 0))
        cyl('AppleDiscEdge', .31, .03, (ax_, -.02, FL + 3.45), SASH, verts=24, rot=(math.pi / 2, 0, 0))
        put(ico('BoardApple', .17, (ax_, -.1, FL + 3.42), APPLE, scale=(1.05, .45, .95), sub=2), g)
        put(box('BoardAppleStem', (.025, .03, .09), (ax_, -.13, FL + 3.6), mat('Stem', 0x4A3426, .8)), g)
        put(ico('BoardAppleLeaf', .05, (ax_ + .06, -.13, FL + 3.62), mat('Leaf', 0x5E8A3E, .6), scale=(1.4, .4, .6), rot=(0, -.6, 0), sub=1), g)
    # ---- the display windows and the transom (real glass), mullions, kick panels, gold lettering
    SA, GL = Mesher(), Mesher()
    def shop_window(x0, x1, z0, z1, panes, kick=True):
        ww, wh = x1 - x0, z1 - z0; cx_ = (x0 + x1) / 2
        GL.box((cx_, T / 2, (z0 + z1) / 2), (ww, .02, wh))
        for x_ in (x0 + .035, x1 - .035): SA.box((x_, T / 2, (z0 + z1) / 2), (.07, T - .02, wh))
        for z_ in (z0 + .04, z1 - .035): SA.box((cx_, T / 2, z_), (ww, T - .02, .07))
        if kick: SA.box((cx_, T / 2, z0 + wh * .78), (ww, T - .03, .06))   # a transom bar across the top of a display window
        for k in range(1, panes): SA.box((x0 + ww * k / panes, T / 2, (z0 + z1) / 2), (.06, T - .03, wh))
        TR.box((cx_, -.03, z1 + .08), (ww + .2, .06, .14))
        for x_ in (x0 - .05, x1 + .05): TR.box((x_, -.03, (z0 + z1) / 2), (.1, .06, wh))
        if kick:
            TR.box((cx_, -.06, z0 - .03), (ww + .26, .16, .05))
            put(box('SillSnow', (ww + .16, .12, .04), (cx_, -.07, z0 - .005), SNOW), g)
            TR.box((cx_, -.02, (FL + .1 + z0 - .06) / 2), (ww, .04, z0 - .06 - FL - .1))
            for k in range(2): TR.box((x0 + ww * (k + .5) / 2, -.045, (FL + .1 + z0 - .06) / 2), (ww / 2 - .16, .02, z0 - FL - .32))
    shop_window(*LW, 2); shop_window(*RW, 2)
    shop_window(TRAN[0], TRAN[1], TRAN[2], TRAN[3], 1, kick=False)
    for x_ in (DR[0] - .05, DR[1] + .05): TR.box((x_, -.03, (FL + TRAN[3]) / 2), (.1, .06, TRAN[3] - FL))
    TR.box(((DR[0] + DR[1]) / 2, -.03, TRAN[3] + .08), (DR[1] - DR[0] + .2, .06, .14))
    TR.box(((DR[0] + DR[1]) / 2, T / 2, TRAN[2] - .035), (DR[1] - DR[0], T - .02, .07))
    SA.out('GroSashes', SASH, g); GL.out('GroGlass', GLASS, g); TR.out('GroTrimWork', TRM, g)
    letters('GroWindowGold', 'FRESH PRODUCE', 'Ultra-Regular.ttf', 1.0, .004, ((LW[0] + LW[1]) / 2, T / 2 + .02, FL + 1.55), GILT, g, width=1.9, height=.2)
    letters('GroWindowGold2', 'GROCERIES', 'Ultra-Regular.ttf', 1.0, .004, ((RW[0] + RW[1]) / 2, T / 2 + .02, FL + 1.55), GILT, g, width=1.9, height=.2)
    letters('GroWindowGold3', 'DRY GOODS  DAIRY', 'Bungee-Regular.ttf', 1.0, .004, ((RW[0] + RW[1]) / 2, T / 2 + .02, FL + 1.3), GILT, g, width=1.5, height=.09)
    awning(g, -X2 + .2, X2 - .2, FL + 2.75, 0x3E6A48, n=14, depth=1.0)
    lantern(g, DR[1] + .45, -.02, FL + 2.0)
    wreath(g, 0, -.12, TRAN[3] + .3, r=.17)
    # ---- out front under the awning: two slanted crate stands of produce, a bushel of apples, a chalk board, drifts
    C, fruit = Mesher(), {'apple': [], 'orange': [], 'cabbage': []}
    for sx, kinds in ((-1, ('apple', 'orange')), (1, ('cabbage', 'apple'))):
        cx0 = sx * (X2 - 1.45)
        C.box((cx0, -.55, FL + .1), (1.6, .62, .04), rot=(-.25, 0, 0))
        for lx in (-.7, .7):
            for ly in (-.25, .2): C.box((cx0 + lx, -.55 + ly, (FL + .1) / 2 + (ly > 0) * .03), (.05, .05, FL + .1 + (ly > 0) * .06))
        for j, kind in enumerate(kinds):
            ccx = cx0 + (j - .5) * .76; zb = FL + .2
            crate(C, ccx, -.56, zb + .08, w=.7, d=.5, h=.16)
            for q in range(16):
                fy = r_.uniform(-.17, .17)
                fruit[kind].append((ccx + r_.uniform(-.27, .27), -.56 + fy, zb + .14 - fy * .25 + r_.uniform(0, .03)))
    C.out('ProduceStand', CRATEW, g)
    for kind, m, r in (('apple', APPLE, .045), ('orange', ORANGE, .045), ('cabbage', CABB, .07)):
        put(blob(kind.title() + 's', [{'co': q, 'r': r} for q in fruit[kind]], m, res=.012, ratio=.6), g)
    cyl('Bushel', .2, .32, (X2 - .35, -1.3, .16), BASKET, verts=12, r2=.26)
    put(blob('BushelApples', [{'co': (X2 - .35 + r_.uniform(-.12, .12), -1.3 + r_.uniform(-.12, .12), .33), 'r': .05} for _ in range(9)], APPLE, res=.012, ratio=.6), g)
    aboard(g, -X2 + .4, -1.4)
    put(blob('Drift', [{'co': (sx * (X2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    # ---- inside: cream beadboard, sage plaster, a beamed ceiling, schoolhouse globes
    IN, WS, WB = Mesher(), Mesher(), Mesher()
    holed(IN, T, T + .015, -IX, IX, FL + 1.0, CH, HOLES)
    holed(WS, T, T + .02, -IX, IX, FL, FL + 1.0, HOLES)
    for sx in (-1, 1):
        IN.box((sx * (IX - .0075), d / 2, (FL + 1.0 + CH) / 2), (.015, IY1 - IY0, CH - FL - 1.0))
        WS.box((sx * (IX - .01), d / 2, FL + .5), (.02, IY1 - IY0, 1.0))
        for y_ in np.arange(IY0 + .1, IY1 - .05, .1): WB.box((sx * (IX - .024), y_, FL + .5), (.008, .012, .98))
        WB.box((sx * (IX - .03), d / 2, FL + 1.02), (.05, IY1 - IY0, .05)); WB.box((sx * (IX - .025), d / 2, FL + .05), (.04, IY1 - IY0, .1))
    IN.box((0, IY1 - .0075, (FL + 1.0 + CH) / 2), (2 * IX, .015, CH - FL - 1.0))
    WS.box((0, IY1 - .01, FL + .5), (2 * IX, .02, 1.0))
    for x_ in np.arange(-IX + .1, IX - .05, .1):
        WB.box((x_, IY1 - .024, FL + .5), (.012, .008, .98))
        if not any(h[0] - .02 < x_ < h[1] + .02 for h in HOLES): WB.box((x_, T + .024, FL + .5), (.012, .008, .98))
    WB.box((0, IY1 - .03, FL + 1.02), (2 * IX, .05, .05)); WB.box((0, IY1 - .025, FL + .05), (2 * IX, .04, .1))
    IN.out('GroWallIn', WALL, g); WS.out('GroWainscot', BEAD, g); WB.out('GroBeads', BEAD, g)
    put(box('GroCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), BEAD), g)
    BM = Mesher()
    for y_ in np.arange(IY0 + .8, IY1 - .3, 1.3): BM.box((0, y_, CH - .08), (2 * IX, .14, .16))
    BM.out('GroBeams', BEAM, g)
    for (lx, ly) in ((-1.6, 1.4), (1.6, 1.4), (-1.6, 3.4), (1.6, 3.4), (.4, 5.6)):
        put(box('PendantCord', (.01, .01, .45), (lx, ly, CH - .23), IRON), g)
        cyl('PendantCap', .05, .06, (lx, ly, CH - .48), GILT, verts=12)
        put(ico('PendantGlobe', .14, (lx, ly, CH - .62), SHADEM, scale=(1, 1, .9), sub=2), g)
    # ---- stock: tins, boxes and jars, one mesh per colour (the shelves would be thousands of objects otherwise)
    STOCK_C = (0xB8322E, 0x2E5A8E, 0xE0B23A, 0x3E6A48, 0xE8E2D2, 0xC9622E, 0x6B4C6F, 0x8E2A26)
    TINS, LAB, BOXES, JARS = Mesher(), {}, {}, Mesher()
    TINM = metal('GroTin', 0xB9BEC4, .35, .8)
    def M_(dct, c): return dct.setdefault(c, Mesher())
    def stock_row(x0, x1, y_, z_, depth, face):
        """A shelf's worth of goods from x0 to x1 at depth y_, sitting on z_, labels toward `face` (-1: -y, 1: +y)."""
        t = x0 + .03
        while t < x1 - .08:
            kind = r_.random(); c = r_.choice(STOCK_C)
            if kind < .45:   # a run of tins, labels round their middles
                n = r_.randint(2, 4); rr_, hh = r_.choice(((.04, .11), (.035, .09), (.05, .07)))
                for k in range(n):
                    if t + 2 * rr_ > x1 - .03: break
                    for q in range(2 if depth > .25 else 1):
                        cy_ = y_ + face * (q * .1 - .05 * (depth > .25))
                        TINS.cyl((t + rr_, cy_, z_ + hh / 2), rr_, hh, n=8); M_(LAB, c).cyl((t + rr_, cy_, z_ + hh * .5), rr_ + .002, hh * .6, n=8)
                    t += 2 * rr_ + .008
            elif kind < .8:   # boxes: cereal, crackers, soap flakes, side by side
                n = r_.randint(2, 3); bw, bh = r_.choice(((.07, .25), (.09, .2), (.12, .14)))
                for k in range(n):
                    if t + bw > x1 - .03: break
                    M_(BOXES, c).box((t + bw / 2, y_, z_ + bh / 2), (bw - .006, min(.18, depth - .04), bh)); t += bw + .004
            else:   # jars of preserves with gilt lids
                for k in range(3):
                    if t + .1 > x1 - .03: break
                    JARS.cyl((t + .045, y_, z_ + .06), .042, .12, n=10); M_(LAB, 0xD9A93E).cyl((t + .045, y_, z_ + .125), .044, .015, n=10)
                    M_(BOXES, r_.choice((0x8E2A26, 0x6B4C6F, 0xC9622E))).cyl((t + .045, y_, z_ + .045), .036, .07, n=10)
                    t += .1
            t += .03
    SH, C2 = Mesher(), Mesher()
    # canned goods up the left wall
    LX0, LX1, LY0, LY1 = -IX, -IX + .42, 1.0, 4.8
    for z_ in (FL + .14, FL + .56, FL + .98, FL + 1.4, FL + 1.82): SH.box(((LX0 + LX1) / 2, (LY0 + LY1) / 2, z_ - .015), (LX1 - LX0, LY1 - LY0, .03))
    for y_ in (LY0, (LY0 + LY1) / 2, LY1): SH.box(((LX0 + LX1) / 2, y_, FL + 1.06), (LX1 - LX0, .04, 2.12))
    SH.box((LX0 + .01, (LY0 + LY1) / 2, FL + 1.06), (.02, LY1 - LY0, 2.12)); SH.box(((LX0 + LX1) / 2, (LY0 + LY1) / 2, FL + 2.13), (LX1 - LX0 + .04, LY1 - LY0 + .04, .03))
    for z_ in (FL + .14, FL + .56, FL + .98, FL + 1.4, FL + 1.82):
        # the wall shelf runs along y: build its goods along x in a frame turned a quarter (x -> y), then swap
        n0 = (len(TINS.v), {c: len(m.v) for c, m in LAB.items()}, {c: len(m.v) for c, m in BOXES.items()}, len(JARS.v))
        stock_row(LY0 + .04, LY1 - .04, 0.0, z_, .3, 1)
        def turn(M, k0):
            for i in range(k0, len(M.v)): vx, vy, vz = M.v[i]; M.v[i] = ((LX0 + LX1) / 2 + .02 - vy, vx, vz)   # a quarter turn (a swap would mirror the faces)
        turn(TINS, n0[0]); turn(JARS, n0[3])
        for c, m in LAB.items(): turn(m, n0[1].get(c, 0))
        for c, m in BOXES.items(): turn(m, n0[2].get(c, 0))
    # two low aisles of tins, boxes and jars, goods on both faces
    GW, GY0, GY1, GH = .9, 1.6, 3.8, FL + 1.45
    for gx in (-1.7, 1.3):
        SH.box((gx, (GY0 + GY1) / 2, FL + .06), (GW - .06, GY1 - GY0 - .06, .12))
        SH.box((gx, (GY0 + GY1) / 2, (FL + GH) / 2), (.04, GY1 - GY0, GH - FL))
        for y_ in (GY0, GY1): SH.box((gx, y_, (FL + GH) / 2), (GW, .04, GH - FL))
        SH.box((gx, (GY0 + GY1) / 2, GH), (GW + .04, GY1 - GY0 + .04, .03))
        for z_ in (FL + .14, FL + .48, FL + .82, FL + 1.16):   # the tallest box (.25) clears the top
            for sx in (-1, 1):
                SH.box((gx + sx * GW / 4, (GY0 + GY1) / 2, z_ - .015), (GW / 2 - .04, GY1 - GY0 - .04, .03))
                n0 = (len(TINS.v), {c: len(m.v) for c, m in LAB.items()}, {c: len(m.v) for c, m in BOXES.items()}, len(JARS.v))
                stock_row(GY0 + .04, GY1 - .04, 0.0, z_, .36, 1)
                def turn2(M, k0, gx=gx, sx=sx):
                    for i in range(k0, len(M.v)): vx, vy, vz = M.v[i]; M.v[i] = (gx + sx * (GW / 4 + .02) - vy, vx, vz)
                turn2(TINS, n0[0]); turn2(JARS, n0[3])
                for c, m in LAB.items(): turn2(m, n0[1].get(c, 0))
                for c, m in BOXES.items(): turn2(m, n0[2].get(c, 0))
        for y_, s_ in ((GY0 - .3, -1), (GY1 + .25, 1)):   # end caps: a pyramid of cocoa tins at the front, a crate of bottles at the back
            if s_ < 0:
                for k, (a_, b_) in enumerate(((-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (-1.5, 1), (-.5, 1), (.5, 1), (1.5, 1), (-1, 2), (0, 2), (1, 2), (-.5, 3), (.5, 3))):
                    TINS.cyl((gx + a_ * .09, y_, FL + .05 + b_ * .1), .042, .09, n=8); M_(LAB, 0x6B3A22).cyl((gx + a_ * .09, y_, FL + .05 + b_ * .1), .044, .05, n=8)
            else:
                crate(C2, gx, y_, FL + .14, w=.5, d=.36, h=.28)
                for k in range(6): JARS.cyl((gx - .16 + (k % 3) * .16, y_ - .08 + (k // 3) * .16, FL + .28), .03, .22, n=8)
    # the enamel cooler on the right wall: glass doors, lit inside, milk bottles, cheese and butter on its shelves
    KX0, KX1, KY0, KY1, KH = IX - .65, IX, 1.1, 4.5, FL + 1.95
    put(box('CoolerBack', (.04, KY1 - KY0, KH - FL), (KX1 - .02, (KY0 + KY1) / 2, (FL + KH) / 2), COOLIN), g)
    EN = Mesher()
    EN.box(((KX0 + KX1) / 2, (KY0 + KY1) / 2, FL + .15), (KX1 - KX0, KY1 - KY0, .3))
    EN.box(((KX0 + KX1) / 2, (KY0 + KY1) / 2, KH - .1), (KX1 - KX0, KY1 - KY0, .2))
    for y_ in (KY0 + .03, KY1 - .03): EN.box(((KX0 + KX1) / 2, y_, (FL + KH) / 2), (KX1 - KX0, .06, KH - FL))
    for y_ in np.linspace(KY0, KY1, 4)[1:-1]: EN.box((KX0 + .03, y_, (FL + KH) / 2), (.06, .06, KH - FL - .3))
    for z_ in (FL + .3, FL + .82, FL + 1.32): EN.box(((KX0 + KX1) / 2 + .02, (KY0 + KY1) / 2, z_), (KX1 - KX0 - .06, KY1 - KY0 - .1, .02))
    EN.out('GroCooler', ENAMEL, g)
    put(box('CoolerGlass', (.02, KY1 - KY0 - .12, KH - FL - .52), (KX0 + .03, (KY0 + KY1) / 2, (FL + .3 + KH - .2) / 2), GLASS), g)
    HD = Mesher()
    for y_ in np.linspace(KY0, KY1, 4)[1:-1]: HD.box((KX0 - .025, y_ - .07, FL + 1.1), (.03, .03, .4))
    HD.out('CoolerHandles', GILT, g)
    for zi, z_ in enumerate((FL + .31, FL + .83, FL + 1.33)):
        for k, y_ in enumerate(np.arange(KY0 + .15, KY1 - .1, .13)):
            if zi == 1 and k % 4 == 3: continue
            if zi < 2: cyl('MilkBottle', .035, .2, ((KX0 + KX1) / 2 + .04, y_, z_ + .11), MILK, verts=10, r2=.028)
            elif k % 3 == 0: cyl('CheeseWheel', .1, .09, ((KX0 + KX1) / 2 + .05, y_ + .05, z_ + .055), CHEESE, verts=14)
            elif k % 3 == 1: put(box('Butter', (.12, .09, .06), ((KX0 + KX1) / 2 + .05, y_, z_ + .04), mat('GroButter', 0xF2E2A0, .6)), g)
    # produce under the right window inside: a slanted bin of three crates
    PX0, PX1 = RW[0] + .2, RW[1] - .9
    C2.box(((PX0 + PX1) / 2, .65, FL + .62), (PX1 - PX0, .7, .04), rot=(.3, 0, 0))
    for x_ in (PX0 + .05, PX1 - .05):
        for y_, h_ in ((.42, .5), (.9, .78)): C2.box((x_, y_, FL + h_ / 2), (.05, .05, h_))
    for k, kind in enumerate(('orange', 'apple', 'cabbage')):
        cx_ = PX0 + (k + .5) * (PX1 - PX0) / 3; crate(C2, cx_, .66, FL + .72, w=(PX1 - PX0) / 3 - .04, d=.55, h=.15)
        put(blob('BinProduce', [{'co': (cx_ + r_.uniform(-.2, .2), .66 + fy, FL + .78 - fy * .3 + r_.uniform(0, .02)), 'r': .07 if kind == 'cabbage' else .045}
                                for fy in [r_.uniform(-.2, .2) for _ in range(14)]], {'orange': ORANGE, 'apple': APPLE, 'cabbage': CABB}[kind], res=.012, ratio=.6), g)
    # potatoes in bushels, a pickle barrel and flour sacks under the left window
    for (bx_, by_) in ((-X2 + .6, .7), (-X2 + 1.15, .6)):
        cyl('Bushel', .2, .32, (bx_, by_, FL + .16), BASKET, verts=12, r2=.26)
        put(blob('Potatoes', [{'co': (bx_ + r_.uniform(-.13, .13), by_ + r_.uniform(-.13, .13), FL + .33 + r_.uniform(0, .03)), 'r': .05, 'size': (1.3, 1, .9)} for _ in range(10)], POTATO, res=.012, ratio=.6), g)
    bx_, by_ = -1.35, .75
    cyl('PickleBarrel', .25, .62, (bx_, by_, FL + .31), mat('BarrelWood', 0x8A5A36, .8), verts=14)
    cyl('PickleBarrelBulge', .27, .3, (bx_, by_, FL + .31), mat('BarrelWood', 0x8A5A36, .8), verts=14)
    for z_ in (FL + .1, FL + .52): put(torus('BarrelHoop', .26, .016, (bx_, by_, z_), IRON, seg=14, ring=4), g)
    cyl('PickleBrine', .23, .02, (bx_, by_, FL + .6), mat('GroBrine', 0x6E7A3A, .1), verts=14)
    put(blob('Pickles', [{'co': (bx_ + r_.uniform(-.15, .15), by_ + r_.uniform(-.15, .15), FL + .61), 'r': .03, 'size': (2.4, 1, 1)} for _ in range(8)], PICKLE, res=.01, ratio=.6), g)
    # ---- the counter at the back: oak with green panels, the register, a brass scale, candy jars, a paper roll
    CX0, CX1, CY0, CY1, CTOP = -1.5, 2.9, 4.9, 5.5, FL + .95
    put(box('GroCounter', (CX1 - CX0, CY1 - CY0, CTOP - FL), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, (FL + CTOP) / 2), OAK), g)
    put(box('GroCounterTop', (CX1 - CX0 + .08, CY1 - CY0 + .08, .04), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, CTOP + .02), TOP, bevel=.008), g)
    CP = Mesher()
    for x_ in np.arange(CX0 + .35, CX1 - .2, .62): CP.box((x_, CY0 - .012, FL + .5), (.48, .025, .6))
    CP.box(((CX0 + CX1) / 2, CY0 - .015, FL + .06), (CX1 - CX0, .03, .12))
    CP.out('GroCounterPanels', TRM, g)
    ez, cy_ = CTOP + .04, (CY0 + CY1) / 2
    cash_register(g, CX1 - .45, cy_, ez)
    # the scale: a brass pan on a column over a dial
    sx_ = .3
    put(box('ScaleBase', (.3, .22, .05), (sx_, cy_, ez + .025), GILT, bevel=.01), g)
    cyl('ScaleColumn', .03, .22, (sx_, cy_ + .04, ez + .16), GILT, verts=10)
    cyl('ScaleDial', .1, .03, (sx_, cy_ - .01, ez + .2), mat('GroDial', 0xF4EEDE, .5), verts=20, rot=(math.pi / 2, 0, 0))
    cyl('ScalePan', .16, .03, (sx_, cy_ + .04, ez + .29), GILT, verts=20, r2=.12)
    put(blob('ScaleApples', [{'co': (sx_ + a * .05, cy_ + .04 + b * .05, ez + .34), 'r': .045} for a, b in ((-1, 0), (1, 0), (0, 1))], APPLE, res=.012, ratio=.6), g)
    for k, (jx, col) in enumerate(((-1.25, 0xD9534F), (-.95, 0xE0A23A), (-.65, 0x4FA3A5))):   # candy jars
        cyl('CandyJar', .09, .24, (jx, cy_ - .05, ez + .12), JARG, verts=14)
        cyl('CandyLid', .095, .03, (jx, cy_ - .05, ez + .255), GILT, verts=14)
        put(blob('Candy', [{'co': (jx + r_.uniform(-.05, .05), cy_ - .05 + r_.uniform(-.05, .05), ez + .03 + q * .03), 'r': .025} for q in range(5)], mat('Candy%06X' % col, col, .3), res=.01, ratio=.6), g)
    PR = Mesher()   # the brown paper on its iron holder
    for sx in (-1, 1): PR.box((1.25 + sx * .3, cy_ + .1, ez + .12), (.025, .1, .24))
    PR.out('PaperHolder', IRON, g)
    cyl('PaperRoll', .07, .58, (1.25, cy_ + .1, ez + .16), PAPERB, verts=12, rot=(0, math.pi / 2, 0))
    for k in range(5): put(box('PaperBag', (.18, .12, .02), (1.75, cy_ + .05, ez + .01 + k * .02), PAPERB, rot=(0, 0, .1 * k)), g)
    # ---- the back wall: shelves of stock to the ceiling, a chalk price board above, sacks in the corner
    BX0, BX1, BY0 = -IX + .55, IX - .25, IY1 - .4
    BZ = (FL + .14, FL + .58, FL + 1.02, FL + 1.46, FL + 1.9)
    for z_ in BZ: SH.box(((BX0 + BX1) / 2, (BY0 + IY1) / 2, z_ - .015), (BX1 - BX0, IY1 - BY0, .03))
    for x_ in np.linspace(BX0, BX1, 5): SH.box((x_, (BY0 + IY1) / 2, FL + 1.1), (.04, IY1 - BY0, 2.2))
    SH.box(((BX0 + BX1) / 2, IY1 - .015, FL + 1.1), (BX1 - BX0, .03, 2.2)); SH.box(((BX0 + BX1) / 2, (BY0 + IY1) / 2, FL + 2.21), (BX1 - BX0 + .04, IY1 - BY0 + .04, .03))
    for z_ in BZ:
        n0 = (len(TINS.v), {c: len(m.v) for c, m in LAB.items()}, {c: len(m.v) for c, m in BOXES.items()}, len(JARS.v))
        stock_row(BX0 + .02, BX1 - .02, 0.0, z_, .3, -1)
        def turn3(M, k0):
            for i in range(k0, len(M.v)): vx, vy, vz = M.v[i]; M.v[i] = (vx, (BY0 + IY1) / 2 + vy, vz)
        turn3(TINS, n0[0]); turn3(JARS, n0[3])
        for c, m in LAB.items(): turn3(m, n0[1].get(c, 0))
        for c, m in BOXES.items(): turn3(m, n0[2].get(c, 0))
    SH.out('GroShelves', SHELF, g); C2.out('GroCrates', CRATEW, g)
    TINS.out('GroTins', TINM, g); JARS.out('GroJars', JARG, g)
    for c, m in LAB.items(): m.out('GroLabels', mat('Label%06X' % c, c, .6), g)
    for c, m in BOXES.items(): m.out('GroBoxes', mat('Goods%06X' % c, c, .7), g)
    MB = (0.0, IY1 - .03, FL + 2.62)   # the price board over the back shelves
    put(box('GroMenu', (1.9, .03, .6), MB, CHALK), g)
    MF = Mesher()
    for z_ in (MB[2] - .31, MB[2] + .31): MF.box((MB[0], MB[1] - .01, z_), (2.0, .05, .05))
    for x_ in (MB[0] - .98, MB[0] + .98): MF.box((x_, MB[1] - .01, MB[2]), (.05, .05, .66))
    MF.out('GroMenuFrame', OAK, g)
    letters('GroMenuTitle', "TODAY'S PRICES", 'Bungee-Regular.ttf', 1.0, .004, (MB[0], MB[1] - .02, MB[2] + .19), CHALKL, g, width=1.1, height=.09)   # faces -Y, toward the shop floor
    for k, (it_, pr_) in enumerate((('PANTRY BASKET', '6'), ('CRATE OF GROCERIES', '25'), ('TIN OF COCOA', '8'))):
        letters('GroMenuItem%d' % k, it_, 'Bungee-Regular.ttf', 1.0, .004, (MB[0] - .15, MB[1] - .02, MB[2] + .02 - k * .13), CHALKL, g, height=.055)
        letters('GroMenuPrice%d' % k, pr_, 'Bungee-Regular.ttf', 1.0, .004, (MB[0] + .75, MB[1] - .02, MB[2] + .02 - k * .13), CHALKL, g, height=.055)
    for (sx_, sy_) in ((-IX + .3, IY1 - .35), (-IX + .3, IY1 - .9), (-IX + .32, IY1 - 1.45)):   # flour and sugar sacks behind the counter's open end
        put(blob('GroSack', [{'co': (sx_ + a * .07, sy_ + b * .06, FL + .12 + c * .16), 'r': .13, 'size': (1.2, 1.0, 1.0)} for a in (-1, 1) for b in (-1, 1) for c in (0, 1)], SACK, res=.03, ratio=.5), g)
        cyl('SackNeck', .05, .12, (sx_, sy_, FL + .5), SACK, verts=8, r2=.07)
        put(torus('SackTie', .055, .012, (sx_, sy_, FL + .47), mat('Twine', 0x8E6A3E, .9), seg=10, ring=4), g)
    # ---- textures, then one mesh; the door on its hinge (shop.gd swings ShopDoor)
    print('GROCERY_TEXTURED', weather(g, 0.0, 'Gro'), 'materials')
    join_children(g, 'GroMesh')
    root = item('Town_grocery', GRO_X); g.location = (GRO_X, 0, 0); parent_keep(g, root)
    L0, LW_, DH = GRO_X + DR[0] + .02, DR[1] - DR[0] - .04, 2.11
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    DL = Mesher()
    for (a_, b_, z0_, z1_) in ((0, .12, 0, DH), (LW_ - .12, LW_, 0, DH), (0, LW_, DH - .12, DH), (0, LW_, 0, .2), (0, LW_, .78, .9)):
        DL.box((L0 + (a_ + b_) / 2, T / 2, FL + (z0_ + z1_) / 2), (b_ - a_, .05, z1_ - z0_))
    DL.box((L0 + LW_ / 2, T / 2 - .03, FL + .49), (LW_ - .34, .02, .44))
    DL.out('DoorLeaf', DOORW, dp)
    put(box('DoorGlass', (LW_ - .24, .02, DH - .12 - .9), (L0 + LW_ / 2, T / 2, FL + (DH - .12 + .9) / 2), GLASS), dp)
    put(ico('DoorKnob', .03, (L0 + LW_ - .1, T / 2 - .05, FL + 1.0), GILT), dp)
    put(box('DoorPlate', (.05, .01, .2), (L0 + LW_ - .1, T / 2 - .03, FL + 1.02), GILT), dp)
    letters('DoorOpen', 'OPEN', 'Bungee-Regular.ttf', 1.0, .004, (L0 + LW_ / 2, T / 2 - .015, FL + 1.55), GILT, dp, width=.4, height=.1)
    print('GROCERY_DOOR_TEXTURED', weather(dp, GRO_X, 'Gro'), 'materials')
    empty('ShopLight', (GRO_X, 2.8, CH - .5), root); empty('Shopkeeper', (GRO_X + .4, 6.4, FL), root)
    return g

def rects(u0, u1, z0, z1, holes):
    """The pieces of a wall from u0 to u1 and z0 to z1 left round rectangular holes (u0, u1, z0, z1)."""
    hs = sorted(h for h in holes if h[1] > u0 and h[0] < u1 and h[3] > z0 and h[2] < z1); out = []
    us = [u0] + [c for h in hs for c in (max(h[0], u0), min(h[1], u1))] + [u1]
    for a_, b_ in zip(us[0::2], us[1::2]):
        if b_ - a_ > 1e-3: out.append((a_, b_, z0, z1))
    for h in hs:
        a_, b_ = max(h[0], u0), min(h[1], u1)
        if h[2] - z0 > 1e-3: out.append((a_, b_, z0, h[2]))
        if z1 - h[3] > 1e-3: out.append((a_, b_, h[3], z1))
    return out
LIB_X = 400   # its model's spot in the blend (Town_library, shop_library.tscn)
def library_bld(key, front, f, w, d, seed=1):
    """The town library, walk-in like the shops: a stone hall under a slate gable, a portico of four cream columns with
    PUBLIC LIBRARY on its entablature and a snowy pediment, oak double doors under a fanlight, tall windows of real glass
    in stone surrounds (two in front, two down each side), lanterns and a wreath. Inside, one tall reading room: an oak
    plank floor with a red runner, dark oak wainscot under cream plaster, a coffered ceiling with hanging globes, books up
    both side walls between the windows and across the back wall (a rolling ladder on it), two long reading tables with
    green banker's lamps and chairs, a wing chair by the front window, a card catalogue and a globe either side of the
    circulation desk, and 1.5 m of floor behind the desk for the librarian."""
    g = empty('LibBody', (0, 0, 0)); r_ = _r.Random(seed)
    ASH, ASHL, TRIM = mat('LibAshlar', 0xA8A39A, .9), mat('LibAshlarFace', 0xB4AFA6, .9), mat('LibStoneTrim', 0xD2CCBE, .8)
    COL, SLATE, DOORW = mat('LibColumn', 0xE8E2D4, .7), mat('LibSlate', 0x4A505A, .85), mat('LibDoor', 0x5A3420, .6)
    OAK, OAKD, FLOOR = mat('LibOak', 0x7A5232, .6), mat('LibOakDark', 0x4A3020, .6), mat('LibFloor', 0x8A6038, .55)
    PLASTER, BEAM, SASH = mat('LibPlaster', 0xE8DFC8, .85), mat('LibBeam', 0x5A3C26, .7), mat('LibSash', 0x3A2E26, .6)
    RUG, RUGB, GREEN = mat('LibRug', 0x8E2A26, .9), mat('LibRugBorder', 0xC9A86A, .9), mat('LibLeather', 0x3E5A3A, .6)
    BRONZE, BRASS, IRON = metal('LibBronze', 0x6A4A2A, .45), metal('LibBrass', 0xC9A04A, .3), mat('LibIron', 0x1E1D1C, .5)
    PAPER, GLOBE_M = mat('LibPaper', 0xF2ECDC, .8), mat('LibGlobeSea', 0x4E7A8E, .5)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    SHADEM, LAMPG = glow('LibGlobeLight', 0xFFF2D8, 1.8, .3), glow('LibLampShade', 0x5EA87A, 1.2, .3)
    BOOK_C = (0x7A2A26, 0x2E4A6E, 0x3E5E3A, 0x8A6A3A, 0x5A3A5A, 0xC9A86A, 0x2E2A28, 0x9A4A2E, 0xD8CFB8, 0x4A6A7A)
    def cyl(name, r, h, at, m, verts=12, rot=(0, 0, 0), r2=None, parent=None):
        return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), parent or g)
    X2, T, FL = w / 2, .22, FND
    RZ, CH = FL + 5.0, FL + 4.5           # the walls' top (eaves) and the reading room's ceiling
    PITCH = math.radians(24); RISE = d / 2 * math.tan(PITCH)
    IX, IY0, IY1 = X2 - T, T, d - T
    WZ = (FL + .9, FL + 3.6)              # every window's sill and head
    DR = (-.85, .85, FL, FL + 2.6); FAN = (DR[0], DR[1], FL + 2.7, FL + 3.3)
    FRONT = [(-5.1, -3.7) + WZ, (DR[0], DR[1], FL, FAN[3]), (3.7, 5.1) + WZ]
    SIDE = [(1.6, 2.9) + WZ, (5.4, 6.7) + WZ]
    def fbox(M, face, u0, u1, z0, z1, n0, n1, rot=None):
        """A box on a wall: u along the wall, n across it (front/back: u = x, n = y; left/right: u = y, n = x)."""
        c = ((u0 + u1) / 2, (n0 + n1) / 2, (z0 + z1) / 2); s = (abs(u1 - u0), abs(n1 - n0), z1 - z0)
        if face in ('front', 'back'): M.box(c, s, rot)
        else: M.box((c[1], c[0], c[2]), (s[1], s[0], s[2]), rot)
    def wall(M, face, u0, u1, z0, z1, n0, n1, holes):
        for a_, b_, c_, e_ in rects(u0, u1, z0, z1, holes): fbox(M, face, a_, b_, c_, e_, n0, n1)
    # ---- the shell: stone walls with their window and door openings, gables, a floor on a foundation
    W, AF = Mesher(), Mesher()
    wall(W, 'front', -X2, X2, -.4, RZ, 0, T, FRONT)
    wall(W, 'back', -X2 + T, X2 - T, -.4, RZ, d - T, d, [])
    for sx in (-1, 1): wall(W, sx, 0, d, -.4, RZ, sx * (X2 - T), sx * X2, SIDE)
    for a_, b_, c_, e_ in rects(-X2, X2, FL, RZ, [(h[0] - .14, h[1] + .14, h[2] - .1, h[3] + .26) for h in FRONT]):   # ashlar faces, round the surrounds
        stones(AF, a_, b_, -.02, c_, e_, d=.04, rows=max(1, round((e_ - c_) / .34)), seed=seed + int(a_ * 10))
    stones(AF, -X2, X2, d + .02, FL, RZ, d=.04, rows=round((RZ - FL) / .34), seed=seed + 2)
    for sx in (-1, 1):
        for a_, b_, c_, e_ in rects(0, d, FL, RZ, [(h[0] - .14, h[1] + .14, h[2] - .1, h[3] + .26) for h in SIDE]):
            stones(AF, a_, b_, sx * (X2 + .02), c_, e_, d=.04, axis='y', rows=max(1, round((e_ - c_) / .34)), seed=seed + 7 + sx + int(a_ * 10))
    W.out('LibWalls', ASH, g); AF.out('LibAshlarStones', ASHL, g)
    for sx in (-1, 1):   # the gables: stone triangles on the side walls up to the ridge
        x0_, x1_ = max(sx * (X2 - T), sx * X2), min(sx * (X2 - T), sx * X2)   # the larger x first: (0, 1, 2) faces +x
        put(poly('LibGable', [(x0_, 0, RZ), (x0_, d, RZ), (x0_, d / 2, RZ + RISE), (x1_, 0, RZ), (x1_, d, RZ), (x1_, d / 2, RZ + RISE)],
                 [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], ASH), g)
    put(box('LibFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)
    SB = Mesher()
    stones(SB, -X2, X2, -.03, -.4, FL, d=.06, rows=2, seed=seed + 11)
    stones(SB, -X2, X2, d + .03, -.4, FL, d=.06, rows=2, seed=seed + 12)
    for sx in (-1, 1): stones(SB, 0, d, sx * (X2 + .03), -.4, FL, axis='y', rows=2, seed=seed + 13 + sx)
    SB.out('LibFooting', STONE2, g)
    # ---- the slate gable roof, its snow, icicles off the front eaves, a chimney at the back
    RL = (d / 2 + .15) / math.cos(PITCH)
    for sy in (-1, 1):   # sy -1: the front slope (rises from y 0 to the ridge), 1: the back
        yc = d / 2 + sy * (d / 2 + .15) / 2; zc = RZ + (d / 2 - abs(yc - d / 2)) * math.tan(PITCH)
        nrm = Vector((0, sy * math.sin(PITCH), math.cos(PITCH)))
        put(box('LibRoof', (w + .5, RL, .16), Vector((0, yc, zc)) + nrm * .08, SLATE, rot=(-sy * PITCH, 0, 0)), g)
        put(box('LibRoofSnow', (w + .3, RL - .3, .1), Vector((0, yc - sy * .1, zc)) + nrm * .21, SNOW, rot=(-sy * PITCH, 0, 0)), g)
    put(box('LibRidge', (w + .5, .22, .12), (0, d / 2, RZ + RISE + .16), SLATE), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -.12, RZ - .1) for x_ in np.arange(-X2 - .2, X2 + .2, .26) if abs(x_) > 3.5], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    chimney(g, X2 - 1.4, d * .78, RZ + .5, RZ + RISE + .9, w=.62, seed=seed + 5)
    # ---- the portico: a stone deck and steps, four columns, the entablature with its name, a snowy pediment
    PX, PY = 3.4, -2.1
    put(box('PorticoDeck', (2 * PX, -PY, FL + .4), (0, PY / 2, (FL - .4) / 2), TRIM), g)
    ST = Mesher()
    for k in range(3):
        zt = FL * (2 - k) / 3
        ST.box((0, PY - .15 - k * .3, (zt - .4) / 2), (2 * PX - .6 - k * .3, .32, zt + .4))
    ST.out('LibSteps', TRIM, g)
    PC = Mesher()
    for cx_ in (-2.7, -.9, .9, 2.7):
        cyl('LibColumn', .22, 3.36, (cx_, -1.7, FL + .12 + 1.68), COL, verts=16, r2=.19)
        PC.box((cx_, -1.7, FL + .06), (.58, .58, .12)); PC.box((cx_, -1.7, FL + 3.53), (.52, .52, .14))
        PC.box((cx_, -1.7, FL + 3.45), (.42, .42, .06))
    PC.box((0, -1.05, FL + 3.85), (6.8, 2.1, .5)); PC.box((0, -1.05, FL + 4.13), (7.0, 2.2, .08))
    PC.out('LibEntablature', COL, g)
    PB, PA = FL + 4.17, FL + 4.82
    put(poly('Pediment', [(-3.45, PY, PB), (3.45, PY, PB), (0, PY, PA), (-3.45, 0, PB), (3.45, 0, PB), (0, 0, PA)],
             [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], COL), g)
    a_ped = math.atan2(PA - PB, 3.45); ls = math.hypot(3.45, PA - PB)
    for sx in (-1, 1):
        put(box('PedimentSnow', (ls + .1, -PY + .1, .07), (sx * 3.45 / 2, PY / 2, (PA + PB) / 2 + .05), SNOW, rot=(0, sx * a_ped, 0)), g)
    put(box('PedimentFace', (5.2, .02, .03), (0, PY - .01, PB + .12), TRIM), g)
    letters('LibNameText', 'PUBLIC LIBRARY', 'Ultra-Regular.ttf', 1.0, .03, (0, PY - .02, FL + 3.85), BRONZE, g, width=5.2, height=.3)
    put(box('DeckSnow', (2 * PX - .2, .3, .05), (0, PY + .2, FL + .02), SNOW), g)
    # ---- windows: dark sashes, glass, a 2 x 4 grid of muntins, stone surrounds with keystones, sills with snow
    SA, GL, TR = Mesher(), Mesher(), Mesher()
    def window(face, u0, u1, z0, z1, sgn):
        """sgn: the outside's direction across the wall (front -1, back 1, left -1, right 1); n0 the wall's outer face."""
        n_out = face * X2 if isinstance(face, int) else (0.0 if face == 'front' else d)
        nm = n_out - sgn * T / 2; ww = u1 - u0
        fbox(GL, face, u0, u1, z0, z1, nm - .01, nm + .01)
        for u_ in (u0 + .04, u1 - .04): fbox(SA, face, u_ - .04, u_ + .04, z0, z1, nm - .05, nm + .05)
        for z_ in (z0 + .04, z1 - .04, (z0 + z1) / 2): fbox(SA, face, u0, u1, z_ - .04, z_ + .04, nm - .05, nm + .05)
        fbox(SA, face, (u0 + u1) / 2 - .02, (u0 + u1) / 2 + .02, z0, z1, nm - .03, nm + .03)
        for k in (1, 3): z_ = z0 + (z1 - z0) * k / 4; fbox(SA, face, u0, u1, z_ - .02, z_ + .02, nm - .03, nm + .03)
        o0, o1 = n_out, n_out + sgn * .07   # the surround stands proud of the wall
        fbox(TR, face, u0 - .14, u0, z0 - .02, z1 + .1, o0, o1); fbox(TR, face, u1, u1 + .14, z0 - .02, z1 + .1, o0, o1)
        fbox(TR, face, u0 - .2, u1 + .2, z1, z1 + .22, o0, o1 + sgn * .02)
        fbox(TR, face, (u0 + u1) / 2 - .11, (u0 + u1) / 2 + .11, z1 + .02, z1 + .32, o0, o1 + sgn * .05)   # keystone
        fbox(TR, face, u0 - .2, u1 + .2, z0 - .1, z0, n_out - sgn * .02, n_out + sgn * .16)                # sill
        sn = Mesher(); fbox(sn, face, u0 - .15, u1 + .15, z0, z0 + .04, n_out, n_out + sgn * .14); sn.out('SillSnow', SNOW, g)
    for h in FRONT[::2]: window('front', h[0], h[1], h[2], h[3], -1)
    for sx in (-1, 1):
        for h in SIDE: window(sx, h[0], h[1], h[2], h[3], sx)
    window('front', FAN[0], FAN[1], FAN[2], FAN[3], -1)   # the fanlight over the doors
    fbox(TR, 'front', DR[0] - .2, DR[0], FL, FAN[3] + .1, 0, -.08); fbox(TR, 'front', DR[1], DR[1] + .2, FL, FAN[3] + .1, 0, -.08)
    fbox(SA, 'front', DR[0], DR[1], DR[3], FAN[2], T / 2 - .06, T / 2 + .06)   # the transom bar between door and fanlight
    SA.out('LibSashes', SASH, g); GL.out('LibGlass', GLASS, g); TR.out('LibSurrounds', TRIM, g)
    put(box('LibDoorRight', (DR[1] - .02, .06, DR[3] - FL - .02), (DR[1] / 2, T / 2, (FL + DR[3]) / 2), DOORW, bevel=.01), g)   # the fixed leaf
    DP = Mesher()
    for (zp, hp) in ((FL + .55, .7), (FL + 1.75, 1.1)): DP.box((DR[1] / 2, T / 2 - .04, zp), (DR[1] - .3, .03, hp))
    DP.out('LibDoorPanels', DOORW, g)
    lantern(g, DR[0] - .6, -.02, FL + 2.3); lantern(g, DR[1] + .6, -.02, FL + 2.3)
    wreath(g, DR[1] / 2, -.06, FL + 1.85, r=.16)
    aboard(g, PX + .7, PY - .4)
    put(blob('Drift', [{'co': (sx * (X2 + .3), d * t, 0), 'r': .3, 'size': (1.2, 2.6, .55)} for sx in (-1, 1) for t in (.3, .75)]
             + [{'co': (sx * (PX + .5), PY + .3, 0), 'r': .3, 'size': (1.4, 1.4, .5)} for sx in (-1, 1)]
             + [{'co': (w * t, d + .3, 0), 'r': .3, 'size': (2.6, 1.2, .5)} for t in (-.25, .25)], SNOW, res=.07, ratio=.4), g)
    # ---- inside: oak planks, a red runner, dark oak wainscot under cream plaster, a coffered ceiling, hanging globes
    put(box('LibFloorBase', (2 * IX, IY1 - IY0, .03), (0, d / 2, FL - .015), OAKD), g)
    FP = Mesher()
    for i, x_ in enumerate(np.arange(-IX + .08, IX - .02, .16)):
        y0_ = IY0 + (r_.uniform(0, 1.2) if i % 2 else 0); ys_ = [IY0] + list(np.arange(y0_ + 1.8, IY1, 2.4)) + [IY1]
        for a_, b_ in zip(ys_[:-1], ys_[1:]):
            if b_ - a_ > .05: FP.box((x_, (a_ + b_) / 2, FL + .006), (.152, b_ - a_ - .006, .012))
    FP.out('LibPlanks', FLOOR, g)
    put(box('LibThreshold', (DR[1] - DR[0] + .1, T + .04, .04), (0, T / 2, FL - .01), TRIM), g)
    put(box('LibRunner', (1.4, 5.6, .012), (0, .5 + 2.8, FL + .018), RUG), g)
    RB = Mesher()
    for sx in (-1, 1): RB.box((sx * .62, 3.3, FL + .02), (.08, 5.5, .012))
    for y_ in (.58, 6.02): RB.box((0, y_, FL + .02), (1.32, .08, .012))
    RB.out('LibRunnerBorder', RUGB, g)
    IN, WS, WR = Mesher(), Mesher(), Mesher()
    WTOP = FL + .95
    wall(IN, 'front', -IX, IX, WTOP, CH, T, T + .015, FRONT); wall(WS, 'front', -IX, IX, FL, WTOP, T, T + .03, FRONT)
    wall(IN, 'back', -IX, IX, WTOP, CH, IY1 - .015, IY1, []); wall(WS, 'back', -IX, IX, FL, WTOP, IY1 - .03, IY1, [])
    for sx in (-1, 1):
        wall(IN, sx, IY0, IY1, WTOP, CH, sx * (IX - .015), sx * IX, SIDE); wall(WS, sx, IY0, IY1, FL, WTOP, sx * (IX - .03), sx * IX, SIDE)
        fbox(WR, sx, IY0, IY1, WTOP - .03, WTOP + .03, sx * (IX - .06), sx * IX); fbox(WR, sx, IY0, IY1, FL, FL + .14, sx * (IX - .05), sx * IX)
    for n_, face in ((T, 'front'), (IY1, 'back')):
        s_ = 1 if face == 'front' else -1
        for a_, b_, c_, e_ in rects(-IX, IX, WTOP - .03, WTOP + .03, FRONT if face == 'front' else []): fbox(WR, face, a_, b_, c_, e_, n_, n_ + s_ * .06)
        for a_, b_, c_, e_ in rects(-IX, IX, FL, FL + .14, FRONT if face == 'front' else []): fbox(WR, face, a_, b_, c_, e_, n_, n_ + s_ * .05)
    IN.out('LibPlasterWalls', PLASTER, g); WS.out('LibWainscot', OAKD, g); WR.out('LibRails', OAK, g)
    LN = Mesher()   # oak linings in the window reveals (the stone would read as raw wall from inside)
    for h in FRONT[::2] + [FAN]:
        fbox(LN, 'front', h[0], h[1], h[2] - .03, h[2], T / 2 + .05, T + .03); fbox(LN, 'front', h[0], h[1], h[3], h[3] + .03, T / 2 + .05, T + .03)
    for sx in (-1, 1):
        for h in SIDE:
            fbox(LN, sx, h[0], h[1], h[2] - .03, h[2], sx * (X2 - T / 2 - .05), sx * (IX - .03))
            fbox(LN, sx, h[0], h[1], h[3], h[3] + .03, sx * (X2 - T / 2 - .05), sx * (IX - .03))
    LN.out('LibReveals', OAK, g)
    put(box('LibCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), PLASTER), g)
    CF = Mesher()
    for y_ in np.arange(IY0 + 1.45, IY1 - .3, 1.45): CF.box((0, y_, CH - .09), (2 * IX, .16, .18))
    for x_ in (-3.85, -1.9, 0, 1.9, 3.85): CF.box((x_, d / 2, CH - .09), (.16, IY1 - IY0, .18))
    for sx in (-1, 1): CF.box((sx * (IX - .08), d / 2, CH - .1), (.16, IY1 - IY0, .2))
    CF.box((0, IY0 + .08, CH - .1), (2 * IX, .16, .2)); CF.box((0, IY1 - .08, CH - .1), (2 * IX, .16, .2))
    CF.out('LibCoffers', BEAM, g)
    for (lx, ly) in ((-2.9, 2.6), (2.9, 2.6), (-2.9, 4.6), (2.9, 4.6), (0, 6.3), (0, 1.8)):
        put(box('PendantCord', (.012, .012, 1.0), (lx, ly, CH - .5), IRON), g)
        cyl('PendantCap', .06, .07, (lx, ly, CH - 1.03), BRASS, verts=12)
        put(ico('PendantGlobe', .17, (lx, ly, CH - 1.2), SHADEM, scale=(1, 1, .9), sub=2), g)
    # ---- books: one mesh per spine colour; shelves of oak up the side walls between the windows and across the back
    SH, BOOKS = Mesher(), {}
    def books(face, u0, u1, z_, n_wall, depth, sgn):
        """A shelf of books on `face` from u0 to u1 standing on z_, spines toward the room (sgn: the room's direction)."""
        t = u0 + .02
        while t < u1 - .04:
            if r_.random() < .06: t += r_.uniform(.06, .14); continue   # a gap where a book is out
            bw, bh, bd = r_.uniform(.025, .055), r_.uniform(.19, .3), r_.uniform(.17, min(.24, depth - .04))
            if t + bw > u1 - .02: break
            n0 = n_wall + sgn * (depth - bd - .01)
            lean = r_.random() < .04
            fbox(BOOKS.setdefault(r_.choice(BOOK_C), Mesher()), face, t, t + bw, z_, z_ + bh, n0, n0 + sgn * bd, rot=None)
            t += bw + (.03 if lean else .002)
    SHZ = [FL + .1 + k * .42 for k in range(6)]; STOP = FL + 2.62
    def shelf_unit(face, u0, u1, n_wall, depth, sgn, zs, top):
        n1 = n_wall + sgn * depth
        fbox(SH, face, u0, u1, FL, top, n_wall, n_wall + sgn * .02)                       # the back board
        for u_ in (u0, u1): fbox(SH, face, u_ - .02, u_ + .02, FL, top, n_wall, n1)        # ends
        for z_ in zs: fbox(SH, face, u0, u1, z_ - .03, z_, n_wall, n1)
        fbox(SH, face, u0 - .04, u1 + .04, top, top + .06, n_wall, n1 + sgn * .03)         # the crown
        fbox(SH, face, u0, u1, FL, FL + .07, n1 - sgn * .02, n1)                           # the kick
        for z_ in zs: books(face, u0 + .02, u1 - .02, z_, n_wall, depth, sgn)
    for sx in (-1, 1):
        for (a_, b_) in ((.45, 1.45), (3.05, 5.25), (6.85, IY1 - .42)):
            shelf_unit(sx, a_, b_, sx * IX, .36, -sx, SHZ, STOP)
    BZS = [FL + .1 + k * .42 for k in range(7)]
    shelf_unit('back', -IX + .02, IX - .02, IY1, .38, -1, BZS, FL + 3.02)
    SH.out('LibShelves', OAK, g)
    for c, m in BOOKS.items(): m.out('LibBooks', mat('Book%06X' % c, c, .7), g)
    LD = Mesher()   # a rolling ladder on the back shelves: rails, rungs, a brass rail it hangs on
    lx0, ly0 = 3.6, IY1 - .38
    LD.box((0, IY1 - .42, FL + 2.85), (2 * IX - .4, .03, .03))
    for sx in (-1, 1): LD.box((lx0 + sx * .22, ly0 - .45, FL + 1.42), (.05, .05, 2.95), rot=(-.16, 0, 0))
    for k in range(9): zz = FL + .2 + k * .32; LD.box((lx0, ly0 - .45 + (zz - FL - 1.42) * math.tan(.16), zz), (.44, .05, .03))   # rungs follow the rails' lean to the shelves
    LD.out('LibLadder', OAKD, g)
    put(box('LadderRail', (2 * IX - .4, .03, .03), (0, IY1 - .44, FL + 2.88), BRASS), g)
    # ---- two reading tables, chairs, green banker's lamps, a few open books
    TB, CHR = Mesher(), Mesher()
    for tx in (-2.9, 2.9):
        ty0, ty1, tz = 2.0, 4.9, FL + .76
        TB.box((tx, (ty0 + ty1) / 2, tz - .02), (1.05, ty1 - ty0, .05))
        TB.box((tx, (ty0 + ty1) / 2, tz - .1), (.9, ty1 - ty0 - .15, .1))
        for a_ in (-1, 1):
            for b_ in (-1, 1): TB.box((tx + a_ * .42, (ty0 + ty1) / 2 + b_ * ((ty1 - ty0) / 2 - .1), (FL + tz - .05) / 2), (.08, .08, tz - .05 - FL))
        for sy_ in (-1, 1):
            for cy_ in (2.55, 3.45, 4.35):
                cx_ = tx + sy_ * .78
                CHR.box((cx_, cy_, FL + .45), (.42, .42, .05))
                for a_ in (-1, 1):
                    for b_ in (-1, 1): CHR.box((cx_ + a_ * .17, cy_ + b_ * .17, FL + .21), (.04, .04, .43))
                CHR.box((cx_ + sy_ * .19, cy_, FL + .8), (.04, .4, .62), rot=(0, sy_ * .08, 0))
        for ly in (2.85, 4.05):   # the lamps
            cyl('LampBase', .07, .03, (tx, ly, tz + .015), BRASS, verts=12)
            put(box('LampStem', (.02, .02, .3), (tx, ly, tz + .17), BRASS), g)
            put(box('LampArm', (.02, .2, .02), (tx, ly, tz + .32), BRASS), g)
            cyl('LampShade', .07, .34, (tx, ly, tz + .3), LAMPG, verts=10, rot=(math.pi / 2, 0, 0), r2=.07)
        for (bx_, by_, a_) in ((tx - .25, 3.1, .2), (tx + .2, 4.4, -.3)):   # open books on the table
            for s_ in (-1, 1): put(box('OpenBook', (.15, .21, .012), (bx_ + s_ * .075 * math.cos(a_), by_ + s_ * .075 * math.sin(a_), tz + .012 + .01), PAPER, rot=(0, -s_ * .08, a_)), g)
    TB.out('LibTables', OAK, g); CHR.out('LibChairs', OAKD, g)
    # ---- a wing chair and a side table by the front right window
    put(box('WingSeat', (.7, .65, .4), (4.55, 1.25, FL + .22), GREEN, bevel=.03), g)
    put(box('WingBack', (.7, .18, .8), (4.55, 1.62, FL + .75), GREEN, bevel=.03), g)
    for sx in (-1, 1): put(box('WingArm', (.14, .6, .3), (4.55 + sx * .3, 1.28, FL + .55), GREEN, bevel=.03), g)
    cyl('SideTable', .22, .03, (3.85, 1.0, FL + .58), OAK, verts=14); cyl('SideTableLeg', .03, .56, (3.85, 1.0, FL + .28), OAK, verts=8)
    for k in range(3): put(box('BookStack', (.2, .15, .035), (3.85, 1.0, FL + .615 + k * .036), mat('Book%06X' % BOOK_C[k], BOOK_C[k], .7), rot=(0, 0, .2 * k)), g)
    # ---- the circulation desk, a card catalogue and a globe
    DX0, DX1, DY0, DY1, DTOP = -1.7, 1.7, 6.35, 6.95, FL + 1.0
    put(box('LibDesk', (DX1 - DX0, DY1 - DY0, DTOP - FL), ((DX0 + DX1) / 2, (DY0 + DY1) / 2, (FL + DTOP) / 2), OAK), g)
    put(box('LibDeskTop', (DX1 - DX0 + .1, DY1 - DY0 + .1, .05), ((DX0 + DX1) / 2, (DY0 + DY1) / 2, DTOP + .025), OAKD, bevel=.01), g)
    DPN = Mesher()
    for x_ in np.arange(DX0 + .35, DX1 - .2, .68): DPN.box((x_ + .17, DY0 - .012, FL + .52), (.55, .025, .62))
    DPN.box(((DX0 + DX1) / 2, DY0 - .015, FL + .06), (DX1 - DX0, .03, .12))
    DPN.out('LibDeskPanels', OAKD, g)
    ez = DTOP + .05
    put(ico('DeskBell', .06, (1.2, DY0 + .15, ez + .03), BRASS, scale=(1, 1, .6)), g); cyl('DeskBellBase', .06, .015, (1.2, DY0 + .15, ez + .008), OAKD, verts=12)
    for k in range(4): put(box('ReturnBook', (.22, .16, .04), (-1.1, DY0 + .25, ez + .02 + k * .042), mat('Book%06X' % BOOK_C[k + 3], BOOK_C[k + 3], .7), rot=(0, 0, .15 * (k % 2))), g)
    put(box('StampPad', (.12, .08, .02), (.3, DY0 + .2, ez + .01), mat('LibInk', 0x2E2A4A, .6)), g)
    cyl('Stamp', .02, .1, (.45, DY0 + .2, ez + .05), OAKD, verts=8)
    put(box('CardTray', (.3, .2, .08), (-.4, DY0 + .2, ez + .04), OAK), g)
    for k in range(8): put(box('Card', (.004, .14, .07), (-.5 + k * .03, DY0 + .2, ez + .07), PAPER), g)
    CC, PL = Mesher(), Mesher()   # the card catalogue: drawers in a grid, brass pulls
    ccx, ccy, cw, cd, chh = -3.7, 6.65, 1.1, .5, FL + 1.35
    CC.box((ccx, ccy, (FL + chh) / 2 + .1), (cw, cd, chh - FL - .2))
    for a_ in (-1, 1):
        for b_ in (-1, 1): CC.box((ccx + a_ * (cw / 2 - .05), ccy + b_ * (cd / 2 - .05), FL + .1), (.06, .06, .2))
    for i in range(4):
        for j in range(6):
            dx_ = ccx - cw / 2 + .06 + (i + .5) * (cw - .12) / 4; dz_ = FL + .3 + (j + .5) * (chh - FL - .35) / 6
            CC.box((dx_, ccy - cd / 2 - .01, dz_), ((cw - .12) / 4 - .03, .02, (chh - FL - .35) / 6 - .03))
            PL.box((dx_, ccy - cd / 2 - .03, dz_ - .02), (.06, .02, .02))
    CC.out('CardCatalogue', OAK, g); PL.out('CatalogPulls', BRASS, g)
    gx_, gy_ = 3.7, 6.65
    GS = Mesher()
    for k in range(3):
        a_ = k * TAU_ / 3; GS.box((gx_ + .16 * math.cos(a_), gy_ + .16 * math.sin(a_), FL + .35), (.04, .04, .7), rot=(.18 * math.sin(a_), -.18 * math.cos(a_), 0))
    GS.out('GlobeStand', OAKD, g)
    put(torus('GlobeRing', .26, .015, (gx_, gy_, FL + 1.0), BRASS, seg=24, ring=4), g)
    put(ico('Globe', .24, (gx_, gy_, FL + 1.0), GLOBE_M, sub=3), g)
    put(torus('GlobeMeridian', .27, .012, (gx_, gy_, FL + 1.0), BRASS, rot=(math.pi / 2, 0, .4), seg=24, ring=4), g)
    # ---- a QUIET PLEASE board over the back shelves
    QB = (0.0, IY1 - .03, FL + 3.55)
    put(box('QuietBoard', (2.0, .04, .42), QB, OAKD, bevel=.01), g)
    letters('QuietText', 'QUIET PLEASE', 'Ultra-Regular.ttf', 1.0, .006, (QB[0], QB[1] - .025, QB[2]), BRASS, g, width=1.6, height=.2)   # faces -Y, toward the room
    # ---- textures, then one mesh; the swinging door leaf on its hinge (shop.gd swings ShopDoor)
    print('LIBRARY_TEXTURED', weather(g, 0.0, 'Lib'), 'materials')
    join_children(g, 'LibMesh')
    root = item('Town_library', LIB_X); g.location = (LIB_X, 0, 0); parent_keep(g, root)
    L0, LW_, DH = LIB_X + DR[0] + .01, -DR[0] - .02, DR[3] - FL - .02
    dp = empty('ShopDoor', (L0, T / 2, FL), root)   # the left leaf, hinged at its left edge (DoorSwing swings it inward)
    DL = Mesher()
    DL.box((L0 + LW_ / 2, T / 2, FL + DH / 2), (LW_, .06, DH))
    for (zp, hp) in ((.55, .7), (1.75, 1.1)): DL.box((L0 + LW_ / 2, T / 2 - .04, FL + zp), (LW_ - .3, .03, hp))
    DL.out('DoorLeaf', DOORW, dp)
    put(ico('DoorKnob', .035, (L0 + LW_ - .1, T / 2 - .06, FL + 1.05), BRASS), dp)
    put(box('DoorPlate', (.06, .012, .22), (L0 + LW_ - .1, T / 2 - .035, FL + 1.07), BRASS), dp)
    letters('DoorOpen', 'OPEN', 'Bungee-Regular.ttf', 1.0, .004, (L0 + LW_ / 2, T / 2 - .06, FL + 1.55), BRASS, dp, width=.36, height=.09)
    print('LIBRARY_DOOR_TEXTURED', weather(dp, LIB_X, 'Lib'), 'materials')
    empty('ShopLight', (LIB_X, 3.5, CH - .5), root); empty('Shopkeeper', (LIB_X, 7.6, FL), root)
    return g

def hall_inside(g, w, d, X2, T, FL, gz, GW, GH, DW, DH, FW, SW, r_):
    """The town hall's lobby (Christian, 2026-12-13): a black and white marble floor with a red runner to the clerk's
    window, oak wainscot under cream plaster, a white coffered ceiling with two brass chandeliers. At the back the town
    clerk's counter with a brass grille, a bell and the ledger, pigeonholes of files behind it, the town seal and
    MAPLEWOOD FALLS over them, a flag either side. Down the walls: portraits of old mayors, a notice board, a grandfather
    clock, radiators under the windows. The founding charter in a glass case, a visitors' book on a lectern, benches by
    the door, potted firs, and a decorated tree in the corner."""
    OAK, OAKD, PLAS = mat('LibOak', 0x7A5232, .6), mat('LibOakDark', 0x4A3020, .6), mat('LibPlaster', 0xE8DFC8, .85)
    RUG, RUGB, WHT = mat('LibRug', 0x8E2A26, .9), mat('LibRugBorder', 0xC9A86A, .9), mat('HallWhite', 0xF1ECE0, .7)
    MW, MK = mat('HallMarbleWhite', 0xE6E1D6, .3), mat('HallMarbleBlack', 0x34302E, .3)
    GOLD, BRASS = metal('HallGold', 0xC9A04A, .3), metal('LibBrass', 0xC9A04A, .3)
    PAPER, PARCH, CORK = mat('LibPaper', 0xF2ECDC, .8), mat('HallParchment', 0xE6D3A4, .85), mat('HallCork', 0xB08A5A, .9)
    INK, RAD, POT = mat('HallInk', 0x2A2622, .6), mat('HallRadiator', 0xCFC6B4, .5), mat('HallPot', 0x9A5A3A, .8)
    GLASS, FLAME = mat('ClearGlass', 0xCFE3EA, .05), glow('HallCandle', 0xFFD9A0, 2.4, .2)
    IX, IY0, IY1 = X2 - T, T, d - T
    CH, WTOP = FL + 3.75, FL + 1.0
    FH = [(u - GW / 2, u + GW / 2, gz, gz + GH) for u in FW] + [(-DW / 2, DW / 2, FL, FL + DH)]
    SH = [(u - GW / 2, u + GW / 2, gz, gz + GH) for u in SW]
    def fb(M, face, u0, u1, z0, z1, n0, n1, rot=None):
        """A box on a wall: u along it, n across (front/back: u = x, n = y; the sides -1/1: u = y, n = x)."""
        c = ((u0 + u1) / 2, (n0 + n1) / 2, (z0 + z1) / 2); sz = (abs(u1 - u0), abs(n1 - n0), z1 - z0)
        if face in ('front', 'back'): M.box(c, sz, rot)
        else: M.box((c[1], c[0], c[2]), (sz[1], sz[0], sz[2]), rot)
    def wall(M, face, u0, u1, z0, z1, n0, n1, holes):
        for a_, b_, c_, e_ in rects(u0, u1, z0, z1, holes): fb(M, face, a_, b_, c_, e_, n0, n1)
    FACES = (('front', -IX, IX, IY0, 1, FH), ('back', -IX, IX, IY1, -1, []), (-1, IY0, IY1, -IX, 1, SH), (1, IY0, IY1, IX, -1, SH))
    # ---- the walls: plaster, wainscot with raised fields, rails, skirting, a crown; casings, linings and window boards
    PLM, WSM, RLM, TRM = Mesher(), Mesher(), Mesher(), Mesher()
    for face, u0, u1, n, s_, holes in FACES:
        wall(PLM, face, u0, u1, WTOP, CH, n, n + s_ * .015, holes)
        wall(WSM, face, u0, u1, FL, WTOP, n, n + s_ * .03, holes)
        wall(RLM, face, u0, u1, WTOP - .03, WTOP + .04, n, n + s_ * .06, holes)
        wall(RLM, face, u0, u1, FL, FL + .16, n, n + s_ * .05, holes)
        fb(RLM, face, u0, u1, CH - .16, CH, n, n + s_ * .12); fb(RLM, face, u0, u1, CH - .24, CH - .16, n, n + s_ * .06)
        for a_, b_, c_, e_ in rects(u0, u1, FL + .24, WTOP - .1, holes):
            k = max(1, round((b_ - a_) / .7))
            for i in range(k):
                pa, pb = a_ + (b_ - a_) * i / k + .07, a_ + (b_ - a_) * (i + 1) / k - .07
                if pb - pa > .15: fb(WSM, face, pa, pb, c_, e_, n, n + s_ * .045)
        for (a_, b_, c_, e_) in holes:
            door = c_ <= FL + 1e-3; o = n - s_ * T   # o: the wall's outer face
            cl = .16 if door else .12                 # the door's casing stands clear of its swinging leaf
            fb(TRM, face, a_ - cl, a_ - cl + .12, c_ if door else c_ - .06, e_ + .12, n, n + s_ * .04)
            fb(TRM, face, b_ + cl - .12, b_ + cl, c_ if door else c_ - .06, e_ + .12, n, n + s_ * .04)
            fb(TRM, face, a_ - cl - .04, b_ + cl + .04, e_ + .12, e_ + .22, n, n + s_ * .06)
            if door: continue
            fb(TRM, face, a_, a_ + .03, c_, e_, o, n); fb(TRM, face, b_ - .03, b_, c_, e_, o, n); fb(TRM, face, a_, b_, e_ - .03, e_, o, n)
            fb(TRM, face, a_ - .08, b_ + .08, c_ - .03, c_ + .02, o + s_ * .05, n + s_ * .1)
    PLM.out('HallPlaster', PLAS, g); WSM.out('HallWainscot', OAKD, g); RLM.out('HallRails', OAK, g); TRM.out('HallCasings', WHT, g)
    # ---- the floor: marble in a checker centred on the door, a red runner to the clerk's window
    FWm, FKm = Mesher(), Mesher(); TS = .7
    for i in range(-10, 11):
        for j in range(0, 16):
            x0_, x1_ = max((i - .5) * TS, -IX), min((i + .5) * TS, IX); y0_, y1_ = IY0 + j * TS, min(IY0 + (j + 1) * TS, IY1)
            if x1_ - x0_ > .01 and y1_ - y0_ > .01:
                (FWm if (i + j) % 2 else FKm).box(((x0_ + x1_) / 2, (y0_ + y1_) / 2, FL + .01), (x1_ - x0_ - .004, y1_ - y0_ - .004, .02))
    put(box('HallFloorGrout', (2 * IX, IY1 - IY0, .016), (0, d / 2, FL + .008), mat('HallGrout', 0x8A857C, .8)), g)
    FWm.out('HallFloorWhite', MW, g); FKm.out('HallFloorBlack', MK, g)
    RY0, RY1 = IY0 + .25, 7.75
    put(box('HallRunner', (1.5, RY1 - RY0, .012), (0, (RY0 + RY1) / 2, FL + .026), RUG), g)
    RB = Mesher()
    for sx in (-1, 1): RB.box((sx * .66, (RY0 + RY1) / 2, FL + .028), (.07, RY1 - RY0 - .1, .012))
    for y_ in (RY0 + .08, RY1 - .08): RB.box((0, y_, FL + .028), (1.39, .07, .012))
    RB.out('HallRunnerBorder', RUGB, g)
    # ---- the ceiling: plaster in white coffers, two brass chandeliers of candles
    put(box('HallCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), PLAS), g)
    CF = Mesher()
    for x_ in (-4.4, -2.2, 0.0, 2.2, 4.4): CF.box((x_, d / 2, CH - .1), (.18, IY1 - IY0, .2))
    for y_ in np.arange(IY0 + 2.08, IY1 - .5, 2.08): CF.box((0, y_, CH - .1), (2 * IX, .18, .2))
    CF.out('HallCoffers', WHT, g)
    for cy in (3.4, 6.5):
        zc = CH - 1.2
        put(box('HallChain', (.02, .02, CH - .2 - zc), (0, cy, (CH - .2 + zc) / 2), BRASS), g)
        put(lathe_('HallChandelier', [(0, -.28), (.06, -.24), (.11, -.12), (.08, -.02), (.13, .04), (.05, .16), (.03, .32), (0, .34)], BRASS, seg=16, at=(0, cy, zc)), g)
        for k in range(8):
            a = k * TAU_ / 8; ax, ay = math.cos(a), math.sin(a)
            put(box('HallChandelierArm', (.5, .025, .025), (ax * .3, cy + ay * .3, zc - .02), BRASS, rot=(0, 0, a)), g)
            put(lathe_('HallCandleCup', [(0, 0), (.06, .02), (.05, .06), (0, .06)], BRASS, seg=10, at=(ax * .55, cy + ay * .55, zc - .03)), g)
            put(cone('HallCandleStick', .02, .02, .14, (ax * .55, cy + ay * .55, zc + .1), WHT, verts=8), g)
            put(ico('HallFlame', .035, (ax * .55, cy + ay * .55, zc + .2), FLAME, scale=(1, 1, 1.7), sub=1), g)
    # ---- the clerk's counter: panelled oak, a brass grille open at the window, the bell, the ledger, stamps and papers
    CX0, CX1, CY0, CY1, CTOP = -2.6, 2.6, 8.0, 8.7, FL + 1.05
    put(box('HallCounter', (CX1 - CX0, CY1 - CY0, CTOP - FL), (0, (CY0 + CY1) / 2, (FL + CTOP) / 2), OAK), g)
    put(box('HallCounterTop', (CX1 - CX0 + .12, CY1 - CY0 + .12, .06), (0, (CY0 + CY1) / 2, CTOP + .03), OAKD, bevel=.01), g)
    CP = Mesher()
    for x_ in np.linspace(CX0 + .45, CX1 - .45, 6): CP.box((x_, CY0 - .015, FL + .55), (.66, .03, .66))
    CP.box((0, CY0 - .02, FL + .07), (CX1 - CX0, .04, .14))
    CP.out('HallCounterPanels', OAKD, g)
    GR = Mesher(); gy = CY1 - .12; gz0, gz1 = CTOP + .06, CTOP + .9
    for x_ in (CX0 + .04, -.5, .5, CX1 - .04): GR.box((x_, gy, (gz0 + gz1) / 2), (.05, .05, gz1 - gz0))
    GR.box((0, gy, gz1), (CX1 - CX0, .06, .05)); GR.box((0, gy, gz0 + .3), (CX1 - CX0, .03, .02)); GR.box((0, gy, gz1 - .12), (1.0, .03, .03))
    for x_ in np.arange(CX0 + .14, CX1 - .1, .1):
        if abs(x_) > .56: GR.box((x_, gy, (gz0 + gz1) / 2), (.012, .012, gz1 - gz0))
    GR.out('HallGrille', BRASS, g)
    put(box('ClerkBoard', (1.3, .04, .22), (0, gy, gz1 + .16), OAKD, bevel=.01), g)
    letters('ClerkText', 'TOWN CLERK', 'Ultra-Regular.ttf', 1.0, .006, (0, gy - .025, gz1 + .16), GOLD, g, width=1.1, height=.13)
    ez = CTOP + .06
    put(ico('ClerkBell', .06, (.28, CY0 + .2, ez + .03), BRASS, scale=(1, 1, .6), sub=2), g)
    put(cone('ClerkBellBase', .065, .065, .015, (.28, CY0 + .2, ez + .008), OAKD, verts=12), g)
    put(box('LedgerCover', (.44, .31, .01), (-.18, CY0 + .3, ez + .005), mat('HallLedger', 0x5A2A22, .7)), g)
    LG = Mesher()
    for s_ in (-1, 1):
        put(box('LedgerPage', (.2, .28, .012), (-.18 + s_ * .105, CY0 + .3, ez + .016), PAPER, rot=(0, -s_ * .05, 0)), g)
        for k in range(7): LG.box((-.18 + s_ * .105, CY0 + .19 + k * .033, ez + .024), (.15, .006, .002))
    LG.out('LedgerLines', INK, g)
    put(cone('Inkwell', .035, .03, .06, (.05, CY0 + .42, ez + .03), INK, verts=10), g)
    put(box('Pen', (.008, .16, .008), (.1, CY0 + .32, ez + .006), OAKD, rot=(0, 0, .5)), g)
    put(box('StampRack', (.36, .1, .03), (-1.55, CY0 + .3, ez + .015), OAKD), g)
    for k in range(4):
        put(cone('Stamp', .018, .018, .1, (-1.68 + k * .09, CY0 + .3, ez + .08), OAKD, verts=8), g)
        put(ico('StampKnob', .025, (-1.68 + k * .09, CY0 + .3, ez + .14), mat('HallStampKnob', 0x8E2A26, .5), sub=1), g)
    for k in range(5): put(box('ClerkPapers', (.21, .29, .012), (1.6 + r_.uniform(-.03, .03), CY0 + .3, ez + .006 + k * .013), PAPER if k % 2 else PARCH, rot=(0, 0, r_.uniform(-.12, .12))), g)
    # ---- pigeonholes of files behind the counter, drawers below; the seal and the town's name over them
    PX0, PX1, PY0, PZ1 = -2.3, 2.3, IY1 - .42, FL + 2.3
    PH, PA, PB, PL = Mesher(), Mesher(), Mesher(), Mesher()
    PH.box((0, IY1 - .01, (FL + PZ1) / 2), (PX1 - PX0, .02, PZ1 - FL))
    PH.box((0, (PY0 + IY1) / 2, FL + .42), (PX1 - PX0, IY1 - PY0, .84))
    for i in range(6):
        dx_ = PX0 + (i + .5) * (PX1 - PX0) / 6
        for zz in (FL + .22, FL + .62):
            PH.box((dx_, PY0 - .01, zz), ((PX1 - PX0) / 6 - .05, .02, .34)); PL.box((dx_, PY0 - .035, zz), (.14, .03, .03))
    ncol, nrow, zr0 = 10, 5, FL + .9; cw = (PX1 - PX0) / ncol; rh = (PZ1 - .08 - zr0) / nrow
    for i in range(ncol + 1): PH.box((PX0 + i * cw, (PY0 + IY1) / 2, (zr0 + PZ1 - .08) / 2), (.025, IY1 - PY0, PZ1 - .08 - zr0))
    for j in range(nrow + 1): PH.box((0, (PY0 + IY1) / 2, zr0 + j * rh), (PX1 - PX0, IY1 - PY0, .025))
    PH.box((0, (PY0 + IY1) / 2 - .02, PZ1 - .04), (PX1 - PX0 + .1, IY1 - PY0 + .06, .08))
    for i in range(ncol):
        for j in range(nrow):
            if r_.random() < .2: continue
            h_ = r_.uniform(.05, rh * .65); cx_ = PX0 + (i + .5) * cw
            (PA if r_.random() < .6 else PB).box((cx_ + r_.uniform(-.02, .02), PY0 + .2, zr0 + .013 + h_ / 2), (cw * r_.uniform(.55, .8), .3, h_))
    PH.out('HallPigeonholes', OAK, g); PA.out('HallFiles', PAPER, g); PB.out('HallFilesOld', PARCH, g); PL.out('HallDrawerPulls', BRASS, g)
    sz_ = FL + 2.72
    put(cone('HallSeal', .32, .32, .04, (0, IY1 - .04, sz_), OAKD, verts=28, rot=(math.pi / 2, 0, 0)), g)
    put(torus('HallSealRim', .31, .022, (0, IY1 - .065, sz_), GOLD, rot=(math.pi / 2, 0, 0), seg=28, ring=4), g)
    for a, L in ((90, .15), (32, .12), (148, .12), (-18, .07), (198, .07)):   # a gilt maple leaf: five lobes and a stem
        ar = math.radians(a)
        put(ico('SealLeaf', .05, (L * .6 * math.cos(ar), IY1 - .07, sz_ + .03 + L * .6 * math.sin(ar)), GOLD, scale=(.75, .3, L / .05), rot=(0, math.pi / 2 - ar, 0), sub=1), g)
    put(box('SealStem', (.02, .02, .12), (0, IY1 - .07, sz_ - .07), GOLD), g)
    put(box('HallNameBoard', (3.9, .05, .4), (0, IY1 - .03, FL + 3.22), OAKD, bevel=.01), g)
    letters('HallNameInside', 'MAPLEWOOD FALLS', 'Ultra-Regular.ttf', 1.0, .008, (0, IY1 - .06, FL + 3.22), GOLD, g, width=3.5, height=.24)
    # ---- a flag in a brass stand either side of the counter, its cloth hanging in folds
    for sx, col, mk in ((-1, 0x2F5E3E, 0xC0392B), (1, 0x2E4A7A, 0xEFE3C8)):
        fx, fy = sx * 3.3, 9.6
        put(lathe_('FlagStand', [(.22, 0), (.22, .05), (.14, .1), (.06, .2), (.04, .3), (0, .3)], BRASS, seg=16, at=(fx, fy, FL)), g)
        put(cone('FlagStaff', .022, .018, 2.6, (fx, fy, FL + 1.55), OAKD, verts=8), g)
        put(ico('FlagStaffBall', .05, (fx, fy, FL + 2.9), GOLD, sub=1), g)
        FM = Mesher()
        for k in range(3):
            FM.box((fx - sx * (.16 + k * .22), fy + (.03 if k % 2 else -.03), FL + 2.25), (.23, .02, 1.05), rot=(0, 0, .3 if k % 2 else -.3))
        FM.out('HallFlagCloth', mat('HallFlag%06X' % col, col, .8), g)
        put(box('HallFlagMark', (.18, .025, .18), (fx - sx * .38, fy - .045, FL + 2.3), mat('HallFlagMark%06X' % mk, mk, .7), rot=(0, math.pi / 4, 0)), g)
        put(box('HallFlagFringe', (.68, .03, .04), (fx - sx * .38, fy, FL + 1.71), GOLD), g)
    # ---- a grandfather clock on the right wall
    ccx, ccy = IX - .2, 5.52
    for (z0_, z1_, sy_, sx_) in ((FL, FL + .5, .56, .36), (FL + .5, FL + 1.55, .42, .3), (FL + 1.55, FL + 2.15, .54, .36), (FL + 2.15, FL + 2.3, .6, .4)):
        put(box('ClockCase', (sx_, sy_, z1_ - z0_), (ccx, ccy, (z0_ + z1_) / 2), OAKD, bevel=.01), g)
    put(cone('ClockDial', .2, .2, .02, (ccx - .19, ccy, FL + 1.85), PAPER, verts=24, rot=(0, math.pi / 2, 0)), g)
    put(torus('ClockDialRim', .2, .018, (ccx - .2, ccy, FL + 1.85), BRASS, rot=(0, math.pi / 2, 0), seg=24, ring=4), g)
    CK = Mesher()
    for k in range(12):
        a = k * TAU_ / 12; CK.box((ccx - .203, ccy + .16 * math.cos(a), FL + 1.85 + .16 * math.sin(a)), (.004, .02, .02))
    CK.box((ccx - .206, ccy - .05, FL + 1.85 + .04), (.004, .018, .12), rot=(.9, 0, 0)); CK.box((ccx - .208, ccy + .04, FL + 1.85 + .06), (.004, .014, .15), rot=(-.6, 0, 0))
    CK.out('ClockMarks', INK, g)
    put(box('ClockWindow', (.01, .2, .62), (ccx - .155, ccy, FL + 1.05), GLASS), g)
    put(box('ClockRod', (.01, .01, .45), (ccx - .1, ccy, FL + 1.12), BRASS), g)
    put(cone('ClockBob', .08, .08, .02, (ccx - .1, ccy, FL + .86), BRASS, verts=16, rot=(0, math.pi / 2, 0)), g)
    # ---- the notice board on the left wall: cork in an oak frame, notes and their pins
    nbx, nby, nbz = -IX, 5.52, FL + 1.78
    put(box('NoticeFrame', (.05, 1.4, .95), (nbx + .025, nby, nbz), OAK, bevel=.01), g)
    put(box('NoticeCork', (.03, 1.28, .83), (nbx + .045, nby, nbz), CORK), g)
    NOTE_C = (PAPER, mat('HallNoteYellow', 0xF4E7A0, .8), mat('HallNoteBlue', 0xC9DDEA, .8), mat('HallNotePink', 0xF2C9C4, .8))
    NL, PN = Mesher(), Mesher()
    for (u_, z_, nw, nh) in ((-.42, .2, .26, .3), (-.1, .24, .22, .24), (.25, .22, .3, .2), (.48, .14, .18, .26), (-.45, -.18, .22, .2), (-.14, -.12, .26, .3), (.2, -.16, .22, .24), (.47, -.2, .2, .18)):
        put(box('Note', (.005, nw, nh), (nbx + .063, nby + u_, nbz + z_), NOTE_C[int((u_ + 1) * 7 + z_ * 3) % 4]), g)
        PN.box((nbx + .07, nby + u_, nbz + z_ + nh / 2 - .03), (.016, .016, .016))
        for k in range(max(2, int(nh / .05) - 1)): NL.box((nbx + .067, nby + u_ - .01 * (k % 2), nbz + z_ + nh / 2 - .07 - k * .04), (.002, nw * (.75 if k % 3 else .5), .007))
    NL.out('NoticeLines', INK, g); PN.out('NoticePins', mat('HallPin', 0xC0392B, .4), g)
    put(box('NoticePlate', (.02, .4, .08), (nbx + .06, nby, nbz + .53), BRASS), g)
    # ---- portraits of old mayors in gilt frames, two on each wall
    SITTERS = ((0x2E2A28, 0xE2B08A, 0x9A9A96), (0x3E2B23, 0xC88A64, 0x2A1A14), (0x2E3A4A, 0xF0C8A8, 0xB0623A), (0x4A3A30, 0xD8A07A, 0xE6E0D2))
    for k, (sx, py) in enumerate(((-1, 3.17), (-1, 7.87), (1, 3.17), (1, 7.87))):
        coat, skin, hair = SITTERS[k]; x0 = sx * IX; inn = -sx; pz = FL + 2.0
        FR = Mesher()
        FR.box((x0 + inn * .03, py, pz + .48), (.06, .82, .08)); FR.box((x0 + inn * .03, py, pz - .48), (.06, .82, .08))
        FR.box((x0 + inn * .03, py - .37, pz), (.06, .08, 1.04)); FR.box((x0 + inn * .03, py + .37, pz), (.06, .08, 1.04))
        FR.out('PortraitFrame', GOLD, g)
        put(box('PortraitCanvas', (.02, .66, .88), (x0 + inn * .02, py, pz), mat('HallCanvas', 0x2E3A32, .9)), g)
        put(ico('PortraitGlow', .3, (x0 + inn * .031, py, pz + .05), mat('HallCanvasLight', 0x5A6A52, .9), scale=(.03, .9, 1.2), sub=2), g)
        put(ico('PortraitCoat', .26, (x0 + inn * .04, py, pz - .3), mat('HallCoat%06X' % coat, coat, .8), scale=(.12, 1.1, .7), sub=2), g)
        put(box('PortraitCollar', (.01, .1, .1), (x0 + inn * .05, py, pz - .12), PAPER, rot=(math.pi / 4, 0, 0)), g)
        put(ico('PortraitFace', .11, (x0 + inn * .045, py, pz + .04), mat('HallSkin%06X' % skin, skin, .8), scale=(.2, .85, 1.1), sub=2), g)
        put(ico('PortraitHair', .12, (x0 + inn * .04, py, pz + .1), mat('HallHair%06X' % hair, hair, .8), scale=(.18, .9, .8), sub=2), g)
        put(box('PortraitPlate', (.02, .22, .05), (x0 + inn * .05, py, pz - .4), BRASS), g)
    # ---- radiators under the side windows
    RM = Mesher()
    for sx in (-1, 1):
        for u_ in (SW[0], SW[2]):
            xr = sx * (IX - .1)
            for k in range(16): RM.box((xr, u_ - .45 + k * .06, FL + .4), (.12, .035, .5))
            for zz in (FL + .16, FL + .64): RM.box((xr, u_, zz), (.1, .96, .04))
            for dy in (-.4, .4): RM.box((xr, u_ + dy, FL + .07), (.06, .06, .14))
    RM.out('HallRadiators', RAD, g)
    # ---- benches either side of the door, facing in
    BN = Mesher()
    for sx in (-1, 1):
        bx_, by_ = sx * 1.85, IY0 + .32
        BN.box((bx_, by_ + .02, FL + .45), (1.5, .42, .05)); BN.box((bx_, by_ - .19, FL + .78), (1.5, .05, .52), rot=(-.1, 0, 0))
        for e in (-1, 1):
            BN.box((bx_ + e * .73, by_, FL + .35), (.05, .46, .7)); BN.box((bx_ + e * .73, by_ + .02, FL + .7), (.08, .5, .04))
        BN.box((bx_, by_ + .15, FL + .15), (1.4, .04, .1))
    BN.out('HallBenches', OAK, g)
    # ---- the founding charter in a glass case, the visitors' book on a lectern
    tx_, ty_ = -2.3, 4.7
    put(box('CharterTable', (.9, .6, .05), (tx_, ty_, FL + .86), OAKD, bevel=.01), g)
    for a_ in (-1, 1):
        for b_ in (-1, 1): put(box('CharterLeg', (.05, .05, .84), (tx_ + a_ * .4, ty_ + b_ * .25, FL + .42), OAKD), g)
    put(box('CharterApron', (.82, .52, .1), (tx_, ty_, FL + .78), OAKD), g)
    put(box('CharterCloth', (.8, .5, .01), (tx_, ty_, FL + .893), mat('HallVelvet', 0x5A1E22, .9)), g)
    put(box('Charter', (.5, .38, .004), (tx_, ty_, FL + .9), PARCH, rot=(0, 0, .06)), g)
    CL = Mesher()
    for k in range(9): CL.box((tx_ + .01 * math.sin(.06), ty_ + .14 - k * .03, FL + .903), (.38 - (.16 if k == 0 else 0), .006, .002), rot=(0, 0, .06))
    CL.out('CharterLines', INK, g)
    put(cone('CharterSeal', .035, .035, .01, (tx_ + .15, ty_ - .13, FL + .905), mat('HallWax', 0xA02A22, .5), verts=12), g)
    put(box('CharterCase', (.82, .52, .22), (tx_, ty_, FL + 1.0), GLASS), g)
    for a_ in (-1, 1):
        for b_ in (-1, 1): put(box('CharterCaseEdge', (.02, .02, .22), (tx_ + a_ * .41, ty_ + b_ * .26, FL + 1.0), BRASS), g)
    lx_, ly_, lt = 2.1, 2.9, -.35
    put(lathe_('LecternFoot', [(.26, 0), (.26, .04), (.08, .1), (0, .1)], OAKD, seg=16, at=(lx_, ly_, FL)), g)
    put(box('LecternPost', (.1, .1, .96), (lx_, ly_, FL + .56), OAKD), g)
    put(box('LecternTop', (.46, .38, .04), (lx_, ly_, FL + 1.08), OAKD, rot=(0, lt, 0)), g)
    nx_, nz_ = math.sin(lt), math.cos(lt)
    for s_ in (-1, 1): put(box('VisitorsPage', (.3, .18, .012), (lx_ + nx_ * .03, ly_ + s_ * .093, FL + 1.08 + nz_ * .03), PAPER, rot=(0, lt, 0)), g)
    put(box('VisitorsCover', (.33, .39, .01), (lx_ + nx_ * .022, ly_, FL + 1.08 + nz_ * .022), mat('HallLedger', 0x5A2A22, .7), rot=(0, lt, 0)), g)
    put(box('Quill', (.005, .2, .03), (lx_ + .12, ly_ + .05, FL + 1.18), PAPER, rot=(.4, lt, .3)), g)
    # ---- potted firs by the door, and a decorated tree in the back corner with gifts under it
    for sx in (-1, 1):
        put(lathe_('HallPot', [(.18, 0), (.24, .4), (.27, .42), (.27, .47), (0, .47)], POT, seg=16, at=(sx * 6.15, .85, FL)), g)
        shrub(g, sx * 6.15, .85, FL + .78, r=.3, name='HallPotFir')
    tcx, tcy = -5.5, 9.6
    put(lathe_('TreeTub', [(.3, 0), (.34, .32), (.36, .34), (0, .34)], mat('HallTub', 0x8E2A26, .7), seg=16, at=(tcx, tcy, FL)), g)
    put(cone('TreeTrunk', .06, .06, .3, (tcx, tcy, FL + .45), OAKD, verts=8), g)
    TIERS = ((.95, .9, .5), (.78, .8, .95), (.6, .75, 1.4), (.42, .7, 1.85), (.24, .55, 2.25))
    for r1, h, z in TIERS: put(cone('HallTree', r1, .02, h, (tcx, tcy, FL + z + h / 2), EVER, verts=12), g)
    BAUB = (metal('HallBaubleRed', 0xB8322B, .25), GOLD, metal('HallBaubleBlue', 0x2E4A7A, .25))
    for k in range(30):
        r1, h, z = TIERS[k % 5]; t = r_.uniform(.15, .8); a = r_.uniform(0, TAU_); rr = r1 * (1 - t) + .03
        put(ico('Bauble', .045, (tcx + rr * math.cos(a), tcy + rr * math.sin(a), FL + z + h * t), BAUB[k % 3], sub=1), g)
    put(ico('TreeStar', .1, (tcx, tcy, FL + 2.88), GOLD, scale=(1, .35, 1), sub=1), g)
    for (gx_, gy_, gs, gc) in ((-.55, -.55, .3, 0x8E2A26), (.45, -.6, .24, 0x2F5E3E), (-.1, -.85, .2, 0xC9A86A)):
        put(box('Gift', (gs, gs, gs * .8), (tcx + gx_, tcy + gy_, FL + gs * .4), mat('HallGift%06X' % gc, gc, .7)), g)
        put(box('GiftRibbon', (gs + .01, .04, gs * .8 + .01), (tcx + gx_, tcy + gy_, FL + gs * .4), GOLD), g)
        put(box('GiftRibbon', (.04, gs + .01, gs * .8 + .01), (tcx + gx_, tcy + gy_, FL + gs * .4), GOLD), g)
def townhall_bld(key, front, f, w, d, seed=1):
    """The town hall on the square's north side (Christian, 2026-12-13, from his photos of a courthouse and a small town
    hall), walk-in like the shops (shop_townhall.tscn). A two-storey hall of old red brick on a white limestone base; a portico of six tall fluted
    columns with leafy capitals across the middle, carrying a white entablature with TOWN HALL in gilt letters and a
    pediment with a round window in its brick; a balcony with an iron railing behind the columns; tall windows in white
    surrounds (round-headed below, keystones above), brick pilasters, a dentilled cornice right round, a slate hip roof,
    and on its ridge a white clock cupola with a lit belfry under a gilt dome. Wide stone steps between cheek walls with
    urns, lanterns either side of a green double door under a fanlight, a wreath, a flagpole, snow on every ledge."""
    r_ = _r.Random(seed)
    g = empty('HallBody', (0, 0, 0))
    BR, LIME, WHT = mat('HallBrick', 0x8E3A2C, .9), mat('HallLimestone', 0xE4DDCD, .85), mat('HallWhite', 0xF1ECE0, .7)
    SLATE, DOORM, GOLD = mat('HallSlate', 0x4A505A, .85), mat('HallDoor', 0x2E4A3E, .55), metal('HallGold', 0xC9A04A, .3)
    STEP, IRON = mat('HallStep', 0xCFC8B8, .9), mat('LanternIron', 0x2A2826, .5)
    FAN, BELL = glow('HallFanlight', 0xFFD9A0, 2.2, .2), glow('HallBelfry', 0xFFC978, 1.6, .3)
    CF = glow('ClockFace', 0xF6E7C4, 1.4, .4); HD = mat('ClockHands', 0x2A2220, .6)
    X2 = w / 2; FL = .9; Z1 = FL + 3.9; E0 = FL + 6.5; RZ = FL + 7.5; CT = RZ + .15   # floor, string course, entablature, eaves, cornice top
    PX, PD = 4.6, 2.8                                            # the portico's half width and depth (out from the wall, -y)
    CY = -PD + .5; CXS = (-4.1, -2.46, -.82, .82, 2.46, 4.1)     # the columns' line and their x
    W_, T_, S_, GL, GD, IR, SNOWM, GC = (Mesher() for _ in range(8))  # brick, white trim, limestone, lit and dark glass, iron, ledge snow, clear glass
    T = .3; DW, DH = 1.7, 2.9                                    # the walls' thickness; the double door
    def box_(M, c, s, rot=None): M.box(c, s, rot)
    # ---- the brick body on a limestone base, pilasters, a string course and the entablature right round
    box_(S_, (0, d / 2, (FL - .4) / 2), (w + .16, d + .16, FL + .4))
    for yy in (-.09, d + .09): stones(S_, -X2 - .08, X2 + .08, yy, -.3, FL, d=.04, rows=3, seed=seed + int(yy))
    for sx in (-1, 1): stones(S_, -.08, d + .08, sx * (X2 + .09), -.3, FL, d=.04, axis='y', rows=3, seed=seed + 5 + sx)
    for a_, b_ in ((-X2 - .13, -DW / 2 - .3), (DW / 2 + .3, X2 + .13)): box_(T_, ((a_ + b_) / 2, -.065, FL + .06), (b_ - a_, .13, .12))   # the water table, open at the door
    box_(T_, (0, d + .065, FL + .06), (w + .26, .13, .12))
    for sx in (-1, 1): box_(T_, (sx * (X2 + .065), d / 2, FL + .06), (.13, d, .12))
    for sx in (-1, 1):                                            # corner pilasters, and two down each side
        for yy in (0.0, d):
            box_(W_, (sx * (X2 - .3), yy + (-.05 if yy == 0 else .05), (FL + E0) / 2), (.7, .22, E0 - FL))
            box_(W_, (sx * (X2 + .05), yy + (.3 if yy == 0 else -.3), (FL + E0) / 2), (.22, .7, E0 - FL))
        for yy in (d / 3, 2 * d / 3): box_(W_, (sx * (X2 + .05), yy, (FL + E0) / 2), (.22, .6, E0 - FL))
    for z_, h_, o_ in ((Z1, .22, .1), (E0 + .18, .36, .08), (E0 + .62, .5, .04)):   # string course, architrave, frieze
        box_(T_, (0, d / 2, z_), (w + 2 * o_ + .2, d + 2 * o_ + .2, h_))
    box_(T_, (0, d / 2, RZ - .02), (w + .9, d + .9, .16)); box_(T_, (0, d / 2, RZ + .1), (w + 1.0, d + 1.0, .1))   # the cornice's corona
    for sx in (-1, 1):   # dentils under it, right round
        for t in np.arange(-X2 - .3, X2 + .3, .26):
            for yy in (-.36, d + .36): box_(T_, (t, yy, RZ - .16), (.12, .12, .14))
        for t in np.arange(-.25, d + .3, .26): box_(T_, (sx * (X2 + .36), t, RZ - .16), (.12, .12, .14))
    # ---- windows: glass, white surrounds, muntins, sills; round heads on the ground floor, keystones above
    def window(face, u, zb, ww, wh, arched, lit=None, clear=False):
        lit = r_.random() < .75 if lit is None else lit; G = GC if clear else GL if lit else GD   # clear: real glass, a hole behind it
        if face in ('front', 'back'):
            yo = 0.0 if face == 'front' else d; sg = -1 if face == 'front' else 1
            P = lambda a, b, z: (u + a, yo + sg * b, z); S = lambda sa, sb, sz: (sa, sb, sz)
        else:
            xo = face * X2; sg = face
            P = lambda a, b, z: (xo + sg * b, u + a, z); S = lambda sa, sb, sz: (sb, sa, sz)
        box_(G, P(0, .01, zb + wh / 2), S(ww, .02, wh))
        for a_ in (-ww / 2 - .07, ww / 2 + .07): box_(T_, P(a_, .05, zb + wh / 2), S(.14, .1, wh))
        box_(T_, P(0, .05, zb + wh / 2), S(.05, .06, wh)); box_(T_, P(0, .05, zb + wh * .5), S(ww, .06, .05))
        for k in (1, 3): box_(T_, P(0, .04, zb + wh * k / 4), S(ww, .04, .03))
        box_(T_, P(0, .1, zb - .06), S(ww + .36, .2, .1)); box_(SNOWM, P(0, .12, zb + .005), S(ww + .3, .16, .03))   # sill and its snow
        if arched:
            R = ww / 2 + .07; n = 9
            rg = [P(R * .9 * math.cos(math.pi * k / 12), .012, zb + wh + R * .9 * math.sin(math.pi * k / 12)) for k in range(13)]   # the fanlight
            put(poly('HallWinFan', [P(0, .012, zb + wh)] + rg, [tuple([0] + list(range(1, 14))), tuple([0] + list(range(13, 0, -1)))], WLIT if lit else WDARK), g)
            for k in range(n):
                a = math.pi * (k + .5) / n; cx_, cz_ = R * math.cos(a), R * math.sin(a)
                box_(T_, P(cx_, .06, zb + wh + cz_), S(.16, .12, .3 if k == n // 2 else .2), (0, -(a - math.pi / 2), 0) if face in ('front', 'back') else ((a - math.pi / 2), 0, 0))
            hole_top = zb + wh + R
        else:
            box_(T_, P(0, .06, zb + wh + .12), S(ww + .4, .12, .24)); box_(T_, P(0, .09, zb + wh + .18), S(.24, .1, .34))   # lintel, keystone
            box_(SNOWM, P(0, .1, zb + wh + .25), S(ww + .36, .12, .03))
            hole_top = zb + wh + .24
        return hole_top
    GW, GH, UW, UH = 1.0, 2.4, 1.0, 1.9
    gz, uz = FL + .7, Z1 + .5
    FW, SW = (-5.6, -3.28, 3.28, 5.6), (2.0, 4.35, 6.7, 9.05)   # the ground floor's real windows: front and each side
    for u in FW: window('front', u, gz, GW, GH, True, True, True)
    for u in (-5.6, -3.28, -1.64, 0.0, 1.64, 3.28, 5.6): window('front', u, uz, UW, UH, False)
    for sx in (-1, 1):
        for u in SW: window(sx, u, gz, GW, GH, True, True, True); window(sx, u, uz, UW, UH, False)
    for u in (-4.5, -1.5, 1.5, 4.5): window('back', u, gz, GW, GH, False); window('back', u, uz, UW, UH, False)
    # ---- the door: a green double door with raised panels under a lit fanlight, in a white surround with a cornice
    LW = DW / 2 - .01
    put(box('HallDoor', (LW, .08, DH - .01), (DW / 4, .06, FL + DH / 2), DOORM, bevel=.01), g)   # the fixed right leaf
    PN = Mesher()
    for zc_, hh in ((.55, .7), (1.75, 1.3)):
        for yy in (.0, .12): PN.box((DW / 4, yy, FL + zc_), (LW - .3, .04, hh))
    PN.out('HallDoorPanels', DOORM, g)
    put(ico('HallKnob', .04, (.12, -.02, FL + 1.1), GOLD), g)
    pts = [(.85 * math.cos(math.pi * k / 16), .85 * math.sin(math.pi * k / 16)) for k in range(17)]
    put(poly('HallFan', [(0, -.03, FL + DH + .05)] + [(x_, -.03, FL + DH + .05 + z_) for x_, z_ in pts], [tuple([0] + list(range(17, 0, -1)))], FAN), g)
    for k in range(5): a = math.pi * (k + 1) / 6; box_(T_, (.4 * math.cos(a), -.05, FL + DH + .05 + .4 * math.sin(a)), (.03, .03, .8), (0, -(a - math.pi / 2), 0))
    for sx in (-1, 1): box_(T_, (sx * (DW / 2 + .2), -.08, FL + (DH + .9) / 2), (.3, .16, DH + .9))
    box_(T_, (0, -.1, FL + DH + 1.0), (DW + .9, .2, .22)); box_(T_, (0, -.14, FL + DH + 1.15), (DW + 1.1, .28, .1))
    wreath(g, DW / 4, -.04, FL + 2.0, r=.24)   # on the fixed leaf, so it stays put when the other swings
    for sx in (-1, 1): lantern(g, sx * 1.45, -.02, FL + 2.3)
    # ---- the portico: a limestone deck, steps between cheek walls, six fluted columns, the entablature and pediment
    box_(S_, (0, -PD / 2, (FL - .4) / 2), (2 * PX + .3, PD, FL + .4))
    NS = 5; SD = .36
    for k in range(NS):   # the steps, down and out from the deck
        zt = FL * (NS - k - 1) / NS + FL / NS
        put(box('HallStep', (2 * PX - .6, SD + .02, zt + .4), (0, -PD - SD / 2 - k * SD, (zt - .4) / 2), STEP), g)
        put(box('HallStepSnow', (2 * PX - .7, .1, .03), (0, -PD - k * SD - .06, zt + .015), SNOW), g)
    for sx in (-1, 1):   # cheek walls with an urn of evergreens on each
        cx_ = sx * (PX - .05)
        box_(S_, (cx_, -PD - NS * SD / 2 + .1, (FL + .5 - .4) / 2), (.6, NS * SD + .2, FL + .5 + .4))
        box_(T_, (cx_, -PD - NS * SD / 2 + .1, FL + .55), (.72, NS * SD + .32, .1))
        uy = -PD - NS * SD + .4
        put(lathe_('HallUrn', [(.16, 0), (.2, .06), (.12, .14), (.12, .2), (.26, .32), (.34, .5), (.36, .62), (.3, .66), (0, .66)], WHT, seg=20, at=(cx_, uy, FL + .6)), g)
        shrub(g, cx_, uy, FL + 1.42, r=.26, name='HallUrnFir')
    for cx_ in CXS:
        put(lathe_('HallColumnBase', [(.48, 0), (.48, .14), (.42, .16), (.42, .2), (.4, .26), (.36, .3), (.33, .34)], WHT, seg=24, at=(cx_, CY, FL)), g)
        box_(T_, (cx_, CY, FL + .07), (.96, .96, .14))
        prof = [(.33, .34, True)] + [(.33 - .04 * (t / 8) ** 1.5, .34 + (E0 - FL - 1.06) * t / 8, True) for t in range(1, 9)] + [(.3, E0 - FL - .7), (.32, E0 - FL - .66)]
        put(lathe_('HallColumn', prof, WHT, seg=32, at=(cx_, CY, FL), flutes=16, fdepth=.12), g)
        cz = E0 - .7   # the capital: a bell wreathed in two rows of leaves, volutes at the corners, a square abacus
        put(lathe_('HallCapital', [(.3, 0), (.32, .1), (.36, .3), (.42, .5), (.46, .58), (0, .58)], WHT, seg=24, at=(cx_, CY, cz)), g)
        for rw, (zl, hl, rl) in enumerate(((.05, .3, .33), (.22, .32, .38))):
            for k in range(8):
                a = (k + .5 * rw) * TAU_ / 8; lx, ly = cx_ + rl * math.cos(a), CY + rl * math.sin(a)
                put(ico('HallLeaf', .09, (lx, ly, cz + zl + hl * .55), WHT, scale=(.7, 1.0, 1.9), rot=(0, 0, a), sub=1), g)
        for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            put(torus('HallVolute', .08, .035, (cx_ + a_ * .37, CY + b_ * .37, cz + .5), WHT, rot=(math.pi / 2, 0, math.atan2(b_, a_) + math.pi / 2), seg=12, ring=5), g)
        box_(T_, (cx_, CY, E0 - .06), (.9, .9, .12))
    # the entablature over the portico (one block, its soffit the porch ceiling) and the gilt name on its frieze
    box_(T_, (0, -PD / 2, (E0 + RZ) / 2), (2 * PX + .3, PD, RZ - E0))
    box_(T_, (0, -PD / 2 - .2, RZ - .02), (2 * PX + .9, PD + .6, .16)); box_(T_, (0, -PD / 2 - .2, RZ + .1), (2 * PX + 1.0, PD + .7, .1))
    for t in np.arange(-PX - .3, PX + .35, .26): box_(T_, (t, -PD - .36, RZ - .16), (.12, .12, .14))
    letters('HallName', 'TOWN HALL', 'Ultra-Regular.ttf', 1.0, .03, (0, -PD - .02, E0 + .58), GOLD, g, width=4.6, height=.34)
    # the balcony behind the columns at the upper floor: a slab on the string course and an iron railing
    box_(S_, (0, -.55, Z1 - .02), (2 * PX - .4, 1.1, .16))
    for t in np.arange(-PX + .3, PX - .25, .12): box_(IR, (t, -1.05, Z1 + .5), (.025, .025, .9))
    for z_ in (Z1 + .1, Z1 + .95): box_(IR, (0, -1.05, z_), (2 * PX - .5, .05, .05))
    for sx in (-1, 1): box_(IR, (sx * (PX - .25), -.55, Z1 + .95), (.05, 1.0, .05))
    put(box('BalconySnow', (2 * PX - .55, .9, .05), (0, -.55, Z1 + .085), SNOW), g)
    # the pediment: brick tympanum, white raking cornices with dentils, a round lit window, snow along its slopes
    PP = math.radians(22); PR = (PX + .5) * math.tan(PP); yf = -PD - .25
    put(poly('HallTympanum', [(-PX - .3, yf, CT), (PX + .3, yf, CT), (0, yf, CT + PR - .2), (-PX - .3, yf + .3, CT), (PX + .3, yf + .3, CT), (0, yf + .3, CT + PR - .2)],
             [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], BR), g)
    ls = (PX + .5) / math.cos(PP)
    for sx in (-1, 1):
        put(box('HallRake', (ls + .05, .42, .22), (sx * (PX + .5) / 2, yf + .05, CT + PR / 2), WHT, rot=(0, sx * PP, 0)), g)
        put(box('HallRakeSnow', (ls, .4, .06), (sx * (PX + .5) / 2 - sx * .02, yf + .05, CT + PR / 2 + .14), SNOW, rot=(0, sx * PP, 0)), g)
        for k in range(1, int(ls / .26)):
            t = k * .26; px_ = sx * (PX + .5 - t * math.cos(PP)); pz_ = CT + t * math.sin(PP) - .17
            box_(T_, (px_, yf - .1, pz_), (.1, .12, .1), (0, sx * PP, 0))
    put(torus('HallOculusRim', .5, .08, (0, yf - .02, CT + PR * .42), WHT, rot=(math.pi / 2, 0, 0), seg=24, ring=6), g)
    put(cone('HallOculus', .46, .46, .04, (0, yf + .01, CT + PR * .42), FAN, verts=24, rot=(math.pi / 2, 0, 0)), g)
    for k in range(4): a = k * math.pi / 4; box_(T_, (0, yf - .01, CT + PR * .42), (.9, .03, .03), (0, a, 0))
    # ---- the roofs: the portico's gable runs back into a slate hip over the hall
    for sx in (-1, 1):
        xc = sx * (PX + .5) / 2; zc = CT + PR / 2
        L_ = PD + 4.2; yc = -PD - .3 + L_ / 2
        put(box('HallPorticoRoof', (ls + .05, L_, .16), (xc - sx * .02, yc, zc + .17), SLATE, rot=(0, sx * PP, 0)), g)
        put(box('HallPorticoSnow', (ls - .2, L_ - .3, .08), (xc - sx * .04, yc, zc + .29), SNOW, rot=(0, sx * PP, 0)), g)
    HP = math.radians(26); o = .5; rise = (d / 2 + o) * math.tan(HP); z0 = CT + .02
    ex, ey0, ey1 = X2 + o, -o, d + o; rx = X2 - d / 2
    def hip(name, m, lift, inset):
        z = z0 + lift; e = inset
        v = [(-ex + e, ey0 + e, z), (ex - e, ey0 + e, z), (ex - e, ey1 - e, z), (-ex + e, ey1 - e, z), (-rx, d / 2, z + rise - e * .4), (rx, d / 2, z + rise - e * .4)]
        v += [(x_, y_, z_ - .14) for (x_, y_, z_) in v]
        f_ = [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4), (6, 9, 8, 7)]
        f_ += [(0, 6, 7, 1), (1, 7, 8, 2), (2, 8, 9, 3), (3, 9, 6, 0)]
        put(poly(name, v, f_, m), g)
    hip('HallRoof', SLATE, 0, 0); hip('HallRoofSnow', SNOW, .1, .12)
    for sx in (-1, 1): chimney(g, sx * 4.2, d * .8, CT + .6, CT + rise + .6, w=.7, seed=seed + sx)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -o + .05, z0 - .1) for x_ in np.arange(-ex + .2, ex, .28) if abs(x_) > PX + .7] +
            [(x_, -PD - .55, CT - .2) for x_ in np.arange(-PX - .4, PX + .4, .3)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    # ---- the cupola on the ridge: a white clock stage, a lit belfry of eight columns, a gilt dome and finial
    cy_ = d / 2; zb = CT + rise - .6
    put(box('HallCupolaBase', (3.0, 3.0, 2.6), (0, cy_, zb + 1.3), WHT), g)
    box_(T_, (0, cy_, zb + 2.68), (3.3, 3.3, .2)); box_(T_, (0, cy_, zb + 1.0), (3.12, 3.12, .12))
    put(box('HallCupolaSnow', (3.2, 3.2, .06), (0, cy_, zb + 2.81), SNOW), g)
    for k in range(4):
        ang = k * math.pi / 2; ox, oy = math.sin(ang), -math.cos(ang)
        put(cone('ClockFace', .62, .62, .05, (ox * 1.52, cy_ + oy * 1.52, zb + 1.85), CF, verts=24, rot=(math.pi / 2, 0, ang)), g)
        put(torus('ClockRim', .62, .06, (ox * 1.55, cy_ + oy * 1.55, zb + 1.85), GOLD, rot=(math.pi / 2, 0, ang), seg=24, ring=5), g)
        Hm = Mesher()
        Hm.box((ox * 1.58, cy_ + oy * 1.58, zb + 1.85 + .2), (.05 if oy else .035, .035 if oy else .05, .42))
        Hm.box((ox * 1.58 + (.13 if oy else 0), cy_ + oy * 1.58 + (0 if oy else .13), zb + 1.85), (.28 if oy else .035, .035 if oy else .28, .05))
        Hm.out('Hands', HD, g)
    zbe = zb + 2.78; RB = 1.15
    put(cone('HallBelfryGlow', .85, .85, 1.7, (0, cy_, zbe + .85), BELL, verts=8), g)
    for k in range(8):
        a = (k + .5) * TAU_ / 8
        put(lathe_('HallBelfryColumn', [(.12, 0), (.1, .1), (.09, 1.55), (.12, 1.62), (.12, 1.7)], WHT, seg=10, at=(RB * math.cos(a), cy_ + RB * math.sin(a), zbe)), g)
        a2 = (k + 1.5) * TAU_ / 8; mx, my = RB * (math.cos(a) + math.cos(a2)) / 2, RB * (math.sin(a) + math.sin(a2)) / 2
        box_(T_, (mx, cy_ + my, zbe + .45), (RB * .77, .05, .05), (0, 0, math.atan2(my, mx) + math.pi / 2))
    put(lathe_('HallBelfryCornice', [(1.25, 0), (1.42, .12), (1.42, .26), (1.1, .3), (1.0, .42), (0, .42)], WHT, seg=8, at=(0, cy_, zbe + 1.7), rot0=TAU_ / 16), g)
    put(lathe_('HallBelfryFloor', [(1.4, 0), (1.4, .1), (0, .1)], WHT, seg=8, at=(0, cy_, zbe - .02), rot0=TAU_ / 16), g)
    dome = [(1.0 * math.cos(math.pi / 2 * t / 10), 1.05 * math.sin(math.pi / 2 * t / 10)) for t in range(11)]
    put(lathe_('HallDome', [(r_, z_) for r_, z_ in dome], GOLD, seg=32, at=(0, cy_, zbe + 2.12)), g)
    put(torus('HallDomeSnow', .98, .07, (0, cy_, zbe + 2.16), SNOW, seg=32, ring=5), g)
    put(lathe_('HallLanternTop', [(.18, 0), (.18, .4), (.24, .44), (.02, .7)], WHT, seg=12, at=(0, cy_, zbe + 3.15)), g)
    put(ico('HallFinialBall', .11, (0, cy_, zbe + 3.95), GOLD, sub=2), g)
    put(cone('HallFinial', .03, .005, .7, (0, cy_, zbe + 4.35), GOLD, verts=6), g)
    # ---- a flagpole on the lawn, and snow drifted along the base
    put(cone('FlagPole', .06, .035, 8.5, (X2 + 2.0, -2.4, 4.25), mat('Pole', 0xC9CDD2, .3), verts=10), g)
    put(ico('FlagPoleBall', .1, (X2 + 2.0, -2.4, 8.55), GOLD, sub=1), g)
    put(box('Flag', (1.6, .02, 1.0), (X2 + 2.0 + .82, -2.4, 7.9), mat('FlagGreen', 0x2F5E3E, .7)), g)
    put(box('FlagLeaf', (.44, .025, .44), (X2 + 2.82, -2.4, 7.9), mat('FlagMaple', 0xC0392B, .6), rot=(0, math.pi / 4, 0)), g)
    put(cone('FlagBase', .35, .3, .3, (X2 + 2.0, -2.4, .15), LIME, verts=10), g)
    put(blob('Drift', [{'co': (sx * (X2 + .35), d * t, 0), 'r': .3, 'size': (1.2, 2.8, .5)} for sx in (-1, 1) for t in (.25, .7)]
             + [{'co': (sx * (PX + 1.4 + k * 1.3), -.35, 0), 'r': .3, 'size': (1.4, 1.0, .45)} for sx in (-1, 1) for k in range(2)], SNOW, res=.07, ratio=.4), g)
    for sx in (-1, 1): shrub(g, sx * (PX + 1.2), -.7, .25, r=.36); shrub(g, sx * (X2 - .6), -.7, .25, r=.32)
    # the brick walls, hollow now: openings for the door and the ground floor's real windows (the back's stay blind, behind the clerk)
    FH = [(u - GW / 2, u + GW / 2, gz, gz + GH) for u in FW] + [(-DW / 2, DW / 2, FL, FL + DH)]
    SH_ = [(u - GW / 2, u + GW / 2, gz, gz + GH) for u in SW]
    for a_, b_, c_, e_ in rects(-X2, X2, FL, RZ, FH): box_(W_, ((a_ + b_) / 2, T / 2, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    box_(W_, (0, d - T / 2, (FL + RZ) / 2), (w, T, RZ - FL))
    for sx in (-1, 1):
        for a_, b_, c_, e_ in rects(T, d - T, FL, RZ, SH_): box_(W_, (sx * (X2 - T / 2), (a_ + b_) / 2, (c_ + e_) / 2), (T, b_ - a_, e_ - c_))
    for M_, m_, n_ in ((W_, BR, 'HallBrickWork'), (T_, WHT, 'HallTrim'), (S_, LIME, 'HallLimestone'), (GL, WLIT, 'Glass'), (GD, WDARK, 'GlassDark'), (IR, IRON, 'HallRail'), (SNOWM, SNOW, 'LedgeSnow'),
                       (GC, mat('ClearGlass', 0xCFE3EA, .05), 'HallWindowGlass')):   # ClearGlass: shop.gd makes it see-through
        if M_.v: M_.out(n_, m_, g)
    hall_inside(g, w, d, X2, T, FL, gz, GW, GH, DW, DH, FW, SW, r_)
    print('TOWNHALL_TEXTURED', weather(g, 0.0, 'Hall'), 'materials')
    join_children(g, 'HallMesh')
    root = item('Town_townhall', TH_X); g.location = (TH_X, 0, 0); parent_keep(g, root)
    L0 = TH_X - DW / 2 + .005
    dp = empty('ShopDoor', (L0, .06, FL), root)   # the left leaf, hinged at its left edge (DoorSwing swings it inward)
    DL = Mesher()
    DL.box((L0 + LW / 2, .06, FL + DH / 2), (LW, .08, DH - .01))
    for zc_, hh in ((.55, .7), (1.75, 1.3)):
        for yy in (.0, .12): DL.box((L0 + LW / 2, yy, FL + zc_), (LW - .3, .04, hh))
    DL.out('DoorLeaf', DOORM, dp)
    for yy in (-.02, .14): put(ico('DoorKnob', .04, (L0 + LW - .12, yy, FL + 1.1), GOLD), dp)
    print('TOWNHALL_DOOR_TEXTURED', weather(dp, TH_X, 'Hall'), 'materials')
    return g
TH_X = 480   # the town hall's model's spot in the blend (Town_townhall, shop_townhall.tscn)
ICE_X = 440   # its model's spot in the blend (Town_icecream, shop_icecream.tscn)
def icecream_bld(key, front, f, w, d, seed=1):
    """The ice cream parlour on Shore Lane (Christian, 2026-12-12, from his photos of a roadside freeze stand and a
    soda-fountain counter): walk-in like the shops. Outside: a cream stucco box on a red base, big front windows either
    side of a glazed door, a red-and-white striped awning with a scalloped valance, a red fascia with THE SCOOP in lit
    pale-blue letters, and up on the flat roof a sign board with a giant soft-serve cone; picnic tables on the patio in front.
    Inside: mint walls, a black and white checker floor, a white ceiling with round lights, a long mint beadboard counter
    with a thick white top, angled ends and a chrome foot rail, red-topped chrome stools, a red canopy roof over the counter
    carrying the ICE CREAM menu board, and behind it a stainless back wall with dipping cabinets, a soft-serve machine,
    shake mixers, cones and cups; EAT MORE ICE CREAM and a round COLA sign on the side walls."""
    g = empty('IceBody', (0, 0, 0)); r_ = _r.Random(seed)
    STUC, RED, MINT = mat('IceStucco', 0xF1E8D6, .85), mat('IceRed', 0xB8322B, .6), mat('IceMint', 0x9FD9C2, .7)
    WHITE, CHECKB, CHECKW = mat('IceWhiteTop', 0xF4F1EA, .35), mat('IceTileBlack', 0x1E1D20, .45), mat('IceTileWhite', 0xEDEBE4, .45)
    STEEL, CHROME = metal('IceSteel', 0xB9BEC4, .3), metal('IceChrome', 0xDDE1E5, .12)
    CEIL, DARK, CREAMB = mat('IceCeiling', 0xF2F0EA, .8), mat('IceDark', 0x2A2826, .5), mat('IceBoard', 0xF3E6C8, .7)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    LIT, SIGN_L = glow('IceLightLit', 0xFFF6E6, 2.2, .3), glow('IceSignBlue', 0xBFE6F2, 1.6, .3)
    WAFFLE, SOFT = mat('IceWaffle', 0xC98A4A, .8), mat('IceSoftServe', 0xF6EFE2, .55)
    FLAV = [mat('IceFlav%d' % k, c, .6) for k, c in enumerate((0xF3E3C4, 0x5A3420, 0xF2A7B8, 0x9ED8A8, 0xF6D36B, 0xC9A0DC))]
    def cyl(name, r, h, at, m, verts=16, rot=(0, 0, 0), r2=None, parent=None):
        return put(cone(name, r, r if r2 is None else r2, h, at, m, verts=verts, rot=rot), parent or g)
    X2, T, FL = w / 2, .22, FND
    RZ, CH = FL + 3.9, FL + 3.4            # the walls' top (the parapet rises past it) and the ceiling
    IX, IY0, IY1 = X2 - T, T, d - T
    DR = (-.8, .8, FL, FL + 2.45)          # the door's opening
    WIN = [(-X2 + .5, -1.15, FL + .8, FL + 2.6), (1.15, X2 - .5, FL + .8, FL + 2.6)]   # the two big front windows
    # ---- the shell: walls with the front's openings, a floor on a foundation, the parapet
    W = Mesher()
    def front_wall(M, y0, y1, z0, z1):
        xs = sorted({-X2, X2, DR[0], DR[1]} | {c for h in WIN for c in h[:2]})
        for a_, b_ in zip(xs, xs[1:]):
            hole = next((h for h in WIN + [DR] if h[0] <= a_ + 1e-6 and b_ <= h[1] + 1e-6), None)
            if hole is None: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (b_ - a_, y1 - y0, z1 - z0)); continue
            if hole[2] > z0: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (z0 + hole[2]) / 2), (b_ - a_, y1 - y0, hole[2] - z0))
            if hole[3] < z1: M.box(((a_ + b_) / 2, (y0 + y1) / 2, (hole[3] + z1) / 2), (b_ - a_, y1 - y0, z1 - hole[3]))
    front_wall(W, 0, T, -.4, RZ + .5)
    W.box((0, d - T / 2, (RZ + .5 - .4) / 2), (w, T, RZ + .9))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RZ + .5 - .4) / 2), (T, d - 2 * T, RZ + .9))
    W.out('IceWalls', STUC, g)
    put(box('IceFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)
    BB = Mesher()   # the red base band outside, and the parapet's cap
    BB.box((0, -.02, .15), (w + .06, .06, .7)); BB.box((0, d + .02, .15), (w + .06, .06, .7))
    for sx in (-1, 1): BB.box((sx * (X2 + .02), d / 2, .15), (.06, d + .06, .7))
    BB.out('IceBase', RED, g)
    put(box('IceParapetCap', (w + .16, d + .16, .1), (0, d / 2, RZ + .55), WHITE), g)
    put(box('IceRoof', (w - 2 * T, d - 2 * T, .2), (0, d / 2, RZ - .1), DARK), g)
    put(box('IceRoofSnow', (w - 2 * T - .1, d - 2 * T - .1, .14), (0, d / 2, RZ + .07), SNOW), g)
    # ---- the storefront: kick panels, mullions and glass, the door's frame
    SF = Mesher()
    for (x0, x1, z0, z1) in WIN:
        put(box('IceKick', (x1 - x0, .08, z0 - FL), ((x0 + x1) / 2, .04, (z0 + FL) / 2), MINT), g)
        SF.box(((x0 + x1) / 2, .06, z0), (x1 - x0 + .1, .16, .08)); SF.box(((x0 + x1) / 2, .06, z1), (x1 - x0 + .1, .16, .08))
        for xx in (x0, x1, (x0 + x1) / 2): SF.box((xx, .06, (z0 + z1) / 2), (.08, .14, z1 - z0))
        put(box('IcePane', (x1 - x0, .02, z1 - z0), ((x0 + x1) / 2, .11, (z0 + z1) / 2), GLASS), g)
    for xx in DR[:2]: SF.box((xx, .06, (DR[2] + DR[3]) / 2), (.1, .16, DR[3] - DR[2]))
    SF.box((0, .06, DR[3]), (DR[1] - DR[0] + .1, .16, .1))
    SF.out('IceFrames', CHROME, g)
    # ---- the striped awning over the front, its scalloped valance, and the red fascia with the name
    AZ0, AZ1, AO = FL + 3.05, FL + 2.55, 1.6   # where it leaves the wall, its front edge's height, how far out
    pit = math.atan2(AZ0 - AZ1, AO); L_ = math.hypot(AO, AZ0 - AZ1)
    ST = [Mesher(), Mesher()]
    for k, xx in enumerate(np.arange(-X2 - .1, X2 + .1, .4)):
        ST[k % 2].box((xx + .2, -AO / 2, (AZ0 + AZ1) / 2), (.4, L_, .04), rot=(pit, 0, 0))
        ST[k % 2].box((xx + .2, -AO - .01, AZ1 - .1), (.4, .03, .2))
    ST[0].out('IceAwningRed', RED, g); ST[1].out('IceAwningWhite', WHITE, g)
    VL = Mesher()
    for xx in np.arange(-X2, X2 + .01, .2):   # scallops: little round tabs hanging off the valance
        VL.box((xx, -AO - .01, AZ1 - .22), (.12, .03, .08))
    VL.out('IceValance', RED, g)
    put(box('IceAwningSnow', (w + .1, L_ - .15, .07), (0, -AO / 2 + .04, (AZ0 + AZ1) / 2 + .06), SNOW, rot=(pit, 0, 0)), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -AO - .02, AZ1 - .22) for x_ in np.arange(-X2, X2, .3)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    for sx in (-1, 1): put(box('IceAwningRod', (.04, AO, .04), (sx * (X2 - .05), -AO / 2, (AZ0 + AZ1) / 2 - .05), CHROME, rot=(pit, 0, 0)), g)
    put(box('IceFascia', (w + .1, .16, .75), (0, -.08, RZ + .05), RED), g)
    letters('IceName', 'THE SCOOP', 'Bungee-Regular.ttf', 1.0, .03, (0, -.17, RZ + .05), SIGN_L, g, width=5.6, height=.5)
    # ---- the roof sign: a white board on two posts, SOFT SERVE and CONES, with a giant soft-serve cone beside it
    for xx in (-1.6, 1.6): cyl('IceSignPost', .07, 2.0, (xx, 1.2, RZ + 1.0), STEEL, verts=10)
    put(box('IceRoofBoard', (4.2, .16, 1.3), (0, 1.2, RZ + 2.3), WHITE, bevel=.03), g)
    put(box('IceRoofBoardEdge', (4.36, .12, 1.46), (0, 1.22, RZ + 2.3), RED, bevel=.03), g)
    letters('IceBoardText', 'SOFT SERVE', 'Bungee-Regular.ttf', 1.0, .02, (0, 1.1, RZ + 2.55), RED, g, width=3.6, height=.45)
    letters('IceBoardText2', 'SHAKES  CONES  SUNDAES', 'Bungee-Regular.ttf', 1.0, .02, (0, 1.1, RZ + 2.05), mat('IceBlueInk', 0x2E6E9E, .5), g, width=3.6, height=.22)
    put(blob('IceBoardSnow', [{'co': (a, 1.2, RZ + 3.05), 'r': .12, 'size': (6.0, 1.2, .45)} for a in (-1.2, 1.2)], SNOW, res=.03, ratio=.5), g)
    cx_, cy_, cz_ = 2.95, 1.2, RZ + .3   # the giant cone, standing on the roof by the board
    cyl('IceGiantCone', .02, 1.6, (cx_, cy_, cz_ + .8), WAFFLE, verts=16, r2=.5)
    WF = Mesher()   # the waffle's criss-cross
    for k in range(8):
        a = k * TAU_ / 8
        WF.box((cx_ + .27 * math.cos(a), cy_ + .27 * math.sin(a), cz_ + .85), (.03, .03, 1.5), rot=(.3 * math.sin(a), -.3 * math.cos(a), 0))
    WF.out('IceWaffleRidges', mat('IceWaffleDark', 0x9A6234, .8), g)
    for k, (r1, h_) in enumerate(((.55, .3), (.45, .28), (.33, .26), (.2, .24))):   # the swirl, smaller each turn, and its tip
        put(torus('IceSwirl', r1 * .75, r1 * .32, (cx_, cy_, cz_ + 1.72 + k * .25), SOFT, seg=20, ring=8), g)
    cyl('IceSwirlTip', .14, .28, (cx_, cy_, cz_ + 2.75), SOFT, verts=12, r2=.01)
    put(blob('IceConeSnow', [{'co': (cx_, cy_, cz_ + 2.68), 'r': .1, 'size': (1.4, 1.4, .6)}], SNOW, res=.02, ratio=.5), g)
    # ---- inside: the checker floor, mint walls over a white dado, the ceiling with its round lights
    TL = [Mesher(), Mesher()]
    for i, lx in enumerate(np.arange(-IX, IX - .01, .4)):
        for j, ly in enumerate(np.arange(IY0, IY1 - .01, .4)):
            TL[(i + j) % 2].box((lx + .2, ly + .2, FL - .01), (min(.4, IX - lx), min(.4, IY1 - ly), .02))
    TL[0].out('IceFloorBlack', CHECKB, g); TL[1].out('IceFloorWhite', CHECKW, g)
    IW = Mesher()
    IW.box((0, IY1 - .02, (FL + CH) / 2), (2 * IX, .04, CH - FL))
    for sx in (-1, 1): IW.box((sx * (IX - .02), d / 2, (FL + CH) / 2), (.04, IY1 - IY0, CH - FL))
    front_wall(IW, IY0, IY0 + .04, FL, CH)
    IW.out('IceInnerWalls', MINT, g)
    DD_ = Mesher()   # a white tiled dado round the room, a red chair rail on it
    for sx in (-1, 1): DD_.box((sx * (IX - .05), d / 2, FL + .5), (.03, IY1 - IY0 - .1, 1.0))
    DD_.out('IceDado', CHECKW, g)
    RR = Mesher()
    for sx in (-1, 1): RR.box((sx * (IX - .07), d / 2, FL + 1.02), (.04, IY1 - IY0 - .1, .05))
    RR.out('IceRail', RED, g)
    put(box('IceCeiling', (2 * IX, IY1 - IY0, .06), (0, d / 2, CH + .03), CEIL), g)
    for (lx, ly) in ((-2.6, 2.0), (2.6, 2.0), (-2.6, 4.4), (2.6, 4.4), (0, 3.2), (0, 7.2), (-3.0, 7.2), (3.0, 7.2)):
        cyl('IceLightRim', .22, .03, (lx, ly, CH - .015), CHROME, verts=20)
        cyl('IceLightLit', .19, .02, (lx, ly, CH - .035), LIT, verts=20)
    # ---- the counter: mint beadboard front, a thick white top, angled ends, a chrome foot rail; red stools along it
    CY0, CY1, CX = 5.0, 5.75, 3.4     # its customer face, its back, its straight run's half length
    CT = FL + 1.05
    C_ = Mesher(); BD = Mesher()
    C_.box((0, (CY0 + CY1) / 2, (FL + CT - .06) / 2), (2 * CX, CY1 - CY0, CT - .06 - FL))
    for sx in (-1, 1):   # the angled ends: a short run turned 45 degrees toward the room
        ex, ey = sx * (CX + .32), CY0 + .05
        C_.box((ex, ey + .3, (FL + CT - .06) / 2), (.9, CY1 - CY0, CT - .06 - FL), rot=(0, 0, sx * math.pi / 4))
    C_.out('IceCounter', MINT, g)
    for xx in np.arange(-CX + .1, CX, .12): BD.box((xx, CY0 - .005, (FL + .12 + CT - .16) / 2), (.012, .012, CT - .28 - FL))   # beadboard
    BD.box((0, CY0 - .01, FL + .07), (2 * CX, .03, .14)); BD.box((0, CY0 - .01, CT - .14), (2 * CX, .03, .05))
    BD.out('IceCounterBead', mat('IceMintDark', 0x7FBFA6, .7), g)
    put(box('IceCounterTop', (2 * CX + .1, CY1 - CY0 + .18, .08), (0, (CY0 + CY1) / 2 - .06, CT - .02), WHITE, bevel=.025), g)
    for sx in (-1, 1):
        put(box('IceCounterTop', (1.0, CY1 - CY0 + .18, .08), (sx * (CX + .32), CY0 + .05 + .3 - .06, CT - .02), WHITE, bevel=.025, rot=(0, 0, sx * math.pi / 4)), g)
    put(turned('IceFootRail', (-CX, CY0 - .22, FL + .2), (CX, CY0 - .22, FL + .2), [(0, .025), (1, .025)], CHROME, seg=10), g)
    for xx in (-CX + .3, 0, CX - .3): put(turned('IceRailPost', (xx, CY0 - .22, FL + .2), (xx, CY0, FL + .2), [(0, .015), (1, .015)], CHROME, seg=6), g)
    STOOLS = (-2.8, -1.7, -.6, 1.4, 2.5)   # a gap at the till, where you order
    for xx in STOOLS:
        sy = CY0 - .45
        cyl('IceStoolBase', .2, .04, (xx, sy, FL + .02), CHROME, verts=20)
        cyl('IceStoolPost', .04, .62, (xx, sy, FL + .35), CHROME, verts=10)
        cyl('IceStoolRing', .2, .05, (xx, sy, FL + .69), CHROME, verts=20)
        cyl('IceStoolSeat', .2, .09, (xx, sy, FL + .76), RED, verts=20)
        put(torus('IceStoolPiping', .2, .015, (xx, sy, FL + .76), CHROME, seg=20, ring=4), g)
    # the register and a napkin holder on the counter
    put(box('IceRegister', (.4, .36, .22), (.4, CY0 + .4, CT + .11), mat('IceRegCream', 0xE9E1CC, .5), bevel=.02), g)
    put(box('IceRegKeys', (.34, .16, .05), (.4, CY0 + .26, CT + .2), DARK, rot=(-.4, 0, 0)), g)
    put(box('IceRegDisplay', (.22, .04, .1), (.4, CY0 + .55, CT + .3), DARK), g)
    for xx in (-2.2, 1.9): put(box('IceNapkins', (.16, .1, .14), (xx, CY0 + .3, CT + .07), CHROME, bevel=.01), g)
    # ---- the red canopy roof over the counter, on mint posts, carrying the ICE CREAM board and its menu panels
    for sx in (-1, 1): cyl('IceCanopyPost', .06, CH - CT, (sx * (CX + .55), CY0 + .2, (CT + CH) / 2), MINT, verts=10)
    KZ0, KZ1 = FL + 2.75, FL + 2.45   # back and front heights of the little roof
    kp = math.atan2(KZ0 - KZ1, 1.4)
    put(box('IceCanopy', (2 * CX + 1.6, math.hypot(1.4, KZ0 - KZ1), .06), (0, CY0 + .2, (KZ0 + KZ1) / 2), RED, rot=(kp, 0, 0)), g)
    put(box('IceCanopyTrim', (2 * CX + 1.65, .05, .12), (0, CY0 - .5, KZ1 - .04), WHITE), g)
    put(box('IceCanopyFascia', (2 * CX + 1.6, .06, CH - KZ0), (0, CY1 + .15, (KZ0 + CH) / 2), MINT), g)
    put(box('IceMenuBoard', (2.6, .05, .55), (0, CY0 - .52, KZ1 + .28), CREAMB, bevel=.01), g)
    letters('IceMenuText', 'ICE CREAM', 'Bungee-Regular.ttf', 1.0, .01, (0, CY0 - .55, KZ1 + .36), RED, g, width=2.2, height=.26)
    for k, (txt, col) in enumerate((('CONES', 0xE0603A), ('SUNDAES', 0x3E8EC8), ('SHAKES', 0xE0B23A), ('SPLITS', 0x4E9A5E))):
        px = -1.0 + k * .67
        put(box('IceMenuPanel', (.6, .03, .16), (px, CY0 - .56, KZ1 + .12), mat('IcePanel%d' % k, col, .6)), g)
        letters('IceMenuPanelText', txt, 'Bungee-Regular.ttf', 1.0, .006, (px, CY0 - .58, KZ1 + .12), WHITE, g, width=.5, height=.08)
    # ---- behind the counter: a stainless back wall, dipping cabinets, the soft-serve machine, mixers, cones and cups
    put(box('IceSteelWall', (2 * IX - .1, .03, 1.7), (0, IY1 - .05, FL + 1.75), STEEL), g)
    BKY = IY1 - .45
    put(box('IceBackCounter', (2 * IX - .3, .8, .9), (0, BKY, FL + .45), STEEL, bevel=.01), g)
    for k, xx in enumerate((-3.3, -2.2)):   # dipping cabinets: glass lids over tubs of every flavour
        put(box('IceDipCab', (1.0, .8, .12), (xx, BKY, FL + .96), STEEL), g)
        for j in range(4):
            cyl('IceTub', .13, .12, (xx - .36 + j * .24, BKY - .12, FL + .98), FLAV[(j + k * 2) % len(FLAV)], verts=12)
            cyl('IceTub', .13, .12, (xx - .36 + j * .24, BKY + .16, FL + .98), FLAV[(j + k * 2 + 3) % len(FLAV)], verts=12)
        put(box('IceDipGlass', (1.0, .7, .02), (xx, BKY, FL + 1.22), GLASS, rot=(.35, 0, 0)), g)
    MX_ = .2   # the soft-serve machine: a steel cabinet, three chrome taps, a red top
    put(box('IceSoftMachine', (.75, .6, .85), (MX_, BKY, FL + 1.33), STEEL, bevel=.02), g)
    put(box('IceSoftTop', (.77, .62, .08), (MX_, BKY, FL + 1.79), RED, bevel=.02), g)
    for j in range(3):
        cyl('IceTap', .03, .14, (MX_ - .2 + j * .2, BKY - .33, FL + 1.25), CHROME, verts=8)
        put(box('IceTapHandle', (.03, .03, .16), (MX_ - .2 + j * .2, BKY - .34, FL + 1.4), DARK), g)
    for k, xx in enumerate((1.4, 1.85)):   # milkshake mixers, mint and chrome
        put(box('IceMixerBase', (.2, .24, .08), (xx, BKY - .1, FL + .94), MINT, bevel=.02), g)
        cyl('IceMixerPost', .03, .4, (xx, BKY + .0, FL + 1.18), MINT, verts=8)
        put(box('IceMixerHead', (.16, .22, .14), (xx, BKY - .05, FL + 1.42), MINT, bevel=.03), g)
        cyl('IceMixerCup', .07, .2, (xx, BKY - .12, FL + 1.1), CHROME, verts=12, r2=.06)
    for j in range(3): cyl('IceCupStack', .05, .3, (2.6 + j * .14, BKY - .1, FL + 1.05), WHITE, verts=12, r2=.04)
    for j in range(3): cyl('IceConeStack', .035, .32, (3.2 + j * .12, BKY - .1, FL + 1.06), WAFFLE, verts=10, r2=.02)
    put(box('IceFlavourBoard', (2.4, .04, .7), (-2.7, IY1 - .08, FL + 2.75), CREAMB, bevel=.01), g)
    letters('IceFlavourText', 'TODAYS FLAVOURS', 'Bungee-Regular.ttf', 1.0, .006, (-2.7, IY1 - .11, FL + 2.97), RED, g, width=2.0, height=.13)
    for j in range(6):   # a swatch, then its name chalked beside it; three to a row, inside the board's edges
        c0, zr = -3.78 + (j % 3) * .76, FL + 2.72 - (j // 3) * .24
        put(box('IceFlavourDot', (.13, .02, .13), (c0 + .065, IY1 - .11, zr), FLAV[j]), g)
        put(box('IceFlavourLine', (.42, .015, .035), (c0 + .4, IY1 - .11, zr + .025), DARK), g)
        put(box('IceFlavourLine', (.3, .015, .025), (c0 + .34, IY1 - .11, zr - .035), DARK), g)
    # ---- the side walls: EAT MORE ICE CREAM, a round COLA sign, a clock
    put(box('IceEatBoard', (.04, 1.9, .6), (IX - .05, 2.6, FL + 2.2), CREAMB, bevel=.01), g)
    letters('IceEatText', 'EAT MORE', 'Bungee-Regular.ttf', 1.0, .006, (IX - .08, 2.6, FL + 2.33), mat('IceMintInk', 0x3E8E76, .5), g, width=1.6, height=.18, turn=-math.pi / 2)
    letters('IceEatText2', 'ICE CREAM', 'Bungee-Regular.ttf', 1.0, .006, (IX - .08, 2.6, FL + 2.07), mat('IceMintInk', 0x3E8E76, .5), g, width=1.6, height=.18, turn=-math.pi / 2)
    cyl('IceColaSign', .42, .04, (-IX + .04, 2.8, FL + 2.2), RED, verts=28, rot=(0, math.pi / 2, 0))
    put(torus('IceColaRim', .42, .025, (-IX + .06, 2.8, FL + 2.2), WHITE, rot=(0, math.pi / 2, 0), seg=28, ring=4), g)
    letters('IceColaText', 'COLA', 'Bungee-Regular.ttf', 1.0, .006, (-IX + .07, 2.8, FL + 2.2), WHITE, g, width=.6, height=.16, turn=math.pi / 2)
    cyl('IceClock', .2, .04, (-IX + .04, 5.6, FL + 2.5), WHITE, verts=24, rot=(0, math.pi / 2, 0))
    put(torus('IceClockRim', .2, .02, (-IX + .06, 5.6, FL + 2.5), RED, rot=(0, math.pi / 2, 0), seg=24, ring=4), g)
    put(box('IceClockHand', (.01, .015, .15), (-IX + .07, 5.6, FL + 2.56), DARK), g)
    put(box('IceClockHand', (.01, .11, .015), (-IX + .07, 5.65, FL + 2.5), DARK), g)
    # ---- out front: two picnic tables on the patio, a menu board, a bin
    PT, PB = mat('IcePicnicRed', 0xB8322B, .6), mat('IcePicnicWhite', 0xEDE8DC, .6)
    for k, (tx, ty) in enumerate(((-3.0, -2.9), (3.0, -2.9))):
        TB_ = Mesher(); TW = Mesher()
        TB_.box((tx, ty, .74), (1.8, .8, .05))
        for sy in (-1, 1): TW.box((tx, ty + sy * .62, .44), (1.8, .26, .04))
        for sx in (-1, 1):
            for sy in (-1, 1): TW.box((tx + sx * .7, ty + sy * .3, .37), (.06, .06, .9), rot=(sy * .55, 0, 0))
        TB_.out('IcePicnicTop', PT, g); TW.out('IcePicnicFrame', PB, g)
        put(blob('IcePicnicSnow', [{'co': (tx + a, ty, .78), 'r': .12, 'size': (4.0, 2.2, .4)} for a in (-.4, .4)], SNOW, res=.03, ratio=.5), g)
    # a sandwich board: two oak frames hinged at the top, chalk panels both sides, a little chain between the legs
    AB_x, AB_y, AB_h, AB_sp = 1.6, -.9, .9, .2
    AF = Mesher(); CB_ = Mesher()
    for sy in (-1, 1):
        tilt = sy * math.atan2(AB_sp, AB_h)
        yc = AB_y + sy * AB_sp / 2
        for sx in (-1, 1): AF.box((AB_x + sx * .29, yc, AB_h / 2), (.04, .035, AB_h + .02), rot=(tilt, 0, 0))
        for zz in (AB_h - .04, .14): AF.box((AB_x, yc - sy * math.sin(tilt) * 0 + sy * (AB_h / 2 - zz) * math.tan(abs(tilt)) * -1, zz), (.62, .035, .045), rot=(tilt, 0, 0))
        CB_.box((AB_x, yc + sy * .004, AB_h / 2 + .06), (.54, .02, .62), rot=(tilt, 0, 0))
    AF.box((AB_x, AB_y, AB_h + .015), (.6, .05, .03))
    AF.out('IceAboardFrame', mat('IceOak', 0x9A6A40, .7), g); CB_.out('IceAboard', mat('IceChalk', 0x2B2E2C, .8), g)
    for sx in (-1, 1): put(box('IceAboardChain', (.008, AB_sp - .04, .008), (AB_x + sx * .27, AB_y, .3), CHROME), g)
    at_ = math.atan2(AB_sp, AB_h)
    def chalk(name, txt, z, m, wd, ht):   # chalked on the front panel, leaning with it
        y = AB_y - AB_sp / 2 - .018 + math.sin(at_) * (z - (AB_h / 2 + .06))
        o = letters(name, txt, 'Bungee-Regular.ttf', 1.0, .004, (AB_x, y, z), m, g, width=wd, height=ht)
        o.data.transform(Matrix.Translation((AB_x, y, z)) @ Matrix.Rotation(-at_, 4, 'X') @ Matrix.Translation((-AB_x, -y, -z)))
    chalk('IceAboardText', 'COLD DAY?', .74, WHITE, .44, .08)
    chalk('IceAboardText2', 'WARM PIE', .6, mat('IceChalkPink', 0xF2A7B8, .6), .38, .07)
    chalk('IceAboardText3', 'A LA MODE  4', .47, mat('IceChalkMint', 0x9ED8A8, .6), .42, .06)
    # a park bin: a ring of red-painted slats round a steel liner on a ring foot, a domed lid with a swing flap
    BX_, BY_ = -1.6, -.6
    BS_ = Mesher()
    for k in range(14):
        a = k * TAU_ / 14
        BS_.box((BX_ + .25 * math.cos(a), BY_ + .25 * math.sin(a), .47), (.075, .03, .78), rot=(0, 0, a + math.pi / 2))
    BS_.out('IceBinSlats', RED, g)
    for zz in (.16, .78): put(torus('IceBinBand', .265, .018, (BX_, BY_, zz), DARK, seg=24, ring=4), g)
    cyl('IceBinLiner', .22, .8, (BX_, BY_, .48), STEEL, verts=20)
    cyl('IceBinFoot', .2, .08, (BX_, BY_, .04), DARK, verts=20)
    put(ico('IceBinLid', .29, (BX_, BY_, .88), DARK, scale=(1, 1, .38), sub=2), g)
    put(box('IceBinFlap', (.22, .04, .14), (BX_, BY_ - .25, .9), STEEL, rot=(.5, 0, 0)), g)
    put(blob('IceBinSnow', [{'co': (BX_, BY_, .98), 'r': .14, 'size': (1.5, 1.5, .35)}], SNOW, res=.02, ratio=.5), g)
    # ---- tables inside, by the front windows: round white tops on chrome pedestals, red-seated chrome chairs
    for tx, ty in ((-2.9, 1.7), (2.9, 1.7), (-2.9, 3.2), (2.9, 3.2)):
        cyl('IceTableFoot', .26, .03, (tx, ty, FL + .015), CHROME, verts=20)
        cyl('IceTablePost', .035, .7, (tx, ty, FL + .38), CHROME, verts=10)
        cyl('IceTableTop', .38, .04, (tx, ty, FL + .75), WHITE, verts=28)
        put(torus('IceTableEdge', .38, .018, (tx, ty, FL + .75), CHROME, seg=28, ring=4), g)
        cyl('IceNapkinPot', .04, .09, (tx + .1, ty, FL + .815), CHROME, verts=10)
        for side in (-1, 1):
            cx_, cy_c = tx + side * .62, ty
            for (lx, ly) in ((-.17, -.17), (.17, -.17), (-.17, .17), (.17, .17)):
                cyl('IceChairLeg', .014, .44, (cx_ + lx, cy_c + ly, FL + .22), CHROME, verts=6)
            cyl('IceChairSeat', .22, .07, (cx_, cy_c, FL + .47), RED, verts=20)
            put(torus('IceChairPiping', .22, .012, (cx_, cy_c, FL + .47), CHROME, seg=20, ring=4), g)
            bx_ = cx_ + side * .2
            for ly in (-.15, .15): cyl('IceChairBackPost', .013, .42, (bx_, cy_c + ly, FL + .72), CHROME, verts=6)
            put(box('IceChairBack', (.05, .36, .16), (bx_ + side * .01, cy_c, FL + .86), RED, bevel=.02), g)
    # ---- textures, then one mesh; the door on its hinge (shop.gd swings ShopDoor)
    print('ICECREAM_TEXTURED', weather(g, 0.0, 'Ice'), 'materials')
    join_children(g, 'IceMesh')
    root = item('Town_icecream', ICE_X); g.location = (ICE_X, 0, 0); parent_keep(g, root)
    L0, LW_, DH = ICE_X + DR[0] + .01, DR[1] - DR[0] - .02, DR[3] - FL - .02
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    DL = Mesher()
    for (zc, hz) in ((FL + .06, .12), (FL + DH - .06, .12)): DL.box((L0 + LW_ / 2, T / 2, zc), (LW_, .06, hz))
    for xx in (L0 + .05, L0 + LW_ - .05): DL.box((xx, T / 2, FL + DH / 2), (.1, .06, DH))
    DL.box((L0 + LW_ / 2, T / 2, FL + 1.0), (LW_, .06, .08))
    DL.out('IceDoorFrame', CHROME, dp)
    put(box('IceDoorGlass', (LW_ - .16, .02, DH - .22), (L0 + LW_ / 2, T / 2, FL + DH / 2), GLASS), dp)
    put(box('IceDoorPull', (.03, .05, .4), (L0 + LW_ - .15, T / 2 - .06, FL + 1.05), CHROME), dp)
    letters('IceDoorOpen', 'OPEN', 'Bungee-Regular.ttf', 1.0, .004, (L0 + LW_ / 2, T / 2 - .03, FL + 1.55), RED, dp, width=.4, height=.1)
    empty('ShopLight', (ICE_X, 3.2, CH - .4), root); empty('Shopkeeper', (ICE_X, 6.7, FL), root)
    return g

exec(compile(open(os.path.join(HERE, 'arcade.py'), encoding='utf8').read(), os.path.join(HERE, 'arcade.py'), 'exec'))   # arcade_bld
exec(compile(open(os.path.join(HERE, 'church.py'), encoding='utf8').read(), os.path.join(HERE, 'church.py'), 'exec'))   # church_bld (uses arcade.py's _arc_img)

# ---------------------------------------------------------------- where everything stands
def unit(vx, vz): n = math.hypot(vx, vz); return np.array([vx / n, vz / n])
ARC_AT = (np.array([-34.0, -9.5]), np.array([0.0, 1.0]))   # the arcade's front wall: on the road in, across from the gas station, facing the road over its court (Christian 2026-12-13: by the road, not tucked behind the diner; build_road.py ARC_PAD)
CHURCH_AT = (np.array([101.0, -45.8]), np.array([0.0, 1.0]))   # the church's tower door, facing the chapel round at Church Lane's end
ARC_COURT = 6.5   # arcade.py CRT: the paved court out front to the road's edge (street z -3), counted in its footprint
def at(rx, rz, setback): return snap(rx, rz, setback)
SPEC = [   # key, kind, (front, facing), w, d, options
    ('cafe', 'cafe', at(-6, -9, 1.2), 7.0, 8.0, dict(st=1, sh=3.3, roof='front', siding=0x3F6E66, door=0x2E4A3E, wins=[(-2.1, .6, 1.9, 1.6), (2.1, .6, 1.9, 1.6)], sign=(3.2, FND + 3.12))),
    ('bakery', 'bakery', at(-14, -9, 1.2), 7.5, 7.0, dict(st=2, roof='side', siding=0xE9D9C0, trim=0xC77B8A, door=0xB86A7A, wins=[(2.2, .85, .9, 1.3)], dx=.4, sign=(3.4, FND + 2.95))),
    ('grocery', 'grocery', at(-9, 9, 1.2), 8.0, 8.0, dict()),   # on the street across from the coffee house, with parking (its lot on Main fit only 6.5 x 5.5)
    ('diner', 'diner', at(8, 9, 2.5), 12.0, 7.0, dict(st=1, sh=3.0, roof='flat', siding=0xEDE4D0, lap_on=False, door=0xB33A30, wins=[(-3.6, .85, 3.8, 1.25), (3.6, .85, 3.8, 1.25)])),
    ('library', 'library', at(88, -30, 2.4), 12.0, 9.0, dict()),
    ('icecream', 'icecream', at(91, 19, 3.6), 10.0, 9.0, dict()),   # walk-in (icecream_bld, Town_icecream, shop_icecream.tscn), the patio's tables in its setback   # walk-in (library_bld, Town_library, shop_library.tscn)
    ('townhall', 'townhall', (np.array([67.0, -38.2]), np.array([0.0, 1.0])), 14.0, 11.0, dict()),   # townhall_bld: set back so its portico steps stop at the sidewalk
    ('arcade', 'arcade', ARC_AT, 16.0, 12.0, dict()),   # arcade_bld: on the road in, opposite the gas station
    ('church', 'church', CHURCH_AT, 11.0, 24.0, dict()),   # church_bld (church.py): the walk-in church, its tower's door on the chapel's round (Christian 2026-12-13)
    ('mill', 'mill', (np.array([40.4, -64.0]), unit(1, .15)), 7.0, 8.0, dict(st=2, roof='front', pitch=40, siding=0x6B4A32, door=0x5A3A26, dx=-1.8, wins=[(-1.8 + 1.6, .9, .1, .1)][:0])),
    ('boathouse', 'boathouse', (np.array([67.8, 28.0]), np.array([-1.0, 0.0])), 6.5, 8.0, dict(st=1, sh=3.2, roof='front', pitch=40, siding=0x9A3A2E, wins=[], side_wins=True)),
]
HOUSES = [(-8, -23.6), (-2, -33), (4, -40), (15, -48), (27, -49), (13, -23.2), (17, -34), (65, -48), (66, -58), (67, -67),
          (97, -15), (60, 1), (80, 10.5), (-8, 9), (24, 9), (46, 5)]
SIDINGS = [0x6E8B74, 0x4F6E8C, 0xB8573E, 0xD8C49A, 0x7A5C8C, 0x8C4A44, 0xE6E0D2, 0x5E7F8F, 0xC98E4E, 0x6F8F5E]
ROOFS = [0x3E2B23, 0x4A505A, 0x5A3A30, 0x3F4A3C]
DOORS = [0x8E2A26, 0x2E5A3E, 0x2E4A6E, 0xC9A23A, 0x5A3A26]
HOUSE_DROP = {0, 5, 7, 10, 11, 13}   # their lots went to Square Street, the town hall's new spot and the inn (indices kept: the rest keep their looks); 5 to the post office, pushed back by the street's parking lane; 13 to the grocery; 0 to the coffee house, pushed back by the wider street
for k, (hx, hz) in enumerate(HOUSES):
    if k in HOUSE_DROP: continue
    hr = _r.Random(200 + k); w_, d_ = hr.choice((6.5, 7.0, 7.5, 8.0)), hr.choice((6.0, 6.5, 7.0))
    sid = SIDINGS[k % len(SIDINGS)]
    SPEC.append(('house%02d' % k, None, at(hx, hz, hr.uniform(1.6, 2.6)), w_, d_, dict(
        st=hr.choice((1, 2, 2)), roof=hr.choice(('side', 'side', 'front')), siding=sid, roofc=hr.choice(ROOFS), door=hr.choice(DOORS),
        home=True, porch=hr.random() < .45, shutters=hr.choice((None, 0x2E4A3E, 0x3E2B23, 0x8E2A26, 0xEFE3C8)) if sid != 0xE6E0D2 else 0x2E4A3E,
        pitch=hr.choice((34, 38, 42)), seed=300 + k)))
for key, kind, (fr, fa), w_, d_, opt in SPEC:
    bld(key, np.array(fr, float), np.array(fa, float), w_, d_, kind=kind, **opt)
# the shops and the inn keep their own models and scenes (town.gd moves them here); their footprints count too
SHOPS = {'Diner': (at(8, 9, 2.5), 12.0, 7.0), 'Cafe': (at(-6, -9, 1.2), 7.0, 8.0), 'Bakery': (at(-14, -9, 1.2), 7.5, 7.0), 'Post': (at(15.5, -9, 2.2), 7.0, 6.0), 'Grocery': (at(-9, 9, 1.2), 8.0, 8.0), 'Hardware': (at(23.55, -7, .8), 6.0, 5.0),
         'Records': ((np.array([RING_B[0] - 5.9, -19.6]), np.array([1.0, 0.0])), 6.0, 5.0), 'Inn': (at(89.5, -8, 3.8), 12.0, 9.0), 'Library': (at(88, -30, 2.4), 12.0, 9.0), 'IceCream': (at(91, 19, 3.6), 10.0, 9.0),
         'TownHall': ((np.array([67.0, -38.2]), np.array([0.0, 1.0])), 14.0, 11.0), 'Arcade': (ARC_AT, 16.0, 12.0), 'Church': (CHURCH_AT, 11.0, 24.0)}
for k, ((fr, fa), w_, d_) in SHOPS.items():
    LAYOUT['place'][k] = {'x': round(float(fr[0]), 3), 'z': round(float(fr[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
    c = fr - fa * d_ / 2 + (np.array([fa[1], -fa[0]]) * .95 if k == 'Hardware' else 0); hd = d_ / 2
    if k == 'TownHall': c, hd = fr - fa * (d_ - 4.6) / 2, (d_ + 4.6) / 2   # its portico and steps stand 4.6 m out front
    if k == 'Arcade': c, hd = fr - fa * (d_ - ARC_COURT) / 2, (d_ + ARC_COURT) / 2   # and its court
    FOOT.append((k, c, (w_ / 2 + (1.0 if k in ('Hardware', 'Post') else 0), hd), (np.array([fa[1], -fa[0]]), np.array(fa))))
    if k == 'Inn':   # the for-sale sign in the inn's front yard, by the walk
        fs = fr + fa * 2.6 + np.array([fa[1], -fa[0]]) * 4.6
        LAYOUT['place']['ForSale'] = {'x': round(float(fs[0]), 3), 'z': round(float(fs[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
# the gas station (gas_station.py, its own model and scene) on the road in, outside the town's box: its front wall on GAS_AT
LAYOUT['place']['Gas'] = {'x': GAS_AT[0], 'z': GAS_AT[1], 'yaw': 3.1416, 'y': .12}
# angled parking in front of the shops (Christian's reference): white 60 degree stall lines from the kerb, one row running
# past neighbours on the same side of the same road; paint only, so the road stays drivable
PARK = mat('ParkPaint', 0xE6E4DC, .7)
def road_z(r, i, la):
    if r in ROADS: return r.height(i, la)
    a = abs(la); h = r.half   # the street (build_town.py crown): crowned lanes to 2.9, the parking lane flat, then the gutter
    if a > h - .3: return -.035 * min(1.0, (a - (h - .3)) / .15)
    return .05 * max(0.0, 1 - (a / 2.9) ** 2)
# only the street has room: its own parking lanes (build_town.py PK). The other roads are two lanes and nothing else
PARK_ROWS = {}
def seg_near(p, r):   # nearest point on road r's centreline (between its points: the street has only four) and its index
    A, B = r.P[:-1], r.P[1:]; AB = B - A
    t = np.clip(((p - A) * AB).sum(1) / np.maximum((AB * AB).sum(1), 1e-9), 0, 1); Q = A + AB * t[:, None]
    k = int(np.argmin(((Q - p) ** 2).sum(1))); return Q[k], k
PARK_AT = [(f, fa, w) for k, ((f, fa), w, _) in SHOPS.items() if k not in ('Inn', 'TownHall')] + [(f, fa, w) for key, kind, (f, fa), w, d, o in SPEC if key in ('cafe', 'bakery')]
for fr, fa, w in PARK_AT:
    # the road the front door faces (Christian: the coffee house and post office lost their stalls to Maple Lane's nearest point)
    best = None
    for r in ALLR:
        q, i = seg_near(fr, r); v = q - fr; d = float(np.hypot(*v))
        if v @ np.asarray(fa, float) < .9 * d: continue
        if best is None or d < best[0]: best = (d, r, i)
    if best is None: continue
    _, r, i = best; side = 1 if (fr - r.P[i]) @ r.N[i] > 0 else -1
    if r is not STREET: continue
    PARK_ROWS.setdefault((r.name, side), []).append([r.S[i] - w / 2 - 1.5, r.S[i] + w / 2 + 1.5])
pv, pf = [], []
DEPTH, ANG, GAP = 4.8, math.radians(60), 3.1   # 4.8 m deep, 2.7 m wide: a car fits without its tail in the lane
for (rn, side), spans in PARK_ROWS.items():
    # one unbroken row per side on one grid (Christian: every stall the same size; separate runs per shop left odd gaps)
    r = next(q for q in ALLR if q.name == rn)
    a_, b_ = min(x[0] for x in spans), max(x[1] for x in spans)
    for s_ in GAP * np.arange(math.ceil(max(a_, 1.0) / GAP), math.floor(min(b_, r.S[-1] - 1.0) / GAP) + 1):
            i = int(np.clip(np.searchsorted(r.S, s_) - 1, 0, len(r.P) - 2)); t_ = (s_ - r.S[i]) / max(r.S[i + 1] - r.S[i], 1e-6)
            p0 = r.P[i] + (r.P[i + 1] - r.P[i]) * t_ + r.N[i] * side * (r.half - .3)   # at s_ exactly, not the nearest sample
            if any(c0 - .5 <= s_ <= c1 + 1.5 for c0, c1 in r.clip.values()): continue
            if any(pdist(p0, o_.P)[0][0] < o_.half + 2.5 for o_ in ROADS if o_ is not r): continue
            if r is STREET and not (-15 < p0[0] < 15): continue   # the parking lane narrows away over the street's last 4 m
            # each line runs from the kerb back out toward the lane and against the traffic, so a car coming along +T (into
            # town, off the mountain) turns in nose first (Christian: the bays faced the wrong way)
            d_ = -r.N[i] * side * math.sin(ANG) - r.T[i] * math.cos(ANG); wv = np.array([-d_[1], d_[0]]) * .05
            L_ = DEPTH / math.sin(ANG); n_ = len(pv)
            for t in np.linspace(0, 1, 7):
                q = p0 + d_ * L_ * t; la = side * (r.half - .3 - DEPTH * t); h = road_z(r, i, la) + .006
                pv += [BL(*(q - wv), h), BL(*(q + wv), h)]
            for k in range(6):
                a0 = n_ + 2 * k; f_ = (a0, a0 + 1, a0 + 3, a0 + 2); pf.append(f_)
o = poly('ParkLines', pv, pf, PARK)
for p_ in o.data.polygons:
    if p_.normal.z < 0: p_.flip()
put(o, gr)

# ---------------------------------------------------------------- lane paint and traffic control (Christian: make it work like a real road)
# Every road gets the street's clean yellow centre dashes (1.4 m every 2.9 m; Main Street carries the street's on without a
# break). Approaching a junction the dashes turn into a double solid line (no passing) up to a white stop line across the
# approaching lane (right-hand traffic: the lane on the driver's right). Side roads stop at a stop sign; Maple Lane yields
# into Square Street and Lake Lane into the cul-de-sac; Main Street meets the square at traffic lights (Town_signal,
# town.gd and traffic_signal.gd cycle them), with zebra crossings over its mouth and stop lines on all three approaches.
# Bridges carry a double solid line too. A speed limit sign stands where the mountain road comes in.
def at_s(r, s):   # point, tangent, normal and index at arc length s along road r (wraps round a loop)
    s = float(s % r.S[-1]) if r.closed else float(np.clip(s, 0, r.S[-1]))
    i = int(np.clip(np.searchsorted(r.S, s) - 1, 0, len(r.P) - 2)); t = (s - r.S[i]) / max(r.S[i + 1] - r.S[i], 1e-6)
    T = r.T[i] * (1 - t) + r.T[i + 1] * t; T = T / np.linalg.norm(T)
    return r.P[i] + (r.P[i + 1] - r.P[i]) * t, T, np.array([-T[1], T[0]]), i
def ribbon(v, f, r, s0, s1, lat, hw, dz=.005):
    """A painted strip along road r from s0 to s1, centred lat m to the right of the centreline, hw m either side of it."""
    if hw > .2:   # wide paint (stop lines) in strips across, so it follows the crown instead of sinking under it
        n = int(math.ceil(hw / .2))
        for k in range(n): ribbon(v, f, r, s0, s1, lat - hw + (2 * k + 1) * hw / n, hw / n, dz)
        return
    a, b = min(s0, s1), max(s0, s1)
    for k in range(max(1, int(math.ceil((b - a) / .35)))):
        u0, u1 = a + (b - a) * k / max(1, int(math.ceil((b - a) / .35))), a + (b - a) * (k + 1) / max(1, int(math.ceil((b - a) / .35)))
        q = []
        for u in (u0, u1):
            p, T, N, i = at_s(r, u)
            for l in (lat - hw, lat + hw):
                x_, z_ = p + N * l   # the asphalt's own height (net_z), not the nearest centreline point's: that stepped over the bridge's hump
                q.append(BL(x_, z_, (float(net_z(x_, z_, net_sd(x_, z_))) if r in ROADS else road_z(r, i, l)) + dz))
        n = len(v); v += [q[0], q[1], q[3], q[2]]; f.append((n, n + 1, n + 2, n + 3))
def major_half(R, p): return float(st_ke(p[0])) if R is STREET else R.half
def mouth(r, end, R):
    """Arc length on side road r where it leaves road R's asphalt (walking in from its `end`)."""
    s = r.S[-1] if end == 'end' else 0.0; e = -1 if end == 'end' else 1
    while 0 <= s <= r.S[-1]:
        p = at_s(r, s)[0]
        if pdist([p], R.P)[0][0] > major_half(R, p) + .3: return s
        s += e * .25
    return s
# (road, its end, the road it meets, control, zebra crossing)
APPROACH = [(MAPLE, 'start', STREET, 'stop', True), (MAPLE, 'end', RING, 'yield', False), (FALLS, 'start', MAPLE, 'stop', False),
            (CHURCH, 'start', RING, 'stop', False), (LAKE, 'start', RING, 'stop', False), (LAKE, 'end', LOOP, 'yield', False), (SHORE, 'start', LAKE, 'stop', False),
            (MAIN, 'end', RING, 'signal', True)]
YV, YF, WV, WF = [], [], [], []   # yellow and white paint
SOLID = {r.name: [] for r in ROADS}; BLANK = {r.name: [] for r in ROADS}   # s ranges: double solid, no centre line
SIGNS, SIGNALS = [], []   # (kind, point, facing), (point, facing, group)
NO_PASS = 15.0
def right_post(r, s, e, out=.75):   # a post on the approaching lane's kerb, facing the drivers coming up it
    p, T, N, i = at_s(r, s); return p + N * e * (r.half + out), -T * e
for r, end, R, ctl, zebra in APPROACH:
    e = 1 if end == 'end' else -1   # travel along +T at an end, -T at a start; the approaching lane is on that side (lat * e > 0)
    sm = mouth(r, end, R)
    st_ = sm - e * (4.4 if zebra else 1.2)   # the stop line's junction edge
    lane = r.half - .3
    if ctl == 'yield':   # a row of white triangles ("shark's teeth") pointing at the drivers
        for k in range(int(lane / .6)):
            l0 = e * (.15 + k * .6); n = len(WV)
            pA, T, N, i = at_s(r, st_); pB = at_s(r, st_ - e * .55)[0]
            WV += [BL(*(pA + N * l0), road_z(r, i, l0) + .005), BL(*(pA + N * (l0 + e * .45)), road_z(r, i, l0) + .005), BL(*(pB + N * (l0 + e * .225)), road_z(r, i, l0) + .005)]
            WF.append((n, n + 1, n + 2))
    else: ribbon(WV, WF, r, st_, st_ - e * .4, e * lane / 2, lane / 2)
    if zebra:   # bars along the road, the width of it, between the stop line and the junction
        for k in range(int((2 * r.half - .6) / 1.0)):
            ribbon(WV, WF, r, sm - e * .6, sm - e * 3.4, -r.half + .55 + k * 1.0 + .25, .25)
    SOLID[r.name].append((st_ - e * NO_PASS, st_)); BLANK[r.name].append((st_, r.S[-1] + 1) if e > 0 else (-1, st_))
    if ctl == 'signal':
        SIGNALS.append((*right_post(r, st_ - e * .5, e, .9), 0))
        # the square's two approaches round its corner: stop lines either side of Main's mouth, lights on their kerbs
        sc = R.S[int(pdist([r.P[-1] if e > 0 else r.P[0]], R.P)[1][0])]
        for e2 in (1, -1):
            s2 = sc - e2 * (r.half + NET_K + 2.0)
            ribbon(WV, WF, R, s2, s2 - e2 * .4, e2 * (R.half - .3) / 2, (R.half - .3) / 2)
            SOLID[R.name].append((s2 - e2 * NO_PASS, s2)); BLANK[R.name].append(tuple(sorted((s2, sc))))
            SIGNALS.append((*right_post(R, s2 - e2 * .5, e2, .9), 1))
    else: SIGNS.append((ctl, *right_post(r, st_ - e * .3, e)))   # (kind, point, facing)
for nm, (a_, b_) in (('Main', MAIN.clip['bridge']), ('Maple', MAPLE.clip['bridge'])):   # no passing on the bridges
    SOLID[nm].append((a_ - 3.0, b_ + 3.0))
def inside(s, spans, m=0.0): return any(min(a_, b_) - m <= s <= max(a_, b_) + m for a_, b_ in spans)
for r in ROADS:
    L_ = r.S[-1]; bl, so = BLANK[r.name], SOLID[r.name]
    t = 1.4 if r is MAIN else .8   # Main carries on the street's dashes (build_town.py: x -19.2 + 2.9 k)
    while t + 1.4 < L_ - (0 if r.closed else .5):
        if not inside(t, bl) and not inside(t + 1.4, bl) and not inside(t, so, .6) and not inside(t + 1.4, so, .6): ribbon(YV, YF, r, t, t + 1.4, 0, .055)
        t += 2.9
    mg = []   # overlapping no-passing spans merged: each drawn alone crossed the other's lines (the bridge's and the junction's)
    for a_, b_ in sorted((min(a_, b_), max(a_, b_)) for a_, b_ in so):
        if mg and a_ <= mg[-1][1]: mg[-1][1] = max(mg[-1][1], b_)
        else: mg.append([a_, b_])
    for a_, b_ in mg:
        a_, b_ = max(a_, 0 if not r.closed else a_), min(b_, L_ if not r.closed else b_)
        for k in range(int(math.ceil((b_ - a_) / 2.0))):   # cut where a blank (a junction box) falls inside
            u0, u1 = a_ + k * 2.0, min(b_, a_ + (k + 1) * 2.0)
            if inside((u0 + u1) / 2, bl): continue
            for l in (-.1, .1): ribbon(YV, YF, r, u0, u1, l, .05)
SIGNS.append(('speed', np.array([-13.5, float(st_ke(-13.5)) + .75]), np.array([-1.0, 0.0])))   # facing the cars coming down off the mountain, clear of the welcome sign (x -19.6..-17.2)
SIGNS.append(('speed', *right_post(MAIN, MAIN.S[-1] - 16, -1)))   # and for those leaving the square
o = poly('DashCentre', YV, YF, DASH)
for p_ in o.data.polygons:
    if p_.normal.z < 0: p_.flip()
put(o, gr)
o = poly('DashStopLines', WV, WF, PARK)
for p_ in o.data.polygons:
    if p_.normal.z < 0: p_.flip()
put(o, gr)
# the signs: modelled plates on galvanised posts, snow on their tops; each built facing -Y, then turned to face its drivers
SRED, SWHITE, SBLACK = mat('SignRed', 0xB3202A, .45), mat('SignWhite', 0xF2F0EA, .45), mat('SignBlack', 0x1C1C1E, .5)
SBACK, SPOST = metal('SignBack', 0x9EA2A8, .5, .7), metal('SignPost', 0xA9ADB2, .4, .8)
def road_sign(kind, px, pz, F):
    s_ = empty('Sign_' + kind, (0, 0, 0), gr); top = 2.55 if kind != 'speed' else 2.6; zc = 2.15
    put(box('SignPostBar', (.06, .06, top + .35), (0, .045, (top - .35) / 2), SPOST), s_)
    if kind == 'stop':
        rot = (math.pi / 2, math.radians(22.5), 0)
        put(cone('StopBack', .395, .395, .012, (0, .012, zc), SBACK, verts=8, rot=rot), s_)
        put(cone('StopRim', .38, .38, .01, (0, 0, zc), SWHITE, verts=8, rot=rot), s_)
        put(cone('StopFace', .345, .345, .01, (0, -.006, zc), SRED, verts=8, rot=rot), s_)
        letters('StopText', 'STOP', 'Bungee-Regular.ttf', 1.0, .004, (0, -.013, zc), SWHITE, s_, width=.5, height=.17)
        put(blob('SignSnow', [{'co': (0, .0, zc + .36), 'r': .05, 'size': (5.0, 1.0, .5)}], SNOW, res=.012, ratio=.5), s_)
    elif kind == 'yield':
        def tri(name, a, y0, y1, m):   # a point-down triangle of side a, its top edge at zc + .3
            zt = zc + .27; h = a * math.sqrt(3) / 2; pts = [(-a / 2, zt), (a / 2, zt), (0, zt - h)]
            v_ = [(x_, y_, z_) for y_ in (y0, y1) for (x_, z_) in pts]
            put(poly(name, v_, [(2, 1, 0), (3, 4, 5), (1, 4, 3, 0), (2, 5, 4, 1), (0, 3, 5, 2)], m), s_)
        tri('YieldBack', .92, .006, .018, SBACK); tri('YieldRim', .9, -.004, .006, SRED); tri('YieldFace', .56, -.01, -.004, SWHITE)
        letters('YieldText', 'YIELD', 'Bungee-Regular.ttf', 1.0, .004, (0, -.012, zc + .12), SRED, s_, width=.26, height=.07)
        put(blob('SignSnow', [{'co': (0, .0, zc + .28), 'r': .05, 'size': (8.0, 1.0, .5)}], SNOW, res=.012, ratio=.5), s_)
    else:
        put(box('SpeedBack', (.62, .012, .78), (0, .012, zc + .1), SBACK), s_)
        put(box('SpeedFace', (.6, .01, .76), (0, 0, zc + .1), SWHITE), s_)
        BD = Mesher()
        for z_ in (zc + .1 - .35, zc + .1 + .35): BD.box((0, -.006, z_), (.54, .004, .02))
        for x_ in (-.26, .26): BD.box((x_, -.006, zc + .1), (.02, .004, .72))
        BD.out('SpeedBorder', SBLACK, s_)
        letters('SpeedText', 'SPEED', 'Bungee-Regular.ttf', 1.0, .004, (0, -.008, zc + .36), SBLACK, s_, width=.4, height=.08)
        letters('SpeedText2', 'LIMIT', 'Bungee-Regular.ttf', 1.0, .004, (0, -.008, zc + .24), SBLACK, s_, width=.36, height=.08)
        letters('SpeedNum', '25', 'Bungee-Regular.ttf', 1.0, .004, (0, -.008, zc - .02), SBLACK, s_, height=.26)
        put(box('SignSnow', (.6, .05, .025), (0, .004, zc + .49), SNOW), s_)
    s_.rotation_euler.z = math.atan2(F[0], F[1]); s_.location = BL(px, pz, .14)
for kind, p, F in SIGNS: road_sign(kind, p[0], p[1], F)
LAYOUT['signals'] = [{'x': round(float(p[0]), 3), 'z': round(float(p[1]), 3), 'yaw': round(math.atan2(F[0], F[1]), 4), 'group': g_} for p, F, g_ in SIGNALS]
print('TOWN_MARKS', len(YF), 'yellow and', len(WF), 'white pieces,', len(SIGNS), 'signs,', len(SIGNALS), 'traffic lights')

# Town_signal (traffic_signal.gd, signal.tscn): a galvanised pole with a mast arm over the lane toward local -X (the road's
# middle, seen from the drivers), a head at the arm's end and one on the pole, lenses toward -Y (the drivers). The lenses
# are their own meshes (LensRed/LensAmber/LensGreen, each its own material) so the game lights them in turn.
SIG_X = 350
sg = item('Town_signal', SIG_X)
HOUS, VISOR = mat('SignalHousing', 0x2E3A30, .55), mat('SignalVisor', 0x1E2620, .6)
LENS = {'Red': mat('LensRed', 0x5A1410, .2), 'Amber': mat('LensAmber', 0x5A3E10, .2), 'Green': mat('LensGreen', 0x123E22, .2)}
put(cone('SignalPole', .1, .075, 5.5, (SIG_X, 0, 2.6), SPOST, verts=12), sg)
put(cone('SignalBase', .2, .16, .3, (SIG_X, 0, .1), SPOST, verts=12), sg)
put(cone('SignalArm', .065, .045, 3.1, (SIG_X - 1.55, 0, 5.1), SPOST, verts=10, rot=(0, math.pi / 2, 0)), sg)
put(box('SignalBrace', (1.5, .04, .04), (SIG_X - .7, 0, 4.78), SPOST, rot=(0, math.radians(-22), 0)), sg)
put(cone('SignalCap', .11, .02, .12, (SIG_X, 0, 5.4), SPOST, verts=12), sg)
put(blob('SignalArmSnow', [{'co': (SIG_X - 1.5, 0, 5.16), 'r': .04, 'size': (36.0, 1.4, .6)}], SNOW, res=.015, ratio=.5), sg)
def signal_head(hx, hz):
    put(box('SignalHousing', (.34, .26, 1.0), (hx, 0, hz), HOUS, bevel=.03), sg)
    put(box('SignalBackplate', (.56, .02, 1.2), (hx, .14, hz), mat('SignalPlate', 0x111311, .6)), sg)
    VS = Mesher()
    for k, (nm, dzz) in enumerate((('Red', .31), ('Amber', 0.0), ('Green', -.31))):
        put(cone('Lens' + nm, .11, .11, .02, (hx, -.135, hz + dzz), LENS[nm], verts=16, rot=(math.pi / 2, 0, 0)), sg)
        VS.box((hx, -.27, hz + dzz + .125), (.27, .26, .015), rot=(-.25, 0, 0))
        for sx in (-1, 1): VS.box((hx + sx * .13, -.23, hz + dzz + .04), (.015, .18, .17))
    VS.out('SignalVisors', VISOR, sg)
    put(blob('SignalSnow', [{'co': (hx, 0, hz + .52), 'r': .07, 'size': (2.2, 1.6, .5)}], SNOW, res=.015, ratio=.5), sg)
signal_head(SIG_X - 2.7, 4.5)
signal_head(SIG_X - .32, 3.0)
put(box('SignalBracket', (.2, .06, .06), (SIG_X - .16, 0, 3.3), SPOST), sg); put(box('SignalBracket', (.2, .06, .06), (SIG_X - .16, 0, 2.7), SPOST), sg)
put(box('SignalHanger', (.04, .04, .14), (SIG_X - 2.7, 0, 5.04), SPOST), sg)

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
        if r is STREET:   # its parking lanes narrow away over its last 4 m (build_town.py ke)
            dd = min(math.hypot(q[0] - min(max(q[0], -20.0), 20.0), q[1]) - 3.2 - SPK * float(ssf(0, 4, min(min(max(q[0], -20.0), 20.0) + 20, 20 - min(max(q[0], -20.0), 20.0)))) for q in pts) + r.half
        else: dd = pdist(pts, r.P)[0].min()
        if dd < r.half + 2.55: BAD.append('%s on %s (%.1f m)' % (k, r.name, dd))
    rd = pdist(pts, RIVER)[0].min()
    if rd < RW + 2.0 and k not in ('mill',): BAD.append('%s by the river (%.1f m)' % (k, rd))
    if min(paved_sd(p[0], p[1]) for p in pts) < 0: BAD.append('%s on the square' % k)
    if any(not (TB[0] + 1 < p[0] < TB[1] - 1 and TB[2] + 1 < p[1] < TB[3] - 1) for p in pts) and k != 'Arcade': BAD.append('%s outside the town' % k)   # the arcade stands on the road in, like the gas station (build_road.py ARC_PAD)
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
        p = r.P[i] + r.N[i] * side * (r.half + .6)
        cl = (r.closed and side == r.inner) or walk_ok(pw[0], pw[1]) <= 0 or net_sd(pw[0], pw[1]) < .3 or net_sd(p[0], p[1]) < .45   # not out on another road's asphalt
        if not cl:
            f = -r.N[i] * side; lamp(p[0], p[1], f[0], f[1])
        side = -side
for (lx, lz) in ((SQ[0] + 3.0, PLAZA[2] + .7), (PLAZA[0] + .7, SQ[1] - 3.0), (PLAZA[1] - .7, SQ[1] - 1.5), (SQ[0], PLAZA[3] - .7)):
    lamp(lx, lz, SQ[0] - lx, SQ[1] - lz)
for ang in (35.0, 215.0):   # the cul-de-sac: two lamps on its outer walk, facing in
    c_, s_ = math.cos(math.radians(ang)), math.sin(math.radians(ang)); rr_ = LOOP_R + LOOP.half + .6
    lamp(LOOP_C[0] + rr_ * c_, LOOP_C[1] + rr_ * s_, -c_, -s_)
LATE_FOOT = ('Arcade', 'Church')   # lots added after the forest was laid out (free_at skips them)
OLD_FOOT = [('chapel', np.array([101.0, -54.1]), (4.0, 6.5), (np.array([1.0, 0.0]), np.array([0.0, 1.0])))]   # the old chapel's lot: free_at still keeps off it, so the forest stays as it was
def free_at(px, pz, clear=2.0):
    if pdist([(px, pz)], RIVER)[0][0] < RW + 3.2 or lake_q(px, pz) < 1.35 or math.hypot(px - POOL[0], pz - POOL[1]) < POOL[2] + 2.5: return False
    if paved_sd(px, pz) < 2.0: return False
    if px < 21 and abs(pz) < 3.3 + SPK: return False
    for r in ALLR:
        if pdist([(px, pz)], r.P)[0][0] < r.half + 3.4: return False
    for (k, c, hs, ax) in FOOT + OLD_FOOT:
        if k in LATE_FOOT: continue   # tree_clear drops what stands on it: the forest elsewhere stays as it was
        q = np.array([px, pz]) - c
        if abs(q @ ax[0]) < hs[0] + clear and abs(q @ ax[1]) < hs[1] + clear + (2.5 if k in ('Cafe', 'Bakery', 'Post', 'TownHall', 'Library', 'IceCream') else 0): return False
    if abs(px - FALL_X) < 12 and -86 < pz < -78: return False   # the cliff face and the falls
    return True
# clearance (Christian 2026-12-13: no trees clipping into buildings or on the walks and roads): drop any tree or maple whose
# trunk stands on asphalt, a sidewalk or the paved square, or whose crown would reach into a building
CROWN = {'young': 1.1, 1: 1.9, 2: 1.9, 3: 1.7, 4: 1.7, 'Maple_1': 3.3, 'Maple_2': 3.6, 'Maple_3': 3.2}
def foot_d(px, pz):   # distance to the nearest building footprint (0 inside)
    best = 1e9
    for (k, c, hs, ax) in FOOT:
        q = np.array([px, pz]) - c
        best = min(best, math.hypot(max(abs(q @ ax[0]) - hs[0], 0), max(abs(q @ ax[1]) - hs[1], 0)))
    return best
def tree_clear(t):
    px, pz = t['x'], t['z']
    if t['kind'] == 'Maple_grand': return True   # in its planter, the cul-de-sac round it
    if float(net_sd(px, pz)) < NET_WALK + .5 or float(paved_sd(px, pz)) < .6: return False      # off the roads, walks and square
    if -21 < px < 21 and abs(pz) < float(st_ke(px)) + 3.2: return False                         # the street's own walks
    return foot_d(px, pz) > CROWN.get(t['kind'], 2.0) * float(t['s']) + .3
# maples (build_maples.py, road_maples.glb; town.gd plants them): the old giant on the cul-de-sac's island, and maples
# all through Maplewood Falls, in the yards behind the walks along every road (Christian 2026-12-12)
LAYOUT['maples'] = [{'kind': 'Maple_grand', 'x': LOOP_C[0], 'z': LOOP_C[1], 'y': .45, 's': 1.0, 'r': 2.2, 'trunk': .75}]
mr_ = _r.Random(23)
for k in range(20000):
    if len(LAYOUT['maples']) >= 32: break
    px, pz = mr_.uniform(TB[0] + 5, TB[1] - 5), mr_.uniform(max(TB[2] + 5, -80), TB[3] - 5)
    if px < -14 and abs(pz) < 18: continue   # the view up the street from the road stays clear, as for the pines
    near = min(float(pdist([(px, pz)], r.P)[0][0]) - r.half for r in ROADS)
    if not 3.6 < near < 12.0 or not free_at(px, pz, 1.2): continue   # in town, by a road, clear of houses
    if any(math.hypot(px - t['x'], pz - t['z']) < 8.5 for t in LAYOUT['maples']): continue
    t_ = {'kind': 'Maple_%d' % mr_.choice((1, 2, 3)), 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3),
          's': round(mr_.uniform(.8, 1.0), 2), 'r': round(mr_.uniform(0, TAU_), 2), 'trunk': .3}
    if tree_clear(t_): LAYOUT['maples'].append(t_)
print('TOWN_MAPLES', len(LAYOUT['maples']))
tr_ = _r.Random(11)
for k in range(5200):
    px, pz = tr_.uniform(TB[0] + .5, TB[1] - .5), tr_.uniform(TB[2] + .5, TB[3] - .5)
    edge = min(px - TB[0], TB[1] - px, pz - TB[2], TB[3] - pz)
    on_ridge = pz < -82
    p_keep = .9 if edge < 7 else .5 if on_ridge else .55 if edge < 14 else .06
    if px < -14 and abs(pz) < 18: p_keep = 0   # keep the view up the street from the road clear
    if tr_.random() > p_keep or not free_at(px, pz, 1.6): continue
    if any(math.hypot(px - t['x'], pz - t['z']) < (3.4 if t['kind'] != 'young' else 2.2) for t in LAYOUT['trees']): continue
    if any(math.hypot(px - t['x'], pz - t['z']) < 4.0 for t in LAYOUT['maples']): continue   # under a maple's crown
    kind = 'young' if (edge > 14 and not on_ridge and tr_.random() < .7) else tr_.choice((1, 2, 3, 4))
    LAYOUT['trees'].append({'kind': kind, 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3),
                            's': round(tr_.uniform(.8, 1.25) if kind != 'young' else tr_.uniform(.75, 1.05), 2), 'r': round(tr_.uniform(0, TAU_), 2)})
for key_ in ('trees', 'maples'):
    n0 = len(LAYOUT[key_]); LAYOUT[key_] = [t for t in LAYOUT[key_] if tree_clear(t)]
    print('TREE_CLEARANCE %s: dropped %d of %d' % (key_, n0 - len(LAYOUT[key_]), n0))
assert all(tree_clear(t) for k_ in ('trees', 'maples') for t in LAYOUT[k_])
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
