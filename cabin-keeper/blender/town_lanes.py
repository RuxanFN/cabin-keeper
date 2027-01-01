"""
The ways the other cars drive round Maplewood Falls (scripts/town_traffic.gd): lanes laid beside town_map.py's own street lines, so a
moved street moves them too. Plain Python (numpy; --map <png> needs Pillow); writes godot/data/town_lanes.json:

  python town_lanes.py [--map <png>]

A route is points every STEP m, the speed to pass each at (bends slowly, braking in time for the next), and its stops: a traffic light's
group, or a stop sign. Every route comes in at the street's west end (the mountain road's) and goes out there. The station's taxi (scripts/taxi.gd)
has two of its own, both from the turnaround at the end of East Main Street: `taxi`, straight out, and `tour`, the long way past the town's best, which is filmed.
"""
import json, math, os, sys, random as _r
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.join(HERE, '..', '..', 'godot')
src = open(os.path.join(HERE, 'town_map.py'), encoding='utf-8').read(); exec(src[:src.index('def plaza_sd')])   # the plan: roads and helpers
STEP, LANE = .5, 1.55   # m; m right of the middle

def lane(r, a, b, off=LANE):
    """Road r's right-hand lane from s = a to b (either way; a loop may run past its end)."""
    n = max(2, int(abs(b - a))); s = np.linspace(a, b, n); L = r.S[-1]; q = s % L if r.closed else np.clip(s, 0, L); e = 1 if b > a else -1
    f = lambda A: np.stack([np.interp(q, r.S, A[:, 0]), np.interp(q, r.S, A[:, 1])], 1)
    return f(r.P) + f(r.N) * (e * off)
def near(r, p): return r.S[int(np.argmin(np.hypot(*(r.P - np.array(p)).T)))]
def join(parts):
    """Lanes end to end, each gap a smooth turn that leaves and arrives along them."""
    out = [parts[0]]
    for b in parts[1:]:
        a = out[-1]; t0 = a[-1] - a[-2]; t1 = b[1] - b[0]; t0 /= np.hypot(*t0); t1 /= np.hypot(*t1); d = np.hypot(*(b[0] - a[-1])) * .42; u = np.linspace(0, 1, 16)[1:-1, None]
        out += [(1 - u) ** 3 * a[-1] + 3 * (1 - u) ** 2 * u * (a[-1] + t0 * d) + 3 * (1 - u) * u * u * (b[0] - t1 * d) + u ** 3 * b[0], b]
    return np.concatenate(out)
L = RING.S[-1]; sw = near(RING, SW_); nw = near(RING, NW_); lk = near(RING, (64, RING_B[3])); mE = MAIN.S[-1]; mpE = MAPLE.S[-1]
ccw = 1 if (RING.T[int(np.argmin(np.hypot(*(RING.P - np.array((64, RING_B[3]))).T)))][0] > 0) else -1   # which way along the ring runs east on its south side
def ring(a, b, way, off=LANE):   # the ring from a to b, going `way`
    d = (b - a) * way % L; return lane(RING, a, a + way * d, off)
IN, OUT = lane(STREET, 0, 40), lane(STREET, 40, 0); MIN, MOUT = lane(MAIN, 1, mE - 5, 1.35), lane(MAIN, mE - 7, 1)
LIN, LOUT = lane(LAKE, 7, LAKE.S[-1] - 6), lane(LAKE, LAKE.S[-1] - 6, 7); g = 7.5
top = near(LOOP, (LOOP_C[0], LOOP_C[1] - LOOP_R)); lw = 1 if LOOP.T[int(top / LOOP.S[-1] * (len(LOOP.P) - 1))][0] < 0 else -1   # round the island with it on the left: west first from the north
turn = lane(LOOP, top + lw * 5.5, top + lw * (LOOP.S[-1] - 5.5), .9)
west = near(STREET, (4.1, 0))
ch = near(RING, CHURCH.P[0]); cs = lambda r, p: float(near(r, p)); X = (138, -12)   # East Main meets Cedar Street and the Crescent
e0, eX, eM = cs(CHURCH, EMAIN.P[0]), cs(EMAIN, X), cs(EMAIN, MILL.P[0]); sh, mc = cs(CEDAR, SHORE.P[-1]), cs(CEDAR, MILL.P[-1]); shl = cs(LAKE, SHORE.P[0]); cS, mS, sS = CEDAR.S[-1], MILL.S[-1], SHORE.S[-1]
TO_EAST = [IN, MIN, ring(sw + ccw * 5, ch - ccw * 3.5, ccw), lane(CHURCH, 10, e0 - 6)]   # in, round the square and up Church Lane
HOME = [lane(LAKE, max(shl - 5.5, 5.5), 4.5), ring(lk - ccw * 5, sw + ccw * 5, -ccw), MOUT, OUT]
ROUTES = {
    'square': [IN, MIN, ring(sw + ccw * 5, sw - ccw * g, ccw), MOUT, OUT],
    'maple': [lane(STREET, 0, west - 7), lane(MAPLE, 6, mpE - 12, 1.2), ring(nw + ccw * 6, sw - ccw * g, ccw, 1.15), MOUT, OUT],
    'elpam': [IN, MIN, ring(sw + ccw * 5, nw - ccw * g, ccw), lane(MAPLE, mpE - 7, 6, 1.3), lane(STREET, west - 7, 0)],
    'lake': [IN, MIN, ring(sw + ccw * 5, lk - ccw * 5, ccw), LIN, turn, LOUT, ring(lk - ccw * 5, sw + ccw * 5, -ccw), MOUT, OUT],
    'east': [*TO_EAST, lane(EMAIN, 7, eX - 7), lane(CEDAR, 7, sh - 7), lane(SHORE, sS - 7, 5.5), *HOME],
    'mill': [*TO_EAST, lane(EMAIN, 7, eM - 7), lane(MILL, 7, mS - 6), lane(CEDAR, mc - 6, sh + 7), lane(SHORE, sS - 7, 5.5), *HOME],
}
(BX, BZ), BR = (191, -46), 5.6; eS = EMAIN.S[-1]   # the taxi stands on the turnaround's far side, by the station's steps, and goes round it the way everyone does
TAXI = [np.array([(BX + BR * math.cos(a), BZ - BR * math.sin(a)) for a in np.linspace(-1.25, math.pi, 27)]),   # from before where it stands, so all of it is on the round (taxi.gd WAITS)
    lane(EMAIN, eS - 9, 7), lane(CHURCH, e0 - 6, 6), ring(ch - ccw * 5, sw + ccw * 5, -ccw), MOUT, OUT]
TOUR = [TAXI[0], lane(EMAIN, eS - 9, eM + 7), lane(MILL, 7, near(MILL, CROSS.P[-1]) - 7), lane(CROSS, CROSS.S[-1] - 7, 7),   # past the pets' shop, the cinema and the burgers,
    lane(SHORE, sS - 7, 8.5), lane(LAKE, 6.5, 5.5, 1.0), ring(lk + ccw * 5, sw - ccw * g, ccw), MOUT, OUT]   # by the lake and right round the square
out = {}
for name, parts in {**ROUTES, 'taxi': TAXI, 'tour': TOUR}.items():
    P = join(parts); s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); keep = np.concatenate([[True], np.diff(s) > 1e-6]); P, s = P[keep], s[keep]
    S = np.arange(0, s[-1], STEP); P = np.stack([np.interp(S, s, P[:, 0]), np.interp(S, s, P[:, 1])], 1)
    for _ in range(6): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4   # the joins' last kinks
    T = np.gradient(P, axis=0); a = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); k = np.abs(np.gradient(a)) / STEP; k = np.convolve(k, np.ones(7) / 7, 'same')
    TOP, SIDE, BRAKE = (11.0, 2.4, 2.6) if name in ('taxi', 'tour') else (7.0, 1.3, 1.6)   # m/s; m/s2 sideways and braking (taxi.gd's own): its driver knows the way
    v = np.minimum(TOP, np.sqrt(SIDE / np.maximum(k, 1e-4))); v = np.maximum(v, 2.0)
    for i in range(len(v) - 2, -1, -1): v[i] = min(v[i], math.sqrt(v[i + 1] ** 2 + 2 * BRAKE * STEP))
    stops = []
    for sig in json.load(open(os.path.join(GODOT, 'data', 'town_layout.json'), encoding='utf-8'))['signals']:   # a light stands beside its own approach's lane, on the right
        if sig.get('far'): continue   # nobody stops there, it is only to be seen from the line
        d = np.hypot(P[:, 0] - sig['x'], P[:, 1] - sig['z'])
        for i in np.where((d < 3.4) & (d <= np.roll(d, 1)) & (d < np.roll(d, -1)))[0]:
            t = T[i] / np.hypot(*T[i]); q = np.array([sig['x'], sig['z']]) - P[i]
            if q @ np.array([-t[1], t[0]]) > 0 : stops.append({'i': int(i), 'light': sig['group']})
    for road, s0 in ((MAPLE, 6.5), (LAKE, 7.5), (SHORE, 7), (SHORE, sS - 7), (MILL, mS - 7), (CHURCH, 7), (EMAIN, 7)):   # the stop signs, at their side roads' ends
        i0 = int(np.argmin(abs(road.S - s0))); q = road.P[i0]; t = road.T[i0] * (1 if s0 > road.S[-1] / 2 else -1)
        d = np.hypot(P[:, 0] - q[0], P[:, 1] - q[1])
        for i in np.where((d < 2.2) & (d <= np.roll(d, 1)) & (d < np.roll(d, -1)))[0]:
            if T[i] @ t > 0: stops.append({'i': int(i), 'sign': 1})
    b_ = np.argsort(-k)[:1]; print('   tightest at', P[b_[0]].round(1), end=' ')
    out[name] = {'pts': np.round(P, 2).tolist(), 'v': np.round(v, 2).tolist(), 'stops': sorted(stops, key=lambda q: q['i'])}
    print(name, 'long', round(float(S[-1])), 'm, slowest', round(float(v.min()), 1), 'm/s, sharpest', round(float(1 / k.max()), 1), 'm', out[name]['stops'])
taxi = {k: out.pop(k) for k in ('taxi', 'tour')}
json.dump({'step': STEP, 'routes': out, 'taxi': taxi}, open(os.path.join(GODOT, 'data', 'town_lanes.json'), 'w'), separators=(',', ':'))
if '--map' in sys.argv:
    from PIL import Image, ImageDraw
    Z = 7; im = Image.new('RGB', (int(230 * Z), int(150 * Z)), (235, 240, 245)); D = ImageDraw.Draw(im); w = lambda p: ((p[0] + 22) * Z, (p[1] + 48) * Z)
    for r in ALLR:
        for p, t in zip(r.P, r.N): h = r.half; D.line([w(p - t * h), w(p + t * h)], fill=(120, 125, 135), width=int(Z * 1.2))
    for (n, r), c in zip({**out, **taxi}.items(), ('red', 'yellow', 'cyan', 'lime', 'orange', 'magenta', 'white', 'pink')):
        D.line([w(p) for p in r['pts']], fill=c, width=3)
        for st in r['stops']: x, y = w(r['pts'][st['i']]); D.ellipse([x - 7, y - 7, x + 7, y + 7], outline='white', width=3)
    im.save(sys.argv[sys.argv.index('--map') + 1])
