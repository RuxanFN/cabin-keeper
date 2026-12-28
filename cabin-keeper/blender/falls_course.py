"""
Where Maplewood Falls' water runs, in the road's own space (Godot x, z, height). The great falls stand on the sightline from Maple Lane to the peak
Christian picked, close enough to fill the sky over the town. One river leaves the pool for the spring behind the town's own falls (town_map.py), one
for the rim over the fishing village (build_road.py digs both beds; build_falls.py lays the water; build_village.py's cliff takes the second over).
"""
import math
import numpy as np
MX, MZ = 470.0, 643.0                    # the mountain's middle
BASE, POOL_Y, LEDGE, LIP, PEAK = 8.0, 30.0, 80.0, 146.0, 216.0
BASIN, BASIN_FLOOR = (80.0, 166.0), -19.0       # the fishing village's bowl (build_road.py)
V_ANG, V_LIP = 112.0, 13.2                       # the second falls: their bearing from the lake's middle, the height they go over the cliff
def polar(a, r): a = math.radians(a); return BASIN[0] + math.sin(a) * r, BASIN[1] + math.cos(a) * r
def _line(pts, step=2.0):
    p = np.array([pts[0]] + pts + [pts[-1]], float); out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, 41)[:-1]: out.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    P = np.array(out + [p[-1]]); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); t = np.append(np.arange(0, s[-1] - .5 * step, step), s[-1])
    return np.stack([np.interp(t, s, P[:, k]) for k in range(P.shape[1])], 1)
def _falling(P, y0, y1, k=1.0):   # the water's height along it: always downhill
    s = np.linspace(0, 1, len(P)) ** k; return np.column_stack([P, y0 + (y1 - y0) * s])
TOWN_SPRING = (188.0, 615.0, 15.15)      # town_map.py UP's head, in the world: (98 + 90, 565 + 50), the street's 10.4 + 4.75
TOWN_RUN = _falling(_line([(358, 640), (338, 634), (318, 640), (296, 634), (272, 622), (250, 626), (228, 620), (208, 614), (188, 615)]), POOL_Y, TOWN_SPRING[2], .9)
VILLAGE_RUN = _falling(_line([(364, 626), (350, 606), (338, 575), (320, 548), (308, 510), (286, 476), (280, 436), (262, 398), (258, 352), (240, 312), (232, 268), (210, 236), (203, 200), (194, 168), (176, 141), polar(V_ANG, 84), polar(V_ANG, 72.5)]), POOL_Y, V_LIP, .9)
V_POOL, V_POOL_Y = (61.0, 7.0), -16.35              # the pool under the cliff: how far out from the lake's middle, its radius, its height
VILLAGE_RIVER = _falling(_line([polar(V_ANG, 62), polar(V_ANG + 1.5, 53), polar(V_ANG - 1.5, 46), polar(V_ANG, 39), polar(V_ANG + 1.5, 32), polar(V_ANG - .5, 26.5), polar(V_ANG - 1, 22.5)], 1.0), V_POOL_Y, BASIN_FLOOR + .10, .85)
# the brook under the train's bridge (Kevin, 2026-12-28): from a spring at the foot of the eastern mountains, down the dip the land has there,
# between two piers near the bridge's middle, past the carrot farm, into the river to the village. Its heights lie just under the land's own.
SPRING_AT, SPRING_W, SPRING_Y = (476.0, 297.0), 4.6, 32.6
_B = _line([(476, 297), (458, 290), (436, 284), (412, 281), (388, 272), (362, 262), (341, 268.5), (322.5, 281), (306, 291), (290, 288.5), (272, 284), (254, 287), (243, 292), (237.4, 295.5)])
BRIDGE_RUN = np.column_stack([_B, np.interp(np.arange(len(_B)) / (len(_B) - 1), [0, .06, .2, .36, .5, .62, .72, .80, .90, 1], [32.6, 31.6, 29.3, 27.0, 25.2, 21.9, 20.2, 19.35, 18.95, 18.68])])
_m = int(np.argmin(np.abs(BRIDGE_RUN[:, 0] - 282))); _t = BRIDGE_RUN[_m + 1, :2] - BRIDGE_RUN[_m - 1, :2]; _t = _t / np.linalg.norm(_t)
FARM_N = np.array([_t[1], -_t[0]])   # the carrot farm (build_village.py farm) on the bank away from the train, its field and front to the brook: away from the water
FARM_FRONT, FARM_AT, FARM_Y = BRIDGE_RUN[_m, :2] + FARM_N * 14, BRIDGE_RUN[_m, :2] + FARM_N * 12, float(BRIDGE_RUN[_m, 2]) + .6   # the house's front wall; the middle of its level ground, and that ground's height
RUNS = [(TOWN_RUN, 2.5), (VILLAGE_RUN, 2.8), (BRIDGE_RUN, 2.0), (VILLAGE_RIVER, 2.0)]   # half widths at the waterline
WILD = RUNS[:3]   # those with banks and rocks of build_road.py's
def run_near(x, z):
    """(distance from the nearest wild river's middle, its water's height there, its half width)"""
    best = (1e9, 0.0, 1.0)
    for P, w in RUNS:
        d2 = (P[:, 0] - x) ** 2 + (P[:, 1] - z) ** 2; i = int(np.argmin(d2)); d = math.sqrt(d2[i])
        if d < best[0]: best = (d, float(P[i, 2]), w)
    return best
