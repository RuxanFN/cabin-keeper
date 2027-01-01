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
TB = (-20.0, 208.0, -96.0, 120.0)   # the town's ground: x0, x1, z0, z1 (build_road.py TOWN_X / TOWN_Z clears the terrain)
TB0 = (-20.0, 110.0, -96.0, 42.0)   # the old town (before Christian's expansion, 2026-12-24): its woods and maples are still drawn over this, so they stay as they were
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
SHORE = Road('Shore', 3.0, [(64.7, 3.0), (72, 4.5), (80, 7.5), (88, 11), (95, 14), (102, 17), (114, 19.5), (127, 20), (140, 20)])   # Shore Lane, east off Lake Lane past the ice cream parlour to Cedar Street
# The new side of town (Christian 2026-12-24: "almost triple the size"), east and south of the old one, reached by two ways in: East Main
# Street off Church Lane, and Shore Lane carried on. East Main crosses Cedar Street and the Crescent at the town's second set of traffic
# lights; Mill Road and Mill Cross make the blocks of a little downtown; Cedar Street winds on south to the houses round Pine Loop.
def bulb(name, c): return Road(name, 5.2, circle(*c, 2.6, n=40), closed=True)   # a dead end's turnaround: a plain round of asphalt 7.8 m out
EMAIN = Road('EastMain', 3.2, [(94, -25.2), (100.5, -21.6), (109, -17.2), (122, -13.6), (138, -12), (154, -13), (171, -17), (183, -24), (189.5, -34), (191, -46)])
CEDAR = Road('Cedar', 3.0, [(138, -12), (139, 2), (140, 20), (138.5, 38), (133, 54), (122, 67), (106, 76), (88, 81), (74, 83.5), (62.5, 86)])
CRES = Road('Crescent', 3.0, [(138, -12), (137, -25), (133, -38), (133, -49), (141, -58.5), (154, -61), (166, -56.5), (172, -46), (172.5, -32), (171, -17)])
CROSS = Road('MillCross', 3.0, [(140, 20), (156, 21), (174, 20)])
MILL = Road('MillRoad', 3.0, [(171, -17), (172.5, 0), (174, 20), (171, 38), (162, 50), (148, 55.5), (133, 54)])
QUARRY = Road('Quarry', 3.0, [(110, 74), (117, 87), (131, 96), (149, 97), (166, 90), (176, 76), (177, 60), (168.5, 42.5)])
LANE_S = Road('Heron', 3.0, [(88, 81), (87, 69), (81, 59), (71, 55)])
PINE = Road('PineLoop', 3.0, catmull([(62.5, 86), (58, 99), (40, 104), (18, 103), (0, 98), (-6, 86), (2, 75), (22, 70), (42, 71), (57, 74), (62.5, 86)], .5)[0][:-1], closed=True)
BULB_M, BULB_H = bulb('MillEnd', (191, -46)), bulb('HeronEnd', (71, 55))
BULBS = [BULB_M, BULB_H]
ROADS0 = [MAIN, MAPLE, FALLS, CHURCH, LAKE, SHORE, RING, LOOP]   # the old town's
ROADS = ROADS0 + [EMAIN, CEDAR, CRES, CROSS, MILL, QUARRY, LANE_S, PINE] + BULBS
ALLR0, ALLR = ROADS0 + [STREET], ROADS + [STREET]
DISCS = {'Overlook': (59.0, -72.0, 5.5), 'Chapel': (101.0, -40.5, 4.5)}   # flagstone rounds at .15
sys.path.insert(0, HERE)
import town_map_ridge as TMR
RIVER = TMR.RIVER                          # shared with the clay river (build_river.py)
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
    H = TMR.crest(px); held = np.maximum(ssf(-96.0, -91.0, pz), ssf(30.0, 13.0, np.abs(px - FALL_X)))   # its back slopes away, but behind the falls the ground stays up: the river comes in there (build_road.py dig)
    zf = 2.2 * np.sin(px * .07) + 1.3 * np.sin(px * .19 + 2)   # the ridge's foot wanders
    zf = zf * (1 - ssf(12.0, 6.0, np.abs(px - FALL_X)))           # but not by the falls
    H = H * ssf(204.0, 182.0, px)   # it runs out before the town's east edge
    h = H * ssf(-79.5 + zf, -85.0 + zf, pz) * held
    steep = ssf(8.0, 4.0, np.abs(px - FALL_X)) * ssf(-79.5, -82.0, pz) * held   # a cliff behind the falls
    h = np.maximum(h, H * steep)
    notch = ssf(3.4, 2.0, np.abs(px - FALL_X)) * ssf(-81.2, -82.2, pz)   # the stream's channel over the lip
    return np.where(notch > 0, np.minimum(h, h * (1 - notch) + 4.35 * notch), h)
def base_h(px, pz): return .12 + ridge(px, pz) + .03 * np.sin(np.asarray(px) * .37) * np.sin(np.asarray(pz) * .29)
def ground_h(px, pz):
    px, pz = np.asarray(px, float), np.asarray(pz, float); Q = np.stack([px.ravel(), pz.ravel()], 1)
    b = base_h(px, pz).ravel(); y = b.copy()
    sd = road_sd(Q[:, 0], Q[:, 1]); y = np.minimum(y, .115 + (b - .115) * ssf(2.9, 4.5, sd))   # level just under the walks' tops beside them
    y = np.minimum(y, -.08 + (y + .08) * ssf(1.1, 2.1, sd))   # and sunk beneath them and the roads; up again by the walk's back edge, so no ditch shows there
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
def street_band(px, pz):   # signed distance to the street itself, between its kerbs' faces (build_town.py ke: the south side meets the wider mountain road)
    px, pz = np.asarray(px, float), np.asarray(pz, float)
    k = lambda x_: st_ke(x_) + np.where((pz > 0) & (x_ < 0), (WEST_S - 3.2) * (1 - (st_ke(x_) - 3.2) / SPK), 0)
    return np.maximum((np.abs(pz) - k(px)) / np.hypot(1, (k(px + .05) - k(px - .05)) / .1), px - 20.0)
T_ENDS = {'Main': (0, 3), 'Maple': (0, 3), 'Falls': (3, 0), 'Church': (3, 0), 'Lake': (3, 3), 'Shore': (3, 3), 'EastMain': (3, 0), 'Cedar': (3, 3), 'Crescent': (3, 3), 'MillCross': (3, 3), 'MillRoad': (3, 3), 'Quarry': (3, 3), 'Heron': (3, 0)}   # metres
def trimmed(r):   # a road that ends on another's centreline, stopped short of it: its rounded end pushed that road's far kerb out (into the square, the cul-de-sac's island)
    a, b = T_ENDS.get(r.name, (0, 0)); return r.P[(r.S >= a) & (r.S <= r.S[-1] - b)]
def road_sd(px, pz):
    """net_sd with the street in it: the whole town's asphalt as one shape. (net_sd alone still places the lamps and trees.)"""
    Q = np.stack([np.ravel(px), np.ravel(pz)], 1); d = np.minimum(street_band(Q[:, 0], Q[:, 1]), pdist(Q, trimmed(MAIN))[0] - MAIN.half)   # end to end: a plain join
    for r in ROADS[1:]: d = smin(d, pdist(Q, trimmed(r))[0] - r.half, NET_K)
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

# ---------------------------------------------------------------- the streets: one asphalt shape, kerb stones, pavers
# The whole town's asphalt, the street's included, is one shape: each road is a band round its centreline, and the bands
# are joined with a smooth minimum (road_sd), which rounds every junction's corners into a curve of about NET_K m. The
# asphalt is that shape filled in, running on under the kerb. The kerb stones stand along its edge (KRUNS), and the pavers
# are laid out from them, square to the kerb. How far out each point of the kerb may pave is worked out first (reach): up
# to WALK_W, stopping halfway to any other kerb's walk and where the walk's own bend would fold it over. So corners fan
# round, walks that meet share a joint, and nothing overlaps or leaves a hole; a mortar bed lies under all of it.
def rect_sd(px, pz, x0, x1, z0, z1):   # signed distance to an axis box (negative inside)
    qx = np.maximum(x0 - px, px - x1); qz = np.maximum(z0 - pz, pz - z1)
    return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0)
def bridge_sd(px, pz, X, half_len, half_w):   # the box round a bridge (crossing() result), along its road
    _, P_, T_ = X; dx, dz = np.asarray(px) - P_[0], np.asarray(pz) - P_[1]
    u, w = dx * T_[0] + dz * T_[1], -dx * T_[1] + dz * T_[0]
    return rect_sd(u, w, -half_len, half_len, -half_w, half_w)
def no_kerb(px, pz):   # > 0 where a kerb may stand: not on a paved round or square, nor through the straight covered bridge (the lane bends in it)
    return np.minimum(paved_sd(px, pz) + .05, bridge_sd(px, pz, MAPLE_X, CB_L - .1, 6.0))
def walk_ok(px, pz):   # > 0 where a town walk may run (the lamps stand on them): off the street, bridges, square, the cul-de-sac's island, the lake shore
    return np.minimum.reduce([np.maximum(np.asarray(px, float) - 20.2, np.abs(np.asarray(pz, float)) - (st_ke(px) + 2.7)), bridge_sd(px, pz, MAIN_X, SB_L, 6.0),
                              bridge_sd(px, pz, MAPLE_X, CB_L, 6.0), paved_sd(px, pz) - .25, off_shore(px, pz)])
def off_shore(px, pz):
    return np.minimum(np.hypot(np.asarray(px) - LOOP_C[0], np.asarray(pz) - LOOP_C[1]) - LOOP_R, (lake_q(px, pz) - 1.32) * 10.0)
def pave_ok(px, pz):   # > 0 where pavers may lie: into the covered bridge's portal but no further, and inside the stone bridge's parapets
    _, P_, T_ = MAIN_X; dx, dz = np.asarray(px) - P_[0], np.asarray(pz) - P_[1]
    u, w = np.abs(dx * T_[0] + dz * T_[1]), np.abs(-dx * T_[1] + dz * T_[0])
    side = 4.72 + 1.3 * ssf(SB_L + .8, SB_L + 3.4, u) - w
    return np.minimum.reduce([bridge_sd(px, pz, MAPLE_X, CB_L - .15, 6.0), paved_sd(px, pz) - .01, off_shore(px, pz), np.where((u < SB_L + 3.4) & (w < 9), side, 9.0)])
def hump_z(px, pz):   # the stone bridge's rise, over its road and walks
    _, P_, T_ = MAIN_X; dx, dz = np.asarray(px) - P_[0], np.asarray(pz) - P_[1]
    u, w = dx * T_[0] + dz * T_[1], -dx * T_[1] + dz * T_[0]
    return MAIN.hump[2] * np.cos(np.pi * np.minimum(np.abs(u), SB_L) / (2 * SB_L)) ** 2 * (np.abs(u) < SB_L) * ssf(7.5, 5.5, np.abs(w))
def road_top(px, pz):
    """The asphalt's top: a 5 cm crown that levels off in the middle of junctions, a soft gutter along the kerb, and the
    stone bridge's hump. The street keeps its own crown (build_town.py), blending into the roads that leave it."""
    px, pz = np.asarray(px, float), np.asarray(pz, float); d = -road_sd(px, pz); H = 3.0
    z = .05 * np.maximum(0, 1 - ((H - np.clip(d, .3, H)) / (H - .3)) ** 2)
    k = ssf(2.0, 0, np.maximum(np.maximum(px - 18.0, np.abs(pz) - 3.2 - SPK), 0))
    return z * (1 - k) + lane_crown(px, pz) * k + gutter(d) * ssf(-20.0, -19.0, px) + hump_z(px, pz)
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
from mathutils.kdtree import KDTree
in_street = lambda px, pz: 2 if px > 110.0 or pz > 42.0 else px < 20.0 and pz > -10.8   # True: the part of all this that goes in Town_street; 2: the new side of town, meshes of its own so it can be out of view
XG = np.arange(TB[0], TB[1] + NET_STEP, NET_STEP / 2); ZG = np.arange(TB[2], TB[3] + NET_STEP, NET_STEP / 2)
SD = road_sd(*np.meshgrid(XG, ZG, indexing='ij'))
# the asphalt, 8 cm on under the kerb
polys, pos, _ = marching(SD[::2, ::2] - .08, XG[0], ZG[0], NET_STEP)
AT = np.array(list(pos.values())); AZ = dict(zip(pos, road_top(AT[:, 0], AT[:, 1])))
for name, rt_, street in (('Road', st, True), ('RoadNetwork', gr, False), ('RoadNetworkEast', gr, 2)):
    ps = [p_ for p_ in polys if in_street(*np.mean([pos[k] for k in p_], 0)) == street]; keys = list(dict.fromkeys(k for p_ in ps for k in p_)); idx = {k: n for n, k in enumerate(keys)}
    o = poly(name, [BL(*pos[k], AZ[k]) for k in keys], [tuple(idx[k] for k in p_) for p_ in ps], ASPH); me_ = o.data; uvl = me_.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me_.loops): co = me_.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / ASPH_TILE, co.y / ASPH_TILE)
    if me_.polygons[0].normal.z < 0: me_.flip_normals()
    for p_ in me_.polygons: p_.use_smooth = True
    me_.normals_split_custom_set_from_vertices([(0, 0, 1)] * len(me_.vertices) if street is True else [tuple(Vector((-(hump_z(x_ + .1, z_) - hump_z(x_ - .1, z_)) / .2, (hump_z(x_, z_ + .1) - hump_z(x_, z_ - .1)) / .2, 1)).normalized()) for x_, z_ in (pos[k] for k in keys)])
    put(o, rt_)
# the kerb's line: the shape's edge wherever a kerb may stand, evened out to a point every 20 cm and set back on the edge
_, kpos, ksegs = marching(SD, XG[0], ZG[0], NET_STEP / 2)
def mid_ok(a, b): m = (np.array(kpos[a]) + np.array(kpos[b])) / 2; return no_kerb(m[0], m[1]) > 0
KRUNS = []   # (points, outward normals, arc lengths) per run
for run in chains([s_ for s_ in ksegs if mid_ok(*s_)]):
    Q = np.array([kpos[k] for k in run], float); L_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    if L_[-1] < 1.0: continue
    n = int(round(L_[-1] / .2)) + 1; ss_ = np.linspace(0, L_[-1], n); Q = np.stack([np.interp(ss_, L_, Q[:, 0]), np.interp(ss_, L_, Q[:, 1])], 1)
    for _ in range(3):
        gx, gz = [(road_sd(Q[:, 0] + a, Q[:, 1] + b) - road_sd(Q[:, 0] - a, Q[:, 1] - b)) / .1 for a, b in ((.05, 0), (0, .05))]
        G = np.stack([gx, gz], 1); G /= np.linalg.norm(G, axis=1)[:, None] + 1e-9; Q = Q - G * road_sd(Q[:, 0], Q[:, 1])[:, None]
    if run[0] == run[-1]: Q[-1], G[-1] = Q[0], G[0]
    KRUNS.append((Q, G, np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])))
kd = KDTree(sum(len(Q) for Q, _, _ in KRUNS)); n = 0
for Q, _, _ in KRUNS:
    for q in Q: kd.insert((q[0], q[1], 0), n); n += 1
kd.balance()
def reach(run):
    """How far out from each point of the kerb its own walk goes."""
    Q, Nn, S = run; out = np.zeros(len(Q)); ds = np.arange(.25, WALK_W + .001, .05)
    turn = np.gradient(np.unwrap(np.arctan2(Nn[:, 1], Nn[:, 0])), S); T = np.gradient(Q, axis=0); turn *= np.sign(T[:, 0] * Nn[:, 1] - T[:, 1] * Nn[:, 0])
    ok = np.stack([pave_ok(Q[:, 0] + Nn[:, 0] * d, Q[:, 1] + Nn[:, 1] * d) for d in ds], 1) > 0
    for i in range(len(Q)):
        for j, d in enumerate(ds):
            p = Q[i] + Nn[i] * d
            if not ok[i, j] or d * turn[i] > .93 or kd.find((p[0], p[1], 0))[2] < d - .012: break
            out[i] = d
    north = (Q[:, 0] < -16.5) & (Q[:, 1] < 0); return np.where(north, out * walk_end(Q[:, 0]), out)
def spans_where(S, on):   # the arc spans over which `on` holds
    k = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]]))); return [(S[a], S[b - 1]) for a, b in zip(k[::2], k[1::2]) if b - a > 2]
kr = np.random.default_rng(31); lost = 0; REACH = [reach(r) for r in KRUNS]
KM, PM, BM = [{True: Clay(), False: Clay(), 2: Clay()} for _ in range(3)]
for run, D in zip(KRUNS, REACH):
    inside_ = np.array([in_street(*q) for q in run[0]])
    for street in (True, False, 2):
        for a, b in spans_where(run[2], inside_ == street):
            i0 = int(np.searchsorted(run[2], b)); b2 = run[2][min(i0 + 1, len(run[2]) - 1)] if street is not True or b < run[2][-1] else b   # up to the next span's first point
            kerb_stones(KM[street], run, [(a, b2)], kr); on = (D > .45) & (run[2] >= a - 1e-6) & (run[2] <= b2 + 1e-6)
            lost += pavers(PM[street], run, D, spans_where(run[2], on), kr); bed(BM[street], run, np.where(bridge_sd(run[0][:, 0], run[0][:, 1], MAPLE_X, CB_L, 6.0) < 0, .6, D), [(a, b2)])   # up to the covered bridge's boards too
def meet_round(run, D, i, away):
    """Pavers from a walk's square end (the run's point i) on to the edge of the flagstone round it stops at, if it does."""
    Q, Nn, _ = run; q, n = Q[i], Nn[i]
    for cx, cz, r in DISCS.values():
        if abs(np.hypot(*(q - (cx, cz))) - r) > .4: continue
        C = np.array((cx, cz)); ang = lambda p: math.atan2(p[1] - cz, p[0] - cx); rim = lambda a, g=0.0: C + (r + g) * np.array((math.cos(a), math.sin(a)))
        side = np.array([q + n * d for d in np.linspace(KERB_W, D[i], 3)]); a = np.unwrap([ang(p) for p in side])
        for k in range(2):   # inner and outer paver, each from the walk's end to the round's rim
            arc = [rim(t, .01) for t in np.linspace(a[k + 1], a[k], 4)]
            PM[False].paver([side[k], side[k + 1]] + arc, WALK_TOP, (0, k, 4, 4), PAVER)
        BM[False].paver([side[0] - away * .1, side[2] + n * .05 - away * .1] + [rim(t, -.1) for t in np.linspace(a[2], a[0], 6)], WALK_TOP - .028, None, ((0, -.12, .95), (.004, 0, .05)))
for run, D in zip(KRUNS, REACH):
    for i, j in ((0, 1), (-1, -2)):
        e = run[0][i] - run[0][j]
        if D[i] > 1: meet_round(run, D, i, e / np.linalg.norm(e))
for street, rt_, sfx in ((True, st, ''), (False, gr, 'Network'), (2, gr, 'NetworkEast')):
    KM[street].out('Curb' + sfx, CURB, rt_, hump_z); PM[street].out('Sidewalk' + sfx, WALK, rt_, hump_z)
    BM[street].out('SidewalkBed', MORTAR, rt_, hump_z)
print('TOWN_STREETS', len(KRUNS), 'kerbs,', round(sum(r[2][-1] for r in KRUNS)), 'm;', sum(len(M.F) for d_ in (KM, PM, BM) for M in d_.values()), 'faces;', lost, 'pavers too small to lay')
# Main Street's centre line is drawn with every road's below (lane paint and traffic control); its old dashes' random
# draws stay, so everything placed after keeps its looks
for k in np.arange(3.0, MAIN.S[-1] - 4, 2.9):
    if MAIN.clip['bridge'][0] - 1 < k < MAIN.clip['bridge'][1] + 1: continue
    for t0 in np.arange(0, 1.4, .35): rt.random()


# ---------------------------------------------------------------- the square and the flagstone rounds
fr_ = np.random.default_rng(12)
def paved(name, outline, rim):
    """Flagstones over a convex outline (x, z points in order), on a bed that runs on under the kerb round it; with rim, its own."""
    C = np.array(outline); C = C if _area(C) > 0 else C[::-1]; M, B = Clay(), Clay(); inner = _inset(C, KERB_W + .004) if rim else C
    n = flags(M, inner, fr_); M.out(name + 'Flags', WALK, gr)
    B.paver([tuple(q) for q in (C if rim else _inset(C, -.1))], WALK_TOP - .028, None, ((0, -.25, .95), (.004, 0, .05))); B.out(name + 'Bed', MORTAR, gr)
    if rim:
        Q = np.vstack([C, C[:1]]); S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]); Nn = C.mean(0) - Q; Nn /= np.linalg.norm(Nn, axis=1)[:, None]
        K = Clay(); kerb_stones(K, (Q, Nn, S), [(0, S[-1])], fr_); K.out('Curb' + name, CURB, gr)
    return n
n = paved('Square', rrect(*PLAZA, n=12), False) + sum(paved('Round' + k, circle(cx, cz, r, 60), True) for k, (cx, cz, r) in DISCS.items())
print('TOWN_FLAGS', n, 'too small to lay')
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
# the cul-de-sac's island: a round dry-stone planter inside its kerb, heaped with snow, the old giant maple growing out of it
# (layout maples: Maple_grand). The old flat snow cone ran out over the kerb (Christian 2026-12-12)
IR_ = LOOP_R - LOOP.half - .22   # just inside the kerb's back
put(lathe_('LoopPlanter-colonly', [(IR_ - .13, -.05), (IR_ - .13, .62)], STONE, seg=28, at=BL(*LOOP_C, 0)), gr)   # the planter you see is clay (build_square.py waterside)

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
LAYOUT = {'buildings': [], 'place': {}, 'lamps': [], 'trees': [], 'walls': [], 'props': {}}
def prop(name, gx, gz, yaw=0.0, h=0.0):   # where build_square.py stands a clay thing: Blender's x, y, z and degrees
    LAYOUT['props'].setdefault(name, []).append([round(float(v), 4) for v in (gx, -gz, h, math.degrees(yaw))])
prop('LoopPlanter', *LOOP_C); prop('loop_r', IR_ - .13, 0)
def solids(g, name, boxes_):   # what you bump into where all you see is clay: [centre, size, rotation]
    M = Mesher()
    for b in boxes_: M.box(*b)
    M.out(name + '-colonly', STONE, g)
BRIDGE_STONE = mat('BridgeStone', 0x9A948C, .9)

# the stone bridge on Main Street: a low arch, the road humped over it, walkways and parapets with snow on the caps
i_, P_, T_ = MAIN_X; g = frame('StoneBridge', gr)
hump = lambda u: MAIN.hump[2] * math.cos(math.pi * min(abs(u), SB_L) / (2 * SB_L)) ** 2
arch = lambda u: -1.15 + 1.35 * math.sqrt(max(0.0, 1 - (u / 5.0) ** 2))
US = np.linspace(-SB_L, SB_L, 57)
deck_b = lambda u: arch(u) if abs(u) < 5.0 else -1.3
prism('BridgeDeck', US, -5.15, 5.15, deck_b, lambda u: hump(u) - .04, BRIDGE_STONE, g)   # under the asphalt
for sy in (-1, 1):   # the parapets, piers and lanterns you see are clay (build_square.py waterside)
    y0, y1 = sorted((sy * 4.62, sy * 5.25)); prism('BridgeParapet-colonly', US, y0, y1, lambda u: hump(u) - .05, lambda u: hump(u) + 1.18, BRIDGE_STONE, g)
solids(g, 'BridgePiers', [((a * (SB_L + .25), sy * 5.3, .45), (.8, 1.4, 1.95)) for a in (-1, 1) for sy in (-1, 1)] + [((a * (SB_L - .3), sy * 4.92, hump(SB_L - .3) + 1.75), (.36, .36, 1.1)) for a in (-1, 1) for sy in (-1, 1)])
prop('StoneBridge', P_[0], P_[1], road_yaw(T_))
place(g, P_[0], P_[1], road_yaw(T_))

# the covered bridge on Maple Lane: barn-red plank walls with window slots, a snowy gable roof, lanterns at each portal
i_, P_, T_ = MAPLE_X; g = frame('CoveredBridge', gr)
HW, WH = 4.6, 3.8   # inner half width, wall height
prism('CBDeck', np.linspace(-CB_L, CB_L, 3), -HW - .1, HW + .1, lambda u: -.7, lambda u: -.03, mat('CBTimber', 0x5A3A26, .8), g)
CB_W = Mesher()   # what you bump into; all you see but the deck and the walks is clay (build_bridge.py, clay_bridge.glb)
for sy in (-1, 1):
    put(box('CBWalk', (2 * CB_L, 1.4, .19), (0, sy * (HW - .7), .065), mat('CBBoards', 0x7A5234, .85)), g)
    CB_W.box((0, sy * (HW - .05), WH / 2), (2 * CB_L, .26, WH))
CB_W.out('CBWalls-colonly', STONE, g)
for k, u in enumerate((-CB_L / 2, 0.0, CB_L / 2)): empty('BridgeLight_%d' % k, (u, 0, WH - .7), g)
place(g, P_[0], P_[1], road_yaw(T_))

# ---------------------------------------------------------------- the market square
def metal(name, hexcol, rough=.25, metallic=.85):
    m = mat(name, hexcol, rough); b = m.node_tree.nodes.get('Principled BSDF')
    if b: b.inputs['Metallic'].default_value = metallic
    return m

SQ = ((PLAZA[0] + PLAZA[1]) / 2, (PLAZA[2] + PLAZA[3]) / 2)   # (64, -17.5)
# the bandstand, the pine's planter, the benches, the lamp posts, the stalls: all you see is clay (build_square.py square), on the old
# ones' measurements; here are their colliders. Names keep "Gazebo" and "Dock" (audio.gd's boards)
g = frame('Gazebo', gr); DZ, AP8 = .58, 3.0 * math.cos(math.pi / 8)
put(lathe_('GazeboDeck-colonly', [(3.22, -.2), (3.22, DZ)], STONE, seg=8, rot0=TAU_ / 16), g)
solids(g, 'GazeboSteps', [((0, -3.55 - k * .32, (DZ - k * .18) / 2 - .05), (1.9 + k * .2, .34, DZ - k * .18 + .1)) for k in range(3)])
solids(g, 'GazeboPosts', [((3 * math.cos(a), 3 * math.sin(a), DZ + 1.4), (.22, .22, 2.8), (0, 0, a)) for a in ((k + .5) * TAU_ / 8 for k in range(8))]
       + [((AP8 * math.cos(a), AP8 * math.sin(a), DZ + .5), (.14, 2.1, 1.0), (0, 0, a)) for k in range(8) if k != 6 for a in (k * TAU_ / 8,)]   # the rail, open to its steps
       + [((-.75, 1.1, DZ + .5), (.35, .35, 1.0)), ((-.03, 1.15, DZ + .16), (.5, .5, .32))])                                                      # the music stand, the drum
put(cone('GazeboCeiling', 3.2, 3.2, .05, (0, 0, DZ + 2.85), mat('GazeboWhite', 0xEFE8DA, .7), verts=8, rot=(0, 0, TAU_ / 16)), g)   # `Ceiling`: out of the snow
place(g, SQ[0], SQ[1], 0, .15); prop('Gazebo', *SQ, h=.15)
TREE_AT = (70.6, -21.6)   # the square's big pine (town.tscn SquareTree), in a dressed stone planter
g = frame('Planter', gr); put(lathe_('PlanterWall-colonly', [(1.78, -.1), (1.82, .52)], STONE, seg=12, rot0=TAU_ / 24), g); place(g, *TREE_AT, 0, .15); prop('Planter', *TREE_AT, h=.15)
def bench_solid(name, gx, gz, yaw, h, w): g = frame(name, gr); solids(g, 'Seat_' + name, [((0, -.02, .23), (w, .46, .46)), ((0, .22, .65), (w, .1, .5))]); place(g, gx, gz, yaw, h); prop(name, gx, gz, yaw, h)
for bx, bz in ((SQ[0] - 6.4, SQ[1]), (SQ[0] + 6.6, SQ[1] + 2.4), (SQ[0] - 2.0, SQ[1] - 5.6)): bench_solid('SquareBench', bx, bz, yaw_to(SQ[0] - bx, SQ[1] - bz), .15, 1.7)
for lx, lz in ((PLAZA[0] + 1.6, PLAZA[2] + 1.6), (PLAZA[1] - 1.6, PLAZA[2] + 1.6), (PLAZA[0] + 1.6, PLAZA[3] - 1.6), (PLAZA[1] - 1.6, PLAZA[3] - 1.6)):   # inside the rounded corners
    g = frame('SquareLamp', gr); solids(g, 'PostSquareLamp', [((0, 0, .35), (.38, .38, .7)), ((0, 0, 1.75), (.18, .18, 3.5))]); place(g, lx, lz, 0, .15); prop('SquareLamp', lx, lz, 0, .15)
for label, gx in (('cocoa', 58.0), ('nuts', 70.0)):   # backs to the square's south edge, facing in
    g = frame('Stall_' + label, gr); solids(g, 'Stall', [((0, -.1, .53), (2.8, .85, 1.06))] + [((sx * 1.3, y, 1.25), (.12, .12, 2.5)) for sx in (-1, 1) for y in (-.5, 1.0)]); place(g, gx, PLAZA[3] - 1.6, yaw_to(0, -1), .15); prop('Stall_' + label, gx, PLAZA[3] - 1.6, yaw_to(0, -1), .15)
# the overlook, the dock and the ice hut: clay too (build_square.py waterside)
g = frame('Overlook', gr); cx, cz, r = DISCS['Overlook']; RP = [(cx + (r - .3) * math.cos(a), cz + (r - .3) * math.sin(a)) for a in (math.radians(140 + k * 9) for k in range(17))]
B_ = []
for p, q in zip(RP, RP[1:] + [None]):
    if q: W_ = math.hypot(q[0] - p[0], q[1] - p[1]); ang = math.atan2(-(q[1] - p[1]), q[0] - p[0]); B_.append((BL((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, .72), (W_ + .1, .16, 1.14), (0, 0, ang)))
    prop('OverlookRail', *p, ang, .15)
solids(g, 'OverlookRail', B_); prop('overlook_w', W_, 0)
bench_solid('OverlookBench', cx - 1.5, cz - 1.0, yaw_to(FALL_X - cx, -80 - cz), .15, 1.5)
SC_ = (cx - 3.0, cz - 3.0); g = frame('Scope', gr); solids(g, 'ScopePost', [((0, 0, .65), (.3, .3, 1.3))]); place(g, *SC_, yaw_to(FALL_X - SC_[0], -80 - SC_[1]), .15); prop('Scope', *SC_, yaw_to(FALL_X - SC_[0], -80 - SC_[1]), .15)
g = frame('Dock', gr); DK = (58.0, 19.9)   # out from the north shore, south over the ice: 2.2 x 9.6 m
solids(g, 'DockBoards', [((0, -4.86, 0), (2.2, 9.6, .24)), ((.95, -8.6, .9), (.16, .16, 2.0)), ((-.72, -6.5, .28), (.5, .5, .35))] + [((sx * 1.06, -.3 - k * 2.2, .3), (.2, .2, .7)) for sx in (-1, 1) for k in range(5) if not (sx > 0 and k == 4)])
place(g, *DK, 0, .12); prop('Dock', *DK, h=.12)
for _ in range(4): rt.uniform(-.5, .5)   # the old dock's snow drew these: everything placed after keeps its looks
bench_solid('DockBench', 58.0, 28.0, 0.0, .24, 1.5)
g = frame('IceHut', gr); solids(g, 'HutBody', [((0, .7, .95), (1.66, 1.46, 1.9)), ((.77, -1.0, .17), (.34, .34, .34))]); place(g, 63.5, 34.5, yaw_to(-1, -1), ICE_Y); prop('IceHut', 63.5, 34.5, yaw_to(-1, -1), ICE_Y)

# ---------------------------------------------------------------- the buildings (outsides only)
bd = item('Town_buildings', 0)
WLIT, WDARK = SHOP_COMMON['WGLASS'], mat('WinDark', 0x26303A, .15)
AMBER = glow('ChapelGlass', 0xE8B060, 1.8, .2)
FOOT = []   # (key, centre, half sizes, axes) for the overlap check
def snap(rx, rz, setback, roads=None):
    """The front-wall middle for a building near (rx, rz): on the nearest road's side that point is on, `setback`
    metres back from the sidewalk, and the way it faces (toward the road)."""
    best = None
    for r in roads or ALLR0:   # the old town's streets, so a new one near an old building can't turn it round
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
from town_houses import HOUSES
FND, OV = .35, .35
# A home (docs/superpowers/specs/2026-12-19-town-homes-design.md): the ground floor's front room is hollow, behind clear
# panes and a door on its own hinge. Its size is godot/data/town_homes.gd's too.
HOME_RD, HOME_RH, HOME_T = 3.6, 2.65, .15   # the room's depth, height, wall thickness
HOME_DW = 1.05   # the front door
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
    WALL, FLOOR, CEIL, DARK = (mat('HomeWall', 0xD8B98C, .9), mat('HomeFloor', 0x86592F, .7), mat('HomeCeil', 0xE9DCC2, .9),
                                      mat('HomeHall', 0x3A2A1E, .9))   # seen from far off only: up close build_homes_inside.py's clay is over them
    S, I, F, C, K = (Mesher() for _ in range(5))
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
    slab(C, -w / 2 + T, w / 2 - T, T, RD, top - .012, top)
    for M_, m_, n_ in ((S, SID, 'Core'), (I, WALL, 'HomeWalls'), (F, FLOOR, 'HomeBoards'), (C, CEIL, 'HomeTop'), (K, DARK, 'HomeHallway')):
        M_.out(n_, m_, g)

def home_doors(g, DW, GL, AX):
    """The front door's hinge with its pane and the inner door's, at their left edges: town.gd and
    town_home.gd hang the clay leaves on them (after the house's mesh is joined, so they stay their own)."""
    hinge = empty('HomeDoor', (-DW / 2, .05, FND), g)
    M = Mesher(); wb(M, 'x', 0, .002, FND + 1.65, .42, .02, .50); M.out('HomeLeafPane', GL, hinge)
    empty('HomeInner', (AX - .46, HOME_RD + .02, FND), g)

def bld(key, front, f, w, d, st=1, roof='side', siding=0x6E8B74, door=0x8E2A26, porch=False, kind=None, sh=2.8, pitch=36, seed=1, home=False, **_look):
    """A house, the mill or the boathouse: what is behind its clay (build_houses.py, clay_<key>.glb, on these measurements; its
    colours, trim, roof, porch and yard are there): the walls' solid body, the panes, a home's front room and its doors."""
    if kind == 'diner': return diner_bld(key, front, f, w, d, seed)
    if kind == 'cafe': return cafe_bld(key, front, f, w, d, seed)
    if kind == 'bakery': return bakery_bld(key, front, f, w, d, seed)
    if kind == 'grocery': return grocery_bld(key, front, f, w, d, seed)
    if kind == 'library': return library_bld(key, front, f, w, d, seed)
    if kind == 'icecream': return icecream_bld(key, front, f, w, d, seed)
    if kind == 'townhall': return townhall_bld(key, front, f, w, d, seed)
    if kind == 'arcade': return arcade_bld(key, front, f, w, d, seed)
    if kind == 'church': return church_bld(key, front, f, w, d, seed)
    if kind == 'lot': return lot_bld(key, front, f, w, d, st, roof, seed)
    if kind == 'clothing': return clothing_bld(key, front, f, w, d, seed)
    look = HOUSES[key]; assert (look.w, look.d, look.st, look.roof, look.pitch, look.side, look.door, look.porch) == (w, d, st, roof, pitch, siding, door, porch), key + ': town_houses.py is out of step'
    r_ = _r.Random(seed)
    g = frame('Bld_' + key, bd)
    SID = mat('Sid%06X' % siding, siding, .8); H = FND + st * sh
    GL, GD, CG, BG = (Mesher() for _ in range(4))
    front_holes = []
    def window(axis, a_, wall, out, zb, ww, wh, glass=None):   # panes: clear into the front room, dark, a bedroom's (town_home.gd lights those), or lit
        wb(glass or (GD if home or r_.random() < .28 else GL), axis, a_, wall + out * .015, zb + wh / 2, ww, .04, wh)
        if axis == 'x': front_holes.append((a_ - ww / 2 - .01, a_ + ww / 2 + .01, zb - .01, zb + wh + .01))
    for k in range(st):
        zb = FND + k * sh + .85
        if k == 0 and home:   # wide clear panes into the front room
            wx_ = min(2.4, w / 2 - 1.15)   # town_home.gd hangs the curtains by the same rule
            for wx in (-wx_, wx_): window('x', wx, 0, -1, zb, 1.5 if w >= 7.5 else 1.3, 1.3, CG)
        elif k > 0:
            for wx in np.linspace(-w / 2 + 1.2, w / 2 - 1.2, max(2, int(round((w - 1.2) / 2.3)))): window('x', wx, 0, -1, zb, .9, 1.3, BG if home else None)
        bed_ = home and st == 1   # one storey: the bedroom is behind the inner door, and a back side window is its
        for sx in (-1, 1):
            for wy in ((d - 1.3,) if bed_ else np.linspace(1.4, d - 1.4, max(1, int((d - 1.5) / 2.6)))): window('y', wy, sx * w / 2, sx, zb, .9, 1.3, BG if bed_ else None)
    RISE = (d if roof == 'side' else w) / 2 * math.tan(math.radians(pitch))   # the attic's panes; build_houses.py cuts the gables that have one
    if roof == 'front': window('x', 0, 0, -1, H + .25, .8, .9)
    else:
        for sx in look.gables: window('y', d / 2, sx * w / 2, sx, H + .15, .7, .8)
    if home:
        front_holes.append((-HOME_DW / 2 - .01, HOME_DW / 2 + .01, FND, FND + 2.15))
        home_shell(g, w, d, H, SID, front_holes)
    else: put(box('Core', (w, d, H + .8), (0, d / 2, (H - .8) / 2), SID), g)   # down past the ground: no gap on a slope
    for M_, m_, n_ in ((GL, WLIT, 'Glass'), (GD, WDARK, 'GlassDark'), (CG, mat('ClearGlass', 0xCFE3EA, .05), 'HomeGlass'), (BG, mat('BedDark', 0x26303A, .15), 'BedGlass')): M_.out(n_, m_, g)
    join_children(g, 'Bld_' + key + 'Mesh')
    if home: home_doors(g, HOME_DW, WLIT, home_ax(w))
    place(g, front[0], front[1], yaw_to(*f), .12)
    c = front - f * d / 2; LAYOUT['buildings'].append({'key': key, 'x': round(float(c[0]), 3), 'z': round(float(c[1]), 3), 'yaw': round(yaw_to(*f), 4),
                                                       'w': w, 'd': d, 'h': round(H + RISE, 2), **({'porch': 1.9 if porch else 0.0} if home else {})})
    FOOT.append((key, c, (w / 2, d / 2), (np.array([f[1], -f[0]]), np.array(f))))
    return g


# ---------------------------------------------------------------- the new side of town: buildings to come
def solid_bld(key, front, f, w, d, h):
    """What every building seen from outside only has: its box to bump into (town.gd _solids) and its footprint."""
    c = front - f * d / 2; LAYOUT['buildings'].append({'key': key, 'x': round(float(c[0]), 3), 'z': round(float(c[1]), 3), 'yaw': round(yaw_to(*f), 4), 'w': w, 'd': d, 'h': round(h, 2)})
    FOOT.append((key, c, (w / 2, d / 2), (np.array([f[1], -f[0]]), np.array(f))))
_big = []   # PLACEHOLDER, cut once, a metre wide
def lot_bld(key, front, f, w, d, st, roof, seed):
    """A lot waiting for its building (LOTS_EAST): a plain house shape with PLACEHOLDER over its roof, read from the front and the back, and its
    number by the door. To put a real one there, take its row out of LOTS_EAST and give the spot to SPEC."""
    g = frame('Bld_' + key, bd); H = FND + st * 2.9; r_ = _r.Random(seed)
    WALL_, ROOF_, DARK_, BIG_ = mat('LotWall%d' % (seed % 3), (0xB9B4AA, 0xA8AEB2, 0xBFB3A0)[seed % 3], .9), mat('LotRoof', 0x5A5450, .9), mat('LotDark', 0x3A3D42, .5), glow('LotText', 0xFF8A3C, .7, .5)
    put(box('Core', (w, d, H + .8), (0, d / 2, (H - .8) / 2), WALL_), g)
    D_ = Mesher(); D_.box((0, -.02, FND + 1.05), (1.05, .06, 2.1)); D_.box((0, -.45, FND / 2), (1.7, .9, FND))
    for k in range(st):
        for wx in (-w * .32, w * .32): D_.box((wx, -.02, FND + k * 2.9 + 1.6), (1.2, .06, 1.2))
    D_.out('LotDoor', DARK_, g)
    if roof == 'flat':
        R_, S_ = Mesher(), Mesher(); R_.box((0, d / 2, H + .2), (w + .3, d + .3, .5)); S_.box((0, d / 2, H + .5), (w - .1, d - .1, .16)); R_.out('LotTop', ROOF_, g); S_.out('LotSnow', SNOW, g); top, ty = H + .55, .5
    else:
        along, across = (w, d) if roof == 'side' else (d, w); hs, rise = across / 2 + OV, (across / 2 + OV) * math.tan(math.radians(36)); z0 = H - OV * math.tan(math.radians(36))
        P_ = (lambda a, b, z: (a, d / 2 + b, z)) if roof == 'side' else (lambda a, b, z: (b, d / 2 + a, z))   # a along the ridge, b across it
        put(poly('LotGable', [P_(a, b, z) for a in (-along / 2, along / 2) for b, z in ((-across / 2, H - .01), (across / 2, H - .01), (0, H + across / 2 * math.tan(math.radians(36))))], [(0, 1, 2), (3, 5, 4)], WALL_), g)
        for nm, m_, lo, hi, ov in (('LotTop', ROOF_, 0, .16, OV), ('LotSnow', SNOW, .16, .30, OV - .12)):
            v = [P_(a, b, z + t) for a in (-along / 2 - ov, along / 2 + ov) for t in (lo, hi) for b, z in ((-hs, z0), (0, z0 + rise), (hs, z0))]
            put(poly(nm, v, [(0, 1, 7, 6), (1, 2, 8, 7), (3, 9, 10, 4), (4, 10, 11, 5), (0, 6, 9, 3), (2, 5, 11, 8), (0, 3, 4, 1), (1, 4, 5, 2), (6, 7, 10, 9), (7, 8, 11, 10)], m_), g)
        top, ty = z0 + rise + .28, d / 2
    bpy.context.view_layer.update()
    for o in g.children:   # both-ways faces all turned outward
        if o.name.startswith(('LotTop', 'LotSnow', 'LotGable')): bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    if not _big:
        o = letters('Big', 'PLACEHOLDER', 'Bungee-Regular.ttf', 1.0, .02, (0, 0, 0), BIG_, g, width=1.0, res=1); _big.append(o.data.copy()); bpy.data.objects.remove(o)
    W_ = max(w * 1.05, 8.5); hh = W_ * max(v.co.z for v in _big[0].vertices)
    for t in (0, math.pi):
        me = _big[0].copy(); me.transform(Matrix.Translation((0, ty + (-.07 if t == 0 else .07), top + .35 + hh)) @ Matrix.Rotation(t, 4, 'Z') @ Matrix.Scale(W_, 4)); o = bpy.data.objects.new('Big', me); coll().objects.link(o); put(o, g)
    PO = Mesher(); PO.box((0, ty, top + .35 + hh), (W_ + .5, .08, 2 * hh + .45))   # the board between the two, or each shows through the other
    for sx in (-1, 1): PO.box((sx * w * .36, ty, top + .3), (.14, .10, 1.0))
    PO.out('LotPosts', DARK_, g)
    letters('LotNumber', 'LOT ' + str(int(key[3:])), 'Bungee-Regular.ttf', .4, .04, (0, -.06, FND + 2.45), BIG_, g, height=.32, res=1)
    join_children(g, 'Bld_' + key + 'Mesh'); place(g, front[0], front[1], yaw_to(*f), .12)
    solid_bld(key, front, f, w, d, top); return g

# ---------------------------------------------------------------- the diner: a stainless streamliner (Christian's reference)
def diner_inside(g, w, d, band, glassy, nodoor, vx, DOOR, DTOP, RC, BASE, WIN0, WIN1, H, CHR):
    """The diner's bare room: floor, walls and ceiling. What you see in it is clay on these measurements:
    build_diner_inside.py (clay_diner_in.glb), the furniture's colliders with it."""
    WALL, BLACK = mat('DinerWallIn', 0xF1E8D6, .7), mat('DinerFloorB', 0x4A443E, .8)
    def cyl(name, r, h, at, m, verts=12): return put(cone(name, r, r, h, at, m, verts=verts), g)
    FB = Mesher(); fz = BASE + .008   # boxes and corner discs like the ceiling: as one n-gon it came out with holes
    FB.box((0, d / 2, fz), (w - 2 * RC, d - .16, .004))
    for sx in (-1, 1): FB.box((sx * (w / 2 - RC / 2 - .04), d / 2, fz), (RC - .08, d - 2 * RC, .004))
    FB.out('DinerFloorBlack', BLACK, g)
    for sx in (-1, 1):
        for cy_ in (RC, d - RC): cyl('DinerFloorCorner', RC - .08, .004, (sx * (w / 2 - RC), cy_, fz), BLACK, verts=24)
    win = lambda x, y: glassy(x, y) and nodoor(x, y)
    band('DinerInWain', -.08, BASE, -.08, WIN0 - .12, WALL, keep=nodoor)
    band('DinerInLedge', -.08, WIN0, .005, WIN0, WALL, keep=win)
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
    J = Mesher()
    for sx in (-1, 1): J.box((vx + sx * DOOR, .025, (BASE + DTOP) / 2), (.03, .12, DTOP - BASE))
    J.box((vx, .025, DTOP), (2 * DOOR, .12, .03))
    J.out('DinerJambs', CHR, g)

def diner_bld(key, front, f, w, d, seed=1):
    """The Maple Diner's room, glass and colliders: a rounded dining car with a window band along the front and round the ends,
    and a vestibule with three steps. All you see of its outside is clay: build_diner.py (clay_diner.glb), on these
    measurements. The plain shapes here that it covers go in `DinerOutside-colonly`: collider only."""
    g = empty('DinerBody', (0, 0, 0)); r_ = _r.Random(seed)   # walk-in: its own model, Town_diner (shop_diner.tscn)
    STEEL, CHR = metal('DinerSteel', 0xB9BEC4, .3), metal('Chrome', 0xD8DCE0, .15, .95)
    CREAM, RED = mat('DinerCream', 0xEFE6D2, .55), mat('DinerRed', 0xB33A30, .55)
    TEAL = mat('DinerTeal', 0x2F8A86, .45)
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
    # the body behind the clay: steel, the window band (real glass), the roof; open where the doorway is
    band('DinerCore', -.02, -.4, -.02, BASE, STEEL, caps=True)
    band('DinerCoreLow', -.02, BASE, -.02, WIN0, STEEL, keep=nodoor)
    band('DinerCoreBack', -.02, WIN0, -.02, WIN1, STEEL, keep=lambda x, y: not glassy(x, y))
    band('DinerCoreHead', -.02, WIN1, -.02, DTOP, STEEL, keep=nodoor)
    band('DinerCoreTop', -.02, DTOP, -.02, H, STEEL)
    rp = outline(-.02, step=.1); put(poly('DinerRoof', [(x, y, H) for x, y in rp], [tuple(range(len(rp)))], STEEL), g)
    band('DinerBase', .04, -.4, .04, BASE, STEEL)
    band('DinerGlass', .005, WIN0, .005, WIN1, GLASS, keep=lambda x, y: glassy(x, y) and nodoor(x, y))
    band('DinerCanopyTop', -.02, FAS1 + .16, .55, FAS1 + .16, CREAM)
    band('DinerCanopyUnder', -.02, FAS1, .55, FAS1, CREAM)
    # the vestibule: a box out from the front with a doorway, a little canopy, three steps and rails
    VB = Mesher(); VT = FAS1 - .1   # hollow: a floor, two side walls, a front wall round the doorway, a roof
    VB.box((vx, -VD / 2, (BASE - .2) / 2), (VW, VD, BASE + .2))
    for sx in (-1, 1): VB.box((vx + sx * (VW / 2 - .03), -VD / 2, (VT - .2) / 2), (.06, VD, VT + .2))
    for sx in (-1, 1): VB.box((vx + sx * (VW / 2 + DOOR) / 2, -VD + .03, (VT - .2) / 2), (VW / 2 - DOOR, .06, VT + .2))
    VB.box((vx, -VD + .03, (DTOP + VT) / 2), (2 * DOOR, .06, VT - DTOP))
    VB.box((vx, -VD / 2, VT - .03), (VW, VD, .06))
    VB.out('VestBody', STEEL, g)
    put(box('VestCanopy', (VW + .8, VD + .6, .12), (vx, -VD / 2 - .25, FAS1 + .16), CREAM), g)
    ST = Mesher()
    for k in range(3): ST.box((vx, -VD - .2 - k * .32, BASE * (1 - k / 3) / 2), (1.5 + k * .1, .32 + k * .32 * 0, BASE * (1 - k / 3)))
    ST.out('VestSteps', STONE, g)
    R_ = Mesher()   # chrome handrails down both sides of the steps
    for sx in (-1, 1):
        x_ = vx + sx * .78
        for y_, z_ in ((-VD - .1, BASE + .9), (-VD - 1.0, BASE * .33 + .9)): R_.box((x_, y_, z_ - .45), (.04, .04, .9))
        L_ = math.hypot(.9, BASE * .67); R_.box((x_, -VD - .55, BASE * .67 + .9 - .02), (.04, L_ + .05, .04), rot=(math.atan2(BASE * .67, .9), 0, 0))
    R_.out('VestRails', CHR, g)
    diner_inside(g, w, d, band, glassy, nodoor, vx, DOOR, DTOP, RC, BASE, WIN0, WIN1, H, CHR)
    out_ = [o for o in g.children if o.name.split('.')[0] in ('DinerBase', 'DinerCanopyTop', 'DinerCanopyUnder', 'VestBody', 'VestCanopy', 'VestSteps', 'VestRails')]
    root = item('Town_diner', 230); g.location = (230, 0, 0); parent_keep(g, root)
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT')
    for o in out_: o.select_set(True); o.data.materials.clear()
    bpy.context.view_layer.objects.active = out_[0]; bpy.ops.object.join(); out_[0].name = out_[0].data.name = 'DinerOutside-colonly'; parent_keep(out_[0], root)
    print('DINER_TEXTURED', weather(g, 230.0, 'Diner'), 'materials')   # post_office.py's texture pass
    join_children(g, 'DinerMesh')
    empty('ShopLight', (230, 3.0, H - .5), root); empty('Shopkeeper', (230, 5.6, BASE), root)
    return g

# ---------------------------------------------------------------- the coffee shop: walk-in (Christian's references, 2026-12-09)
CAFE_X = 260   # its model's spot in the blend (Town_cafe, shop_cafe.tscn)
def cafe_bld(key, front, f, w, d, seed=1):
    """The coffee house's glass, ceiling and colliders: a false-front clapboard shop, 7 x 8 m, walk-in. All you see is clay:
    build_cafe.py (clay_cafe.glb) outside and build_cafe_inside.py (clay_cafe_in.glb) inside, on these measurements."""
    g = empty('CafeBody', (0, 0, 0))
    X2, T, FL = w / 2, .16, FND
    CH, RF, FH = FL + 3.0, FL + 3.4, FL + 4.4   # ceiling, flat roof, the false front's top
    LW = (-X2 + .45, -X2 + 1.55, FL + .8, FL + 2.45)       # the front's openings (x0, x1, z0, z1)
    DR = (-1.55, -.55, FL, FL + 2.15); TRAN = (DR[0], DR[1], FL + 2.22, FL + 2.45)
    RW = (-.15, X2 - .45, FL + .8, FL + 2.45)
    HOLES = [LW, (DR[0], DR[1], FL, TRAN[3]), RW]
    # what you bump into: walls open at the door and windows, floor, threshold, steps, roof
    W = Mesher()
    holed(W, 0, T, -X2, X2, -.4, FH, HOLES)
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RF - .4) / 2), (T, d, RF + .4))
    W.box((0, d - T / 2, (RF - .4) / 2), (w - 2 * T, T, RF + .4))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), .45, (RF + FH) / 2), (T, .9, FH - RF))   # the false front's returns
    W.box((0, d / 2, (FL - .43) / 2), (w - 2 * T, d - 2 * T, FL + .37)); W.box(((DR[0] + DR[1]) / 2, T / 2, FL - .01), (DR[1] - DR[0] + .1, T + .04, .04))
    W.box(((DR[0] + DR[1]) / 2, -.2, FL / 2), (DR[1] - DR[0] + .6, .4, FL))
    W.box(((DR[0] + DR[1]) / 2, -.55, FL / 4), (DR[1] - DR[0] + .9, .3, FL / 2))
    W.box((0, d / 2 + .2, RF + .09), (w + .1, d - .3, .18))
    W.out('CafeOutside-colonly', STONE, g)
    GL = Mesher()
    for x0, x1, z0, z1 in (LW, RW, TRAN): GL.box(((x0 + x1) / 2, T / 2, (z0 + z1) / 2), (x1 - x0, .02, z1 - z0))
    GL.out('CafeGlass', mat('ClearGlass', 0xCFE3EA, .05), g)   # shop.gd makes it see-through
    put(box('CafeCeiling', (w - 2 * T, d - 2 * T, .04), (0, d / 2, CH + .02), mat('CafeTin', 0xEFE6CF, .5)), g)   # `Ceiling` tells the game you are indoors
    root = item('Town_cafe', CAFE_X); g.location = (CAFE_X, 0, 0); parent_keep(g, root)
    empty('ShopLight', (CAFE_X, 3.0, CH - .5), root); empty('Shopkeeper', (CAFE_X, 5.75, FL), root)
    return g

# ---------------------------------------------------------------- the bakery: walk-in, like the coffee shop (Christian, 2026-12-10)
BAKE_X = 290   # its model's spot in the blend (Town_bakery, shop_bakery.tscn)
def bakery_bld(key, front, f, w, d, seed=1):
    """The bakery's glass, ceiling and colliders, walk-in, 7.5 x 7 m. All you see is clay: build_bakery.py (clay_bakery.glb) outside
    and build_bakery_inside.py (clay_bakery_in.glb) inside, on these measurements."""
    X2, FL = w / 2, FND
    BAY = (-X2 + .5, -.95, FL + .75, FL + 2.35); RW = (.95, X2 - .5, FL + .8, FL + 2.4)   # the bay window, the right window (x0, x1, z0, z1)
    DR = (-.55, .45, FL, FL + 2.15); TRAN = (-.55, .45, FL + 2.22, FL + 2.45)
    x0, x1, z0, z1 = BAY; BD, bx, bw, bz, bh = .55, (x0 + x1) / 2, x1 - x0, (z0 + z1) / 2, z1 - z0
    g = clay_shell('Bakery', BAKE_X, w, d, .16, FL, FL + 3.0, FL + 3.4, FL + 5.2, [RW], (DR[0], DR[1], FL, TRAN[3]), (0, 2.5, FL + 2.5), (-.6, 4.6, FL),
        solid=[((bx, -BD / 2, z0 / 2 - .1), (bw + .1, BD, z0 + .2)), ((bx, -BD / 2, z1 + .15), (bw + .2, BD + .1, .3))],
        glass=[((bx, -BD + .03, bz), (bw - .1, .02, bh - .06)), *[((bx + s * (bw / 2 - .03), -BD / 2, bz), (.02, BD - .06, bh - .06)) for s in (-1, 1)], (((DR[0] + DR[1]) / 2, .08, (TRAN[2] + TRAN[3]) / 2), (1.0, .02, .23))])
    return g

GRO_X = 320   # its model's spot in the blend (Town_grocery, shop_grocery.tscn)
def grocery_bld(key, front, f, w, d, seed=1):
    """The corner grocery's shell: walls open at two display windows, a transom and the door, the floor, the flat roof, the
    ceiling, real glass, and colliders for the steps and the awning. Everything you see on it is clay: build_grocery.py outside,
    build_grocery_inside.py inside, both on these measurements."""
    g = empty('GroBody', (0, 0, 0))
    SID, TRM = mat('GroSiding', 0xD8B76A, .8), mat('GroTrim', 0x3E6A48, .7)
    BEAD, GROUT, ROOFM = mat('GroBead', 0xEDE6D2, .7), mat('GroGrout', 0x7E786C, .9), mat('GroRoof', 0x3A3634, .85)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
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
    put(box('GroThreshold', (DR[1] - DR[0] + .1, T + .04, .04), ((DR[0] + DR[1]) / 2, T / 2, FL - .01), STONE2), g)
    ST = Mesher()
    ST.box(((DR[0] + DR[1]) / 2, -.2, FL / 2), (DR[1] - DR[0] + .7, .4, FL))
    ST.box(((DR[0] + DR[1]) / 2, -.55, FL / 4), (DR[1] - DR[0] + 1.0, .3, FL / 2))
    ST.out('GroSteps', STONE, g)
    put(box('GroRoof', (w - .1, d - .3, .18), (0, d / 2 + .1, RF + .09), ROOFM), g)
    GL = Mesher()   # real glass in the windows and the transom
    for x0, x1, z0, z1 in (LW, RW, TRAN): GL.box(((x0 + x1) / 2, T / 2, (z0 + z1) / 2), (x1 - x0, .02, z1 - z0))
    GL.out('GroGlass', GLASS, g)
    put(box('GroAwning', (w - .4, 1.0, .06), (0, -.45, FL + 2.75), TRM, rot=(math.radians(30), 0, 0)), g)
    put(box('GroCeiling', (2 * IX, IY1 - IY0, .04), (0, d / 2, CH + .02), BEAD), g)
    # ---- textures, then one mesh; what the clay covers out front is collider only
    root = item('Town_grocery', GRO_X); g.location = (GRO_X, 0, 0); parent_keep(g, root)
    out_ = [o for o in g.children if o.name.split('.')[0] in ('GroSteps', 'GroThreshold', 'GroAwning')]
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT')
    for o in out_: o.select_set(True); o.data.materials.clear()
    bpy.context.view_layer.objects.active = out_[0]; bpy.ops.object.join(); out_[0].name = out_[0].data.name = 'GroceryOutside-colonly'; parent_keep(out_[0], root)
    print('GROCERY_TEXTURED', weather(g, GRO_X, 'Gro'), 'materials')
    join_children(g, 'GroMesh')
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
    """The library's glass, ceiling, colliders and markers, walk-in, 12 x 9 m, a portico of four columns over three steps. All you see
    is clay: build_library.py (clay_library.glb) outside, build_library_inside.py (clay_library_in.glb) inside, on these measurements."""
    X2, T, FL = w / 2, .22, FND; Z0, Z1 = FL + .9, FL + 3.6
    return clay_shell('Library', LIB_X, w, d, T, FL, FL + 4.5, FL + 5.0, FL + 5.0, [(-5.1, -3.7, Z0, Z1), (3.7, 5.1, Z0, Z1)], (-.85, .85, FL, FL + 3.3), (0, 3.5, FL + 4.0), (0, 7.6, FL), steps=False,
        glass=[((sx * (X2 - T / 2), y, (Z0 + Z1) / 2), (.02, 1.3, Z1 - Z0)) for sx in (-1, 1) for y in (2.25, 6.05)] + [((0, T / 2, FL + 3.0), (1.7, .02, .6))],   # the side windows, the fanlight
        solid=[((.59, T / 2, FL + 1.3), (.52, .08, 2.6)),                                                    # the door's fixed right leaf, short of the middle (the keeper's radius is .3)
               ((0, -1.05, (FL - .4) / 2), (6.8, 2.1, FL + .4)), ((0, -1.05, FL + 4.2), (6.8, 2.1, 1.2))]     # the portico's deck and what the columns carry
            + [((0, -2.25 - k * .3, (FL * (2 - k) / 3 - .4) / 2), (6.2 - k * .3, .32, FL * (2 - k) / 3 + .4)) for k in range(3)]
            + [((x, -1.7, FL + 1.8), (.42, .42, 3.6)) for x in (-2.7, -.9, .9, 2.7)])

def townhall_bld(key, front, f, w, d, seed=1):
    """The town hall's colliders, window glass, ceiling and markers, walk-in, 14 x 11 m, a portico of six columns over wide steps.
    All you see is clay: build_townhall.py (clay_townhall.glb) outside, build_townhall_inside.py (clay_townhall_in.glb) inside."""
    X2, T, FL = w / 2, .3, .9; RZ, CH, PX, PD = FL + 7.5, FL + 3.75, 4.6, 2.8
    GW, GZ, GT = 1.0, FL + .7, FL + 3.1                          # the ground floor's real windows
    g = empty('HallBody', (0, 0, 0)); W, GL = Mesher(), Mesher()
    pane = lambda us: [(u - GW / 2, u + GW / 2, GZ, GT) for u in us]
    FW, SW = pane((-5.6, -3.28, 3.28, 5.6)), pane((2.0, 4.35, 6.7, 9.05))
    for a_, b_, c_, e_ in rects(-X2, X2, FL, RZ, FW + [(-.85, .85, FL, FL + 2.9)]): W.box(((a_ + b_) / 2, T / 2, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    W.box((0, d - T / 2, (FL + RZ) / 2), (w, T, RZ - FL)); W.box((0, d / 2, (FL - .4) / 2), (w + .16, d + .16, FL + .4)); W.box((0, d / 2, RZ + .1), (w + 1, d + 1, .2))
    for sx in (-1, 1):
        for a_, b_, c_, e_ in rects(T, d - T, FL, RZ, SW): W.box((sx * (X2 - T / 2), (a_ + b_) / 2, (c_ + e_) / 2), (T, b_ - a_, e_ - c_))
        for u0, u1, z0, z1 in SW: GL.box((sx * (X2 - T / 2), (u0 + u1) / 2, (z0 + z1) / 2), (.02, u1 - u0, z1 - z0))
        W.box((sx * (PX - .05), -PD - .8, (FL + .1) / 2), (.72, 2.12, FL + .9))                                   # the steps' cheek walls
    for u0, u1, z0, z1 in FW: GL.box(((u0 + u1) / 2, T / 2, (z0 + z1) / 2), (u1 - u0, .02, z1 - z0))
    W.box((.59, .06, FL + 1.45), (.52, .08, 2.9))                                                                 # the door's fixed right leaf, short of the middle so walking straight in fits (keeper radius .3)
    W.box((0, -PD / 2, (FL - .4) / 2), (2 * PX + .3, PD, FL + .4)); W.box((0, -PD / 2, FL + 7), (2 * PX + .3, PD, 1.0))   # the portico's deck and entablature
    for k in range(5): zt = FL * (5 - k) / 5; W.box((0, -PD - .18 - k * .36, (zt - .4) / 2), (2 * PX - .6, .38, zt + .4))
    for cx_ in (-4.1, -2.46, -.82, .82, 2.46, 4.1): W.box((cx_, .5 - PD, FL + .17), (.92, .92, .34)); W.cyl((cx_, .5 - PD, FL + 3.4), .34, 6.2, n=10)
    W.cyl((X2 + 2.0, -2.4, 4.25), .06, 8.5, n=8); W.box((X2 + 2.0, -2.4, .15), (.6, .6, .3))                      # the flagpole
    W.out('TownHallOutside-colonly', STONE, g); GL.out('TownHallGlass', mat('ClearGlass', 0xCFE3EA, .05), g)     # ClearGlass: shop.gd makes it see-through
    put(box('HallCeiling', (w - 2 * T, d - 2 * T, .04), (0, d / 2, CH + .06), mat('ShopCeiling', 0xD9C9A8, .9)), g)
    root = item('Town_townhall', TH_X); g.location = (TH_X, 0, 0); parent_keep(g, root)
    return g
TH_X = 480   # the town hall's model's spot in the blend (Town_townhall, shop_townhall.tscn)
ICE_X = 440   # its model's spot in the blend (Town_icecream, shop_icecream.tscn)
def icecream_bld(key, front, f, w, d, seed=1):
    """The Scoop's glass, ceiling and colliders, walk-in, 10 x 9 m. All you see is clay: build_icecream.py (clay_icecream.glb) outside, its
    patio too, and build_icecream_inside.py (clay_icecream_in.glb) inside, on these measurements."""
    X2, FL = w / 2, FND
    WIN = [(-X2 + .5, -1.15, FL + .8, FL + 2.6), (1.15, X2 - .5, FL + .8, FL + 2.6)]
    return clay_shell('IceCream', ICE_X, w, d, .22, FL, FL + 3.4, FL + 3.9, FL + 4.4, WIN, (-.8, .8, FL, FL + 2.45), (0, 3.2, FL + 3.0), (0, 6.7, FL))

CLO_X = 660   # its model's spot in the blend (Town_clothing, shop_clothing.tscn)
def clothing_bld(key, front, f, w, d, seed=1):
    """Flannel & Fur's glass, ceiling and colliders, walk-in, 9 x 8 m. All you see is clay: build_clothing.py (clay_clothing.glb) outside, the show
    windows' stages too, and build_clothing_inside.py (clay_clothing_in.glb) inside, on these measurements."""
    WIN = [(-3.95, -1.10, .85, 2.95), (1.10, 3.95, .85, 2.95)]
    return clay_shell('Clothing', CLO_X, w, d, .22, .30, 3.55, 4.05, 5.0, WIN, (-.62, .62, .30, 2.62), (0, 3.2, 3.2), (1.9, 6.75, .30),
        solid=[((g * 2.6, .85, .72), (3.36, 1.26, .84)) for g in (-1, 1)])   # the stages behind the windows

exec(compile(open(os.path.join(HERE, 'arcade.py'), encoding='utf8').read(), os.path.join(HERE, 'arcade.py'), 'exec'))   # arcade_bld
exec(compile(open(os.path.join(HERE, 'church.py'), encoding='utf8').read(), os.path.join(HERE, 'church.py'), 'exec'))   # church_bld

# ---------------------------------------------------------------- where everything stands
def unit(vx, vz): n = math.hypot(vx, vz); return np.array([vx / n, vz / n])
CHURCH_AT = (np.array([101.0, -45.8]), np.array([0.0, 1.0]))   # the church's tower door, facing the chapel round at Church Lane's end
ARC_COURT = 6.5   # arcade.py CRT: the paved court out front to the road's edge (street z -3), counted in its footprint
def at(rx, rz, setback, roads=None): return snap(rx, rz, setback, roads)
ARC_AT = at(180.6, 33.6, ARC_COURT + .4, ALLR)   # the arcade's front wall: next door to the cinema, its court to the sidewalk (Kevin 2027-01-01: it stood alone on the road in; the firs there now are OLD_ARC)
SPEC = [   # key, kind, (front, facing), w, d, options
    ('cafe', 'cafe', at(-6, -9, 1.2), 7.0, 8.0, dict(st=1, sh=3.3, roof='front', siding=0x3F6E66, door=0x2E4A3E, wins=[(-2.1, .6, 1.9, 1.6), (2.1, .6, 1.9, 1.6)], sign=(3.2, FND + 3.12))),
    ('bakery', 'bakery', at(-14, -9, 1.2), 7.5, 7.0, dict(st=2, roof='side', siding=0xE9D9C0, trim=0xC77B8A, door=0xB86A7A, wins=[(2.2, .85, .9, 1.3)], dx=.4, sign=(3.4, FND + 2.95))),
    ('grocery', 'grocery', at(-9, 9, 1.2), 8.0, 8.0, dict()),   # on the street across from the coffee house, with parking (its lot on Main fit only 6.5 x 5.5)
    ('diner', 'diner', at(8, 9, 2.5), 12.0, 7.0, dict(st=1, sh=3.0, roof='flat', siding=0xEDE4D0, lap_on=False, door=0xB33A30, wins=[(-3.6, .85, 3.8, 1.25), (3.6, .85, 3.8, 1.25)])),
    ('library', 'library', at(88, -30, 2.4), 12.0, 9.0, dict()),
    ('icecream', 'icecream', at(91, 19, 3.6), 10.0, 9.0, dict()),   # walk-in (icecream_bld, Town_icecream, shop_icecream.tscn), the patio's tables in its setback   # walk-in (library_bld, Town_library, shop_library.tscn)
    ('townhall', 'townhall', (np.array([67.0, -38.2]), np.array([0.0, 1.0])), 14.0, 11.0, dict()),   # townhall_bld: set back so its portico steps stop at the sidewalk
    ('arcade', 'arcade', ARC_AT, 16.0, 12.0, dict()),   # arcade_bld: next door to the cinema
    ('church', 'church', CHURCH_AT, 11.0, 24.0, dict()),   # church_bld (church.py): the walk-in church, its tower's door on the chapel's round (Christian 2026-12-13)
    ('mill', 'mill', (np.array([40.4, -64.0]), unit(1, .15)), 7.0, 8.0, dict(st=2, roof='front', pitch=40, siding=0x6B4A32, door=0x5A3A26)),
    ('boathouse', 'boathouse', (np.array([67.8, 28.0]), np.array([-1.0, 0.0])), 6.5, 8.0, dict(st=1, sh=3.2, roof='front', pitch=40, siding=0x9A3A2E, door=0x7A2E26)),
]
LOTS = [(-8, -23.6), (-2, -33), (4, -40), (15, -48), (27, -49), (13, -23.2), (17, -34), (65, -48), (66, -58), (67, -67),
          (97, -15), (60, 1), (80, 10.5), (-8, 9), (24, 9), (46, 5)]
SIDINGS = [0x6E8B74, 0x4F6E8C, 0xB8573E, 0xD8C49A, 0x7A5C8C, 0x8C4A44, 0xE6E0D2, 0x5E7F8F, 0xC98E4E, 0x6F8F5E]
ROOFS = [0x3E2B23, 0x4A505A, 0x5A3A30, 0x3F4A3C]
DOORS = [0x8E2A26, 0x2E5A3E, 0x2E4A6E, 0xC9A23A, 0x5A3A26]
HOUSE_DROP = {0, 5, 7, 10, 11, 13}   # their lots went to Square Street, the town hall's new spot and the inn (indices kept: the rest keep their looks); 5 to the post office, pushed back by the street's parking lane; 13 to the grocery; 0 to the coffee house, pushed back by the wider street
for k, (hx, hz) in enumerate(LOTS):
    if k in HOUSE_DROP: continue
    hr = _r.Random(200 + k); w_, d_ = hr.choice((6.5, 7.0, 7.5, 8.0)), hr.choice((6.0, 6.5, 7.0))
    sid = SIDINGS[k % len(SIDINGS)]
    SPEC.append(('house%02d' % k, None, at(hx, hz, hr.uniform(1.6, 2.6)), w_, d_, dict(
        st=hr.choice((1, 2, 2)), roof=hr.choice(('side', 'side', 'front')), siding=sid, roofc=hr.choice(ROOFS), door=hr.choice(DOORS),
        home=True, porch=hr.random() < .45, shutters=hr.choice((None, 0x2E4A3E, 0x3E2B23, 0x8E2A26, 0xEFE3C8)) if sid != 0xE6E0D2 else 0x2E4A3E,
        pitch=hr.choice((34, 38, 42)), seed=300 + k)))
# the new side of town (Christian 2026-12-24): the clothing store, and a placeholder on every other lot: near (x, z), its setback, width, depth, storeys, roof
SPEC.append(('clothing', 'clothing', at(126, -5, 1.2, ALLR), 9.0, 8.0, dict()))
LOTS_EAST = [
    (108.1, -8.6, 2.6, 7.5, 6.5, 2, 'front'), (182.9, -14.7, 1.6, 9, 9, 1, 'flat'), (194.0, -22.1, 3.7, 7, 8, 2, 'front'),
    (109.4, -28.2, 4.3, 9, 6.5, 1, 'front'),
    (132.4, 33.0, 1.2, 9, 8, 1, 'flat'), (125.6, 46.3, 4.5, 7.5, 7, 1, 'front'), (116.7, 60.2, 3.0, 7.5, 7, 1, 'side'),
    (103.2, 67.5, 3.3, 7, 7, 1, 'side'), (73.0, 74.9, 3.0, 9, 8, 2, 'side'), (135.0, 67.3, 3.7, 7.5, 6.5, 2, 'side'), (102.8, 87.6, 4.3, 7, 8, 1, 'front'),
    (89.3, 89.4, 2.9, 7, 7, 2, 'front'), (77.0, 91.5, 2.8, 7, 7, 1, 'front'),
    (180.4, 31.6, 1.6, 10, 10, 2, 'side'), (162.9, 61.4, 4.6, 7, 6.5, 1, 'side'), (102.7, 26.7, 3.6, 7.5, 7, 2, 'side'), (117.2, 29.4, 4.0, 8, 7, 2, 'front'),
    (107.3, 8.1, 4.4, 7.5, 6.5, 1, 'front'), (142.5, -36.4, 3.1, 7, 6.5, 2, 'side'), (149.4, -52.6, 2.7, 7.5, 6.5, 2, 'side'),
    (164.0, -40.0, 3.1, 8, 7, 1, 'front'), (163.5, -26.5, 2.0, 7, 6.5, 1, 'side'), (123.8, -44.2, 2.8, 8, 7, 2, 'front'), (131.1, -62.2, 3.5, 9, 7, 1, 'side'),
    (169.1, -64.7, 2.9, 9, 6.5, 2, 'side'), (51.5, 90.9, 4.2, 7, 7, 2, 'front'), (34.9, 94.9, 3.8, 8, 6.5, 2, 'front'), (22.2, 94.9, 3.0, 9, 8, 1, 'side'),
    (7.9, 92.6, 2.7, 8, 7, 1, 'side'), (37.1, 78.8, 2.7, 8, 6.5, 2, 'front'), (63.7, 105.7, 3.2, 7, 7, 1, 'front'), (-7.2, 105.2, 4.5, 9, 8, 1, 'side'),
    (-6.7, 69.5, 3.9, 9, 6.5, 1, 'side'), (9.1, 62.4, 4.0, 7, 6.5, 2, 'front'), (23.6, 60.9, 3.4, 7, 6.5, 1, 'side'), (36.9, 61.0, 3.8, 8, 8, 2, 'front'),
    (49.9, 62.1, 4.0, 7, 8, 2, 'side'), (117.1, 99.3, 3.7, 7, 7, 1, 'side'), (132.6, 105.1, 2.8, 9, 7, 1, 'side'), (148.3, 106.6, 3.8, 9, 7, 1, 'side'),
    (164.4, 101.2, 3.2, 8, 6.5, 1, 'side'), (177.9, 91.2, 3.7, 8, 8, 2, 'front'), (185.3, 76.3, 3.4, 8, 8, 1, 'front'), (186.0, 59.4, 3.3, 9, 7, 2, 'front'),
    (123.4, 78.7, 4.5, 8, 8, 1, 'front'), (139.8, 89.1, 2.8, 7.5, 7, 1, 'side'), (153.8, 86.5, 3.3, 7.5, 8, 2, 'front'), (90.9, 54.9, 4.5, 8, 6.5, 1, 'front'),
]
LOT_KEYS = ['lot%02d' % (k + 1) for k in range(len(LOTS_EAST))]
LOT_TAKEN = {'lot14'}   # the arcade's (numbers kept: the rest keep their looks)
for k_, (lx_, lz_, sb_, w_, d_, st_, rf_) in zip(LOT_KEYS, LOTS_EAST):
    if k_ not in LOT_TAKEN: SPEC.append((k_, 'lot', at(lx_, lz_, sb_, ALLR), w_, d_, dict(st=st_, roof=rf_, seed=int(k_[3:]))))
for key, kind, (fr, fa), w_, d_, opt in SPEC:
    bld(key, np.array(fr, float), np.array(fa, float), w_, d_, kind=kind, **opt)
from east_shops import EAST   # the eight walk-in buildings of the new side (Town_cinema..Town_doctor, shop_cinema.tscn..): their shells here, their clay build_<key>.py
for e_ in EAST.values(): clay_shell(e_.name, e_.X, e_.w, e_.d, .22, e_.FL, e_.CH, e_.RF, e_.FH, e_.panes, e_.door, (0, e_.d / 2, e_.CH - .4), (0, e_.d - 2, e_.FL), solid=e_.solid, steps=e_.steps, gaps=e_.gaps)
# the shops and the inn keep their own models and scenes (town.gd moves them here); their footprints count too
SHOPS = {'Diner': (at(8, 9, 2.5), 12.0, 7.0), 'Cafe': (at(-6, -9, 1.2), 7.0, 8.0), 'Bakery': (at(-14, -9, 1.2), 7.5, 7.0), 'Post': (at(15.5, -9, 2.2), 7.0, 6.0), 'Grocery': (at(-9, 9, 1.2), 8.0, 8.0), 'Hardware': (at(23.55, -7, .8), 6.0, 5.0),
         'Records': ((np.array([RING_B[0] - 5.9, -19.6]), np.array([1.0, 0.0])), 6.0, 5.0), 'Inn': (at(89.5, -8, 3.8), 12.0, 9.0), 'Library': (at(88, -30, 2.4), 12.0, 9.0), 'IceCream': (at(91, 19, 3.6), 10.0, 9.0),
         'TownHall': ((np.array([67.0, -38.2]), np.array([0.0, 1.0])), 14.0, 11.0), 'Arcade': (ARC_AT, 16.0, 12.0), 'Church': (CHURCH_AT, 11.0, 24.0), 'Clothing': (at(126, -5, 1.2, ALLR), 9.0, 8.0),
         **{e_.name: (at(*e_.at, ALLR), e_.w, e_.d) for e_ in EAST.values()}}
PAD = {e_.name: e_.pad for e_ in EAST.values()}   # ground a building takes on its -x side: the parked 4x4, the pole sign
for k, ((fr, fa), w_, d_) in SHOPS.items():
    LAYOUT['place'][k] = {'x': round(float(fr[0]), 3), 'z': round(float(fr[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
    c = fr - fa * d_ / 2 + (np.array([fa[1], -fa[0]]) * .95 if k == 'Hardware' else 0); hd = d_ / 2
    if k == 'TownHall': c, hd = fr - fa * (d_ - 4.6) / 2, (d_ + 4.6) / 2   # its portico and steps stand 4.6 m out front
    if k == 'Arcade': c, hd = fr - fa * (d_ - ARC_COURT) / 2, (d_ + ARC_COURT) / 2   # and its court
    c = c - np.array([fa[1], -fa[0]]) * PAD.get(k, 0) / 2
    FOOT.append((k, c, (w_ / 2 + PAD.get(k, 0) / 2 + (1.0 if k in ('Hardware', 'Post') else 0), hd), (np.array([fa[1], -fa[0]]), np.array(fa))))
    if k == 'Inn':   # the for-sale sign in the inn's front yard, by the walk
        fs = fr + fa * 2.6 + np.array([fa[1], -fa[0]]) * 4.6
        LAYOUT['place']['ForSale'] = {'x': round(float(fs[0]), 3), 'z': round(float(fs[1]), 3), 'yaw': round(yaw_to(*fa), 4), 'y': .12}
# the gas station (gas_station.py, its own model and scene) on the road in, outside the town's box: its front wall on GAS_AT
LAYOUT['place']['Gas'] = {'x': GAS_AT[0], 'z': GAS_AT[1], 'yaw': 3.1416, 'y': .12}
# angled parking in front of the shops (Christian's reference): white 60 degree stall lines from the kerb, one row running
# past neighbours on the same side of the same road; paint only, so the road stays drivable
PARK = mat('ParkPaint', 0xE6E4DC, .7)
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
PL = Clay()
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
            d_ = -r.N[i] * side * math.sin(ANG) - r.T[i] * math.cos(ANG); wv = np.array([-d_[1], d_[0]])
            paint_strip(PL, [p0 + d_ * DEPTH / math.sin(ANG) * t for t in np.linspace(0, 1, 14)], [wv] * 14, .05)
from mathutils.bvhtree import BVHTree
_road = BVHTree.FromPolygons([BL(*q, AZ[k]) for k, q in pos.items()], [tuple(n[k] for k in p_) for n in [{k: i for i, k in enumerate(pos)}] for p_ in polys])
def road_mesh(px, pz):   # the asphalt's height as it is modelled (road_top between its points): paint lies on it, never through it
    return np.array([_road.ray_cast(Vector((a, -b, 9)), Vector((0, 0, -1)))[0].z for a, b in zip(px, pz)])
PL.out('ParkLines', PARK, gr, road_mesh)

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
def ribbon(M, r, s0, s1, lat, hw):
    """A painted strip along road r from s0 to s1, centred lat m to the right of the centreline, hw m either side of it."""
    a, b = min(s0, s1), max(s0, s1); q = [at_s(r, u) for u in np.linspace(a, b, max(2, int(math.ceil((b - a) / .35)) + 1))]
    paint_strip(M, [p + N * lat for p, _, N, _ in q], [N for _, _, N, _ in q], hw)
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
            (MAIN, 'end', RING, 'signal', True),
            (EMAIN, 'start', CHURCH, 'stop', False), (CEDAR, 'start', EMAIN, 'signal', True), (CRES, 'start', EMAIN, 'signal', True), (CRES, 'end', EMAIN, 'stop', False), (MILL, 'start', EMAIN, 'stop', False),
            (SHORE, 'end', CEDAR, 'stop', False), (CROSS, 'start', CEDAR, 'stop', False), (CROSS, 'end', MILL, 'stop', False), (MILL, 'end', CEDAR, 'stop', False), (QUARRY, 'start', CEDAR, 'stop', False),
            (QUARRY, 'end', MILL, 'stop', False), (LANE_S, 'start', CEDAR, 'stop', False), (CEDAR, 'end', PINE, 'stop', False)]
LIT = []   # (road, arc length) where its own two approaches have their lights: a crossroads' two side roads share them
YP, WP = Clay(), Clay()   # yellow and white paint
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
            l0 = e * (.15 + k * .6)
            pA, T, N, i = at_s(r, st_); pB = at_s(r, st_ - e * .55)[0]
            WP.paver([pA + N * l0, pA + N * (l0 + e * .45), pB + N * (l0 + e * .225)], 0, None, PAINT_EDGE)
    else: ribbon(WP, r, st_, st_ - e * .4, e * lane / 2, lane / 2)
    if zebra:   # bars along the road, the width of it, between the stop line and the junction
        for k in range(int((2 * r.half - .6) / 1.0)):
            ribbon(WP, r, sm - e * .6, sm - e * 3.4, -r.half + .55 + k * 1.0 + .25, .25)
    SOLID[r.name].append((st_ - e * NO_PASS, st_)); BLANK[r.name].append((st_, r.S[-1] + 1) if e > 0 else (-1, st_))
    if ctl == 'signal':
        SIGNALS.append((*right_post(r, st_ - e * .5, e, .9), 0))
        # the square's two approaches round its corner: stop lines either side of Main's mouth, lights on their kerbs
        sc = R.S[int(pdist([r.P[-1] if e > 0 else r.P[0]], R.P)[1][0])]
        twice = any(q is R and abs(u - sc) < 3 for q, u in LIT); LIT.append((R, sc))
        for e2 in () if twice else (1, -1):
            s2 = sc - e2 * (r.half + NET_K + 2.0)
            ribbon(WP, R, s2, s2 - e2 * .4, e2 * (R.half - .3) / 2, (R.half - .3) / 2)
            SOLID[R.name].append((s2 - e2 * NO_PASS, s2)); BLANK[R.name].append(tuple(sorted((s2, sc))))
            SIGNALS.append((*right_post(R, s2 - e2 * .5, e2, .9), 1))
    else: SIGNS.append((ctl, *right_post(r, st_ - e * .3, e)))   # (kind, point, facing)
for nm, (a_, b_) in (('Main', MAIN.clip['bridge']), ('Maple', MAPLE.clip['bridge'])):   # no passing on the bridges
    SOLID[nm].append((a_ - 3.0, b_ + 3.0))
def inside(s, spans, m=0.0): return any(min(a_, b_) - m <= s <= max(a_, b_) + m for a_, b_ in spans)
for r in ROADS:
    if r in BULBS: continue   # a turnaround has no lines
    L_ = r.S[-1]; bl, so = BLANK[r.name], SOLID[r.name]
    t = 1.4 if r is MAIN else .8   # Main carries on the street's dashes (build_town.py: x -19.2 + 2.9 k)
    while t + 1.4 < L_ - (0 if r.closed else .5):
        if not inside(t, bl) and not inside(t + 1.4, bl) and not inside(t, so, .6) and not inside(t + 1.4, so, .6): ribbon(YP, r, t, t + 1.4, 0, .055)
        t += 2.9
    mg = []   # overlapping no-passing spans merged: each drawn alone crossed the other's lines (the bridge's and the junction's)
    for a_, b_ in sorted((min(a_, b_), max(a_, b_)) for a_, b_ in so):
        if mg and a_ <= mg[-1][1]: mg[-1][1] = max(mg[-1][1], b_)
        else: mg.append([a_, b_])
    for a_, b_ in mg:
        a_, b_ = max(a_, 0 if not r.closed else a_), min(b_, L_ if not r.closed else b_)
        cuts = [a_] + sorted(min(max(c, a_), b_) for q in bl for c in (min(q), max(q))) + [b_]   # cut where a blank (a junction box) falls inside
        for u0, u1 in zip(cuts, cuts[1:]):
            if u1 - u0 > .3 and not inside((u0 + u1) / 2, bl): [ribbon(YP, r, u0, u1, l, .05) for l in (-.1, .1)]
SIGNS.append(('speed', np.array([-13.5, float(st_ke(-13.5)) + .75]), np.array([-1.0, 0.0])))   # facing the cars coming down off the mountain, clear of the welcome sign (x -19.6..-17.2)
SIGNS.append(('speed', *right_post(MAIN, MAIN.S[-1] - 16, -1)))   # and for those leaving the square
for r, s_, e in ((EMAIN, 17, 1), (SHORE, 45, 1), (CEDAR, 47, 1), (CEDAR, 88, -1), (MILL, 24, 1), (QUARRY, 30, 1)): SIGNS.append(('speed', *right_post(r, s_, e)))   # the new side of town's
for r, s_ in ((EMAIN, EMAIN.S[-1] - 24), (LANE_S, 9)): SIGNS.append(('deadend', *right_post(r, s_, 1)))   # the two that go nowhere
YP.out('DashCentre', DASH, gr, road_mesh); WP.out('DashStopLines', PARK, gr, road_mesh)
# the signs: modelled plates on galvanised posts, snow on their tops; each built facing -Y, then turned to face its drivers
for kind, p, F in SIGNS:   # clay (build_square.py square); here is the post you bump into
    g = frame('Sign_' + kind, gr); solids(g, 'SignPost', [((0, .045, 1.25), (.08, .08, 2.6))]); place(g, p[0], p[1], math.atan2(F[0], F[1]), .14); prop('Sign_' + kind, p[0], p[1], math.atan2(F[0], F[1]), .14)
LAYOUT['signals'] = [{'x': round(float(p[0]), 3), 'z': round(float(p[1]), 3), 'yaw': round(math.atan2(F[0], F[1]), 4), 'group': g_} for p, F, g_ in SIGNALS]
# and each one's fellow beyond its junction, turned the same way: the near one stands level with the stop line, over the roof of whoever is waiting at it
FAR_SIGNALS = ((58, -11.3), (46, -9.8), (51.5, -.8), (142.2, -17.2), (143.5, -7.6), (124.5, -9.0), (134.3, -7.2))
LAYOUT['signals'] += [{**s, 'x': x, 'z': z, 'far': True} for s, (x, z) in zip(LAYOUT['signals'], FAR_SIGNALS, strict=True)]
print('TOWN_MARKS', len(YP.F), 'yellow and', len(WP.F), 'white faces,', len(SIGNS), 'signs,', len(SIGNALS), 'traffic lights')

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
    if any(not (TB[0] + 1 < p[0] < TB[1] - 1 and TB[2] + 1 < p[1] < TB[3] - 1) for p in pts): BAD.append('%s outside the town' % k)
    for k2, c2, hs2, ax2 in FOOT[i + 1:]:
        if sat((c, (hs[0] + .4, hs[1] + .4), ax), (c2, hs2, ax2)): BAD.append('%s overlaps %s' % (k, k2))
print('TOWN_LAYOUT', len(FOOT), 'buildings;', ('problems: ' + '; '.join(BAD)) if BAD else 'no overlaps')

# ---------------------------------------------------------------- lamps, trees, the town's walls, and the layout file
SHOPWAYS = [(ARC_AT[0] + ARC_AT[1] * ARC_COURT, 7), (next(s_[2][0] for s_ in SPEC if s_[0] == 'clothing'), 5)] + [(SHOPS[e_.name][0][0], {'Cinema': 8, 'Fire': 7}.get(e_.name, 5)) for e_ in EAST.values()]   # their doors, and how far round them no lamp stands
def lamp(px, pz, fx, fz):   # lamp.tscn: its head and light reach toward local -Z, so -Z faces the road
    LAYOUT['lamps'].append({'x': round(float(px), 3), 'z': round(float(pz), 3), 'yaw': round(math.atan2(-fx, -fz), 4)})
for r in ROADS:
    side = 1
    for i in range(6, len(r.P) - 3, 15):
        pw = r.P[i] + r.N[i] * side * (r.half + 1.4)   # on a sidewalk, not where another road comes in
        p = r.P[i] + r.N[i] * side * (r.half + .6)
        cl = (r.closed and side == r.inner) or walk_ok(pw[0], pw[1]) <= 0 or net_sd(pw[0], pw[1]) < .3 or net_sd(p[0], p[1]) < .45   # not out on another road's asphalt
        cl = cl or any(math.hypot(p[0] - q_[0], p[1] - q_[1]) < m_ for q_, m_ in SHOPWAYS)   # nor before a new store's door
        if not cl:
            f = -r.N[i] * side; lamp(p[0], p[1], f[0], f[1])
        side = -side
for (lx, lz) in ((SQ[0] + 3.0, PLAZA[2] + .7), (PLAZA[0] + .7, SQ[1] - 3.0), (PLAZA[1] - .7, SQ[1] - 1.5), (SQ[0], PLAZA[3] - .7)):
    lamp(lx, lz, SQ[0] - lx, SQ[1] - lz)
for ang in (35.0, 215.0):   # the cul-de-sac: two lamps on its outer walk, facing in
    c_, s_ = math.cos(math.radians(ang)), math.sin(math.radians(ang)); rr_ = LOOP_R + LOOP.half + .6
    lamp(LOOP_C[0] + rr_ * c_, LOOP_C[1] + rr_ * s_, -c_, -s_)
LATE_FOOT = ('Arcade', 'Church', 'Clothing', *PAD, *LOT_KEYS)   # lots added after the forest was laid out (free_at skips them)
OLD_FOOT = [('chapel', np.array([101.0, -54.1]), (4.0, 6.5), (np.array([1.0, 0.0]), np.array([0.0, 1.0])))]   # the old chapel's lot: free_at still keeps off it, so the forest stays as it was
def free_at(px, pz, clear=2.0):
    if pdist([(px, pz)], RIVER)[0][0] < RW + 3.2 or lake_q(px, pz) < 1.35 or math.hypot(px - POOL[0], pz - POOL[1]) < POOL[2] + 2.5: return False
    if paved_sd(px, pz) < 2.0: return False
    if px < 21 and abs(pz) < 3.3 + SPK: return False
    for r in ALLR0:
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
    px, pz = mr_.uniform(TB0[0] + 5, TB0[1] - 5), mr_.uniform(max(TB0[2] + 5, -80), TB0[3] - 5)
    if px < -14 and abs(pz) < 18: continue   # the view up the street from the road stays clear, as for the pines
    near = min(float(pdist([(px, pz)], r.P)[0][0]) - r.half for r in ROADS0)
    if not 3.6 < near < 12.0 or not free_at(px, pz, 1.2): continue   # in town, by a road, clear of houses
    if any(math.hypot(px - t['x'], pz - t['z']) < 8.5 for t in LAYOUT['maples']): continue
    t_ = {'kind': 'Maple_%d' % mr_.choice((1, 2, 3)), 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3),
          's': round(mr_.uniform(.8, 1.0), 2), 'r': round(mr_.uniform(0, TAU_), 2), 'trunk': .3}
    if tree_clear(t_): LAYOUT['maples'].append(t_)
print('TOWN_MAPLES', len(LAYOUT['maples']))
tr_ = _r.Random(11)
for k in range(5200):
    px, pz = tr_.uniform(TB0[0] + .5, TB0[1] - .5), tr_.uniform(TB0[2] + .5, TB0[3] - .5)
    edge = min(px - TB0[0], TB0[1] - px, pz - TB0[2], TB0[3] - pz)
    on_ridge = pz < -82
    p_keep = .9 if edge < 7 else .5 if on_ridge else .55 if edge < 14 else .06
    if px < -14 and abs(pz) < 18: p_keep = 0   # keep the view up the street from the road clear
    if tr_.random() > p_keep or not free_at(px, pz, 1.6): continue
    if any(math.hypot(px - t['x'], pz - t['z']) < (3.4 if t['kind'] != 'young' else 2.2) for t in LAYOUT['trees']): continue
    if any(math.hypot(px - t['x'], pz - t['z']) < 4.0 for t in LAYOUT['maples']): continue   # under a maple's crown
    kind = 'young' if (edge > 14 and not on_ridge and tr_.random() < .7) else tr_.choice((1, 2, 3, 4))
    LAYOUT['trees'].append({'kind': kind, 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3),
                            's': round(tr_.uniform(.8, 1.25) if kind != 'young' else tr_.uniform(.75, 1.05), 2), 'r': round(tr_.uniform(0, TAU_), 2)})
# the new side of town's: firs thick behind the lots and along the edges, a few by the roads, maples in the yards
er_ = np.random.default_rng(1224); Q_ = np.stack([er_.uniform(TB[0] + .5, TB[1] - .5, 15000), er_.uniform(TB[2] + .5, TB[3] - .5, 15000)], 1)
Q_ = Q_[(Q_[:, 0] > TB0[1]) | (Q_[:, 1] > TB0[3])]; sd_ = net_sd(Q_[:, 0], Q_[:, 1]); edge_ = np.minimum.reduce([Q_[:, 0] - TB[0], TB[1] - Q_[:, 0], Q_[:, 1] - TB[2], TB[3] - Q_[:, 1]])
near_ = lambda px, pz, kinds, far: any(math.hypot(px - t['x'], pz - t['z']) < far for k_ in kinds for t in LAYOUT[k_])
for (px, pz), d_, e_, u_ in zip(Q_, sd_, edge_, er_.random(len(Q_))):
    if d_ < NET_WALK + 1.6 or foot_d(px, pz) < 2.4: continue
    if 3.6 < d_ < 11 and u_ < .10 and len(LAYOUT['maples']) < 64 and not near_(px, pz, ('maples',), 14) and not near_(px, pz, ('trees',), 4):
        LAYOUT['maples'].append({'kind': 'Maple_%d' % er_.integers(1, 4), 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3), 's': round(er_.uniform(.8, 1.0), 2), 'r': round(er_.uniform(0, TAU_), 2), 'trunk': .3})
    elif u_ < (.85 if e_ < 9 else .40 if d_ > 13 or pz < -80 else .10) and not near_(px, pz, ('trees',), 3.6) and not near_(px, pz, ('maples',), 4.2):
        young = e_ > 14 and d_ < 13 and er_.random() < .6
        LAYOUT['trees'].append({'kind': 'young' if young else int(er_.integers(1, 5)), 'x': round(px, 2), 'z': round(pz, 2), 'y': round(float(ground_h(px, pz)) - .05, 3), 's': round(er_.uniform(.75, 1.05) if young else er_.uniform(.85, 1.35), 2), 'r': round(er_.uniform(0, TAU_), 2)})
for key_ in ('trees', 'maples'):
    n0 = len(LAYOUT[key_]); LAYOUT[key_] = [t for t in LAYOUT[key_] if tree_clear(t)]
    print('TREE_CLEARANCE %s: dropped %d of %d' % (key_, n0 - len(LAYOUT[key_]), n0))
assert all(tree_clear(t) for k_ in ('trees', 'maples') for t in LAYOUT[k_])
# OLD_ARC: firs on the level lot across from the gas station, where the arcade stood until 2027-01-01 (build_road.py ARC_PAD still keeps the road's own trees off it)
oa_ = np.random.default_rng(101)
for px, pz in np.stack([oa_.uniform(-44, -21.5, 900), oa_.uniform(-24, -7.5, 900)], 1):
    if oa_.random() < (.25 if pz > -11 else .8) and not near_(px, pz, ('trees',), 3.3):
        young = pz > -11 or oa_.random() < .35
        LAYOUT['trees'].append({'kind': 'young' if young else int(oa_.integers(1, 5)), 'x': round(float(px), 2), 'z': round(float(pz), 2), 'y': round(float(ground_h(TB[0], pz)) - .05, 3), 's': round(float(oa_.uniform(.75, 1.05) if young else oa_.uniform(.85, 1.25)), 2), 'r': round(float(oa_.uniform(0, TAU_)), 2)})
# fallen maple leaves on the snow (Christian 2026-12-22): thick under each maple, the rest blown all through the town. x, y, z, turn, size, which leaf
def leaf_ok(px, pz): return TB[0] + 1 < px < TB[1] - 1 and TB[2] + 1 < pz < TB[3] - 1 and float(net_sd(px, pz)) > NET_WALK + .5 and float(paved_sd(px, pz)) > .7 and pdist([(px, pz)], RIVER)[0][0] > RW + 4.2 and lake_q(px, pz) > 1.6 and foot_d(px, pz) > .5 and not (px < 21 and abs(pz) < 7.5 + SPK) and math.hypot(px - POOL[0], pz - POOL[1]) > POOL[2] + 4
lr_ = _r.Random(77); LAYOUT['litter'] = []
def leaf(px, pz):
    if leaf_ok(px, pz): LAYOUT['litter'].append([round(px, 2), round(float(ground_h(px, pz)) + .012, 3), round(pz, 2), round(lr_.uniform(0, TAU_), 2), round(lr_.uniform(.2, .32), 3), lr_.choice((1, 2, 3))])
for t in LAYOUT['maples']:
    g_ = t['kind'] == 'Maple_grand'
    for k in range(320 if g_ else 75): a_, d_ = lr_.uniform(0, TAU_), (13.0 if g_ else 5.6) * lr_.random() ** .8 + .6; leaf(t['x'] + math.cos(a_) * d_, t['z'] + math.sin(a_) * d_)
for k in range(5200): leaf(lr_.uniform(TB[0], TB[1]), lr_.uniform(max(TB[2], -78), TB[3]))
print('TOWN_LITTER', len(LAYOUT['litter']))
# invisible walls round the town (the terrain past its edge has no collider), open where the road comes in
for (cx_, cz_, sx_, sz_) in ((TB[0] - .5, (TB[2] - 7) / 2, 1, (-7 - TB[2])), (TB[0] - .5, (TB[3] + 15) / 2, 1, TB[3] - 15),
                             (TB[1] + .5, (TB[2] + TB[3]) / 2, 1, TB[3] - TB[2]), ((TB[0] + TB[1]) / 2, TB[2] - .5, TB[1] - TB[0], 1),
                             ((TB[0] + TB[1]) / 2, TB[3] + .5, TB[1] - TB[0], 1)):
    LAYOUT['walls'].append({'x': cx_, 'z': cz_, 'sx': sx_, 'sz': sz_, 'h': 24.0})
# what fills the yards and the empty corners (build_yards.py sculpts them): name -> [(x, z, yaw in degrees)], a fence or a wall in lengths
YARDS = {
    'fort': [(1.5, -58.5, 20)],
    'snowkids': [(4.9, -61, 10), (92.4, 1.8, -150)],
    'picnic': [(9, -57.5, 12), (2.6, -65, 80), (79.4, -53.2, 60), (16.6, 15.6, 90), (96.6, 28.6, 20)],
    'swings': [(13.5, -61.5, 8)],
    'slide': [(18.5, -64, 0)],
    'seesaw': [(22.5, -62, -20)],
    'firering': [(17, -70, 0)],
    'garden': [(6.4, -74, 0), (24.7, -21, 90)],
    'scarecrow': [(9.3, -74, 10)],
    'clothesline': [(24.2, -55.9, 10), (76, -69.2, 15)],
    'woodpile': [(31.8, -57.4, -60), (17, 19.6, 180), (-14.5, -22.4, 180)],
    'cart': [(29, -64, -70)],
    'boulders': [(28.5, -72.5, 0), (19, -79.5, 60), (-3.6, -61, 30), (84.5, -70, 0), (39.9, -14, 0), (97.4, -13.2, 0), (-7, -52.5, 0), (44, 38.6, 0)],
    'doghouse': [(28.4, -56.4, 150)],
    'rail': [(x_, z_, 0) for x_ in (4.8, 7.1, 9.4) for z_ in (-76.3, -71.7) if (x_, z_) != (7.1, -71.7)] + [(x_, z_, 90) for x_ in (3.65, 10.55) for z_ in (-75.15, -72.85)],   # round the vegetable patch, a way in on the near side
    'firsign': [(93.2, -46.8, 30)],
    'fir': [(85.8, -60.0, 0), (86.5, -57.7, 40), (85.8, -55.4, 80), (86.5, -53.1, 120), (88.0, -60.0, 70), (88.7, -57.7, 110), (88.0, -55.4, 150), (88.7, -53.1, 190), (90.2, -60.0, 140), (90.9, -57.7, 180), (90.2, -55.4, 220), (90.9, -53.1, 260)],
    'sleigh': [(79.6, -46.4, 20), (88, 2.6, -160)],
    'well': [(91.6, -42.6, 20)],
    'drystone': [(88.4 + u_, -56.6 + v_, 0) for u_ in (-3.6, -1.2, 1.2, 3.6) for v_ in (-4.66, 4.66) if (u_, v_) != (1.2, 4.66)] + [(88.4 + u_, -56.6 + v_, 90) for u_ in (-4.66, 4.66) for v_ in (-3.6, -1.2, 1.2, 3.6)],   # round the fir lot, a way in on the church's side
    'moose': [(57.2, -40.2, -90)],
    'notice': [(57.4, -45.2, -90)],
    'bushes': [(57.6, -35.6, -80), (24.6, -12.7, 0), (100.5, -13.4, 40), (-6.2, -22.6, 180), (-15.6, 22, 0)],
    'bikes': [(43.2, -24.2, 90)],
    'snowman': [(52.6, 3.4, 170), (23.5, 19, 150), (-4, 14, 0)],
    'birdtable': [(26.8, 18, 200), (84.6, 1.9, 20), (-2.6, -43.0, 60), (81.8, -41, 0)],
    'rowboat': [(40.4, 29.6, 80), (69.6, 33.6, 10)],
    'chopping': [(19.6, 20.2, 0), (-9.8, -34.6, 0)],
}
# The houses' picket fences, closed all the way round (Christian, 2026-12-23: "actually be enclosed and work like fences"). In the house's own
# metres (right along its front wall, out from it): where a run starts, then its sides as pickets counted Left, Right, Back, Forward, a post at
# every turn. A run ends at the gate or against the house. (hinge x, leaf's way) for each gate leaf; the letter box stands inside, by the front.
PICKET = .225; run_len = lambda n: n * PICKET + .1   # post to post
DOUBLE = [(-.9625, 'L'), (.9625, 'R')]               # two leaves folded back along the fence, the steps between them
HOUSE_YARDS = {
    'house01': ([(-.9625, 1.85, 'L16 B54 R40 F54 L15')], DOUBLE, (-2.1, 1.49)),
    'house02': ([(2.3625, .95, ''), (3.6125, .95, 'R8 B49 L43 F15')], [(2.3625, 'B')], (5.0, .59)),
    'house03': ([(-.9625, 1.9, 'L16 B50 R41 F50 L16')], DOUBLE, (-2.1, 1.54)),
    'house04': ([(-.9625, 2.4, 'L16 B52 R41 F52 L16')], DOUBLE, (-2.1, 2.04)),
    'house06': ([(-.9625, 1.2, 'L16 B37 R39 F37 L14')], DOUBLE, (-2.05, .84)),
    'house08': ([(-.9625, 1.9, 'L15 B54 R40 F54 L16')], DOUBLE, (-2.1, 1.54)),
    'house09': ([(-2.3625, .95, ''), (-3.6125, .95, 'L4 B38 R36 F8')], [(-2.3625, 'B')], (-4.2, .59)),
    'house12': ([(-.9625, 1.9, 'L16 B46 R41 F46 L16')], DOUBLE, (-2.1, 1.54)),
    'house14': ([(-2.3625, 1.4, ''), (-3.6125, 1.4, 'L3 B46 R31 F10')], [(-2.3625, 'B')], (-4.02, .9)),
    'house15': ([(-.9625, 1.6, 'L16 B48 R24 F9'), (.9625, 1.6, 'R11 B8')], DOUBLE, (-2.1, 1.24)),
}
WAY = {'L': (-1, 0, -90), 'R': (1, 0, 90), 'B': (0, -1, 180), 'F': (0, 1, 0)}
FENCED = []   # every fence post and picket's place, for the checks
for i_, (key, (runs, leaves, box)) in enumerate(HOUSE_YARDS.items()):
    b_ = next(b for b in LAYOUT['buildings'] if b['key'] == key); a_ = b_['yaw']; w2, d_, porch_ = b_['w'] / 2, b_['d'], b_['porch']
    f_ = np.array([math.sin(a_), math.cos(a_)]); r_ = np.array([f_[1], -f_[0]]); o_ = np.array([b_['x'], b_['z']]) + f_ * d_ / 2
    W_ = lambda u, v: o_ + r_ * u + f_ * v
    def stand(name, u, v, turn, ends=((0, 0),)):   # on the lowest ground under it
        q = [W_(u + e, v + g) for e, g in ends]; hs = [float(ground_h(*p)) for p in q]
        assert max(hs) - min(hs) < .15, 'HOUSE_YARDS: %s: %s at %.2f, %.2f is on a slope' % (key, name, u, v)
        prop('Yard_' + name, *W_(u, v), a_ + math.radians(turn), min(hs) - .02); return q
    ends_, mine = [], []
    for u, v, sides in runs:
        ends_.append((u, v)); mine += stand('fencepost', u, v, 0)
        for s_ in sides.split():
            c_, n_ = s_[0], int(s_[1:]); du, dv, turn = WAY[c_]; at_ = .05
            out = {'L': 0, 'R': 180, 'B': -90, 'F': 90}[c_] + (180 if sides[0] == 'R' else 0)   # the pickets' faces outward: anticlockwise round the house, or clockwise
            left = n_
            while left:
                k_ = 9 if left >= 9 else 3 if left >= 3 else 1; m_ = at_ + k_ * PICKET / 2; h_ = k_ * PICKET / 2
                mine += stand({9: 'picket', 3: 'picket3', 1: 'picket1'}[k_], u + du * m_, v + dv * m_, out, [(du * e, dv * e) for e in np.linspace(-h_, h_, 5)])
                at_ += k_ * PICKET; left -= k_
            u, v = u + du * run_len(n_), v + dv * run_len(n_); mine += stand('fencepost', u, v, 0)
        if sides: ends_.append((u, v))
    for u, v in ends_:   # every run ends at the gate, the porch or the house: nothing left open
        wall = math.hypot(max(abs(u) - w2, 0), max(-d_ - v, v, 0)); gate = min((abs(abs(u) - g) for g in (.9625, 2.3625, 3.6125)), default=9) < .01 and abs(v - runs[0][1]) < .01
        assert wall < .36 or gate, 'HOUSE_YARDS: %s: the fence stops short at %.2f, %.2f' % (key, u, v)
    for u, c_ in leaves:   # open: folded back inside the fence, or back beside the porch
        v = runs[0][1]; g_ = 1 if c_ == 'R' else -1
        stand('gate', *((u + .10, v - .52) if c_ == 'B' and u < 0 else (u - .10, v - .52) if c_ == 'B' else (u + g_ * .50, v - .11)), 90 if c_ == 'B' else 0)
    stand('mailbox%d' % (i_ % 3), box[0], box[1], 0)
    M_ = np.array(mine)
    for o_key, c, hs, ax in FOOT:   # clear of its own house and porch, and of everyone else's
        q = M_ - c; assert (np.hypot(np.maximum(np.abs(q @ ax[0]) - hs[0], 0), np.maximum(np.abs(q @ ax[1]) - hs[1], 0)) > .11).all(), 'HOUSE_YARDS: %s runs into %s' % (key, o_key)
    if porch_: q = M_ - o_; assert not ((np.abs(q @ r_) < 2.28) & (q @ f_ > 0) & (q @ f_ < porch_ + .75)).any(), 'HOUSE_YARDS: %s runs through its porch' % key
    assert net_sd(M_[:, 0], M_[:, 1]).min() > NET_WALK and paved_sd(M_[:, 0], M_[:, 1]).min() > 0 and river_d(M_[:, 0], M_[:, 1]).min() > RW + 1.6, 'HOUSE_YARDS: %s is on a road, a walk or water' % key
    LAYOUT['trees'] = [t for t in LAYOUT['trees'] if np.hypot(M_[:, 0] - t['x'], M_[:, 1] - t['z']).min() > CROWN[t['kind']] * t['s'] + .1]   # no pine's boughs through a fence
    for t in LAYOUT['maples']: assert np.hypot(M_[:, 0] - t['x'], M_[:, 1] - t['z']).min() > .5, 'HOUSE_YARDS: %s runs through the maple at %s, %s' % (key, t['x'], t['z'])
    for k_, F_ in FENCED: assert np.hypot(M_[:, None, 0] - F_[None, :, 0], M_[:, None, 1] - F_[None, :, 1]).min() > .3, 'HOUSE_YARDS: %s runs into %s' % (key, k_)
    FENCED.append((key, M_))
for n_, at_ in YARDS.items():
    r_ = .15 if n_ in ('rail', 'drystone') else .5   # on a slope it stands on its lowest corner
    for x_, z_, a_ in at_:
        assert float(net_sd(x_, z_)) > NET_WALK and float(paved_sd(x_, z_)) > 0 and foot_d(x_, z_) > .3 and pdist([(x_, z_)], RIVER)[0][0] > RW + 1, 'YARDS: %s at %s, %s is on a road, a walk, water or a building' % (n_, x_, z_)
        for k_, F_ in FENCED: assert np.hypot(F_[:, 0] - x_, F_[:, 1] - z_).min() > (.75 if n_ in ('doghouse', 'chopping', 'snowman') else .4), 'YARDS: %s at %s, %s touches the fence of %s' % (n_, x_, z_, k_)
        prop('Yard_' + n_, x_, z_, math.radians(a_), min(float(ground_h(x_ + i_ * r_, z_ + j_ * r_)) for i_ in (-1, 0, 1) for j_ in (-1, 0, 1)) - .02)
LAYOUT['box'] = list(TB)
DATA = os.path.join(OUT, '..', '..', 'data')
if os.path.isdir(DATA):
    with open(os.path.join(DATA, 'town_layout.json'), 'w', encoding='utf8', newline='\n') as fh: json.dump(LAYOUT, fh, indent=1)
print('TOWN_LAYOUT trees', len(LAYOUT['trees']), 'lamps', len(LAYOUT['lamps']))
if '--map' in ARGS:   # a top-down render of the whole town, for checking the plan
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 2000
    cam = bpy.data.objects.new('MapCam', bpy.data.cameras.new('MapCam')); coll().objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 232; cam.data.clip_end = 500
    cam.location = BL(94, 12, 120); cam.rotation_euler = (0, 0, 0)
    def _ancestors(o):
        while o.parent: o = o.parent; yield o
    for o in bpy.data.objects:   # only the town (the street and shops are built round other x offsets)
        if o.type == 'MESH': o.hide_render = not any(p_ in (gr, bd, st) for p_ in [o] + list(_ancestors(o)))
    sc.render.filepath = ARGS[ARGS.index('--map') + 1]; bpy.ops.render.render(write_still=True)
