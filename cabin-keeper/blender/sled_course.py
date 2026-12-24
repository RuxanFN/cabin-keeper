"""
The sled run's line and the lie of its land: shared by build_sledcourse.py (the models) and, through sledcourse.json, by the game
(godot/scripts/sled_run.gd), so what you ride is exactly what was sculpted. Plain numpy, no bpy. Inn space: x east, z south, y up.
It runs down the south flank of the High Pass mountain, under the pass road's first pull-out, to a finish by the main road (s about 315).
data/sled_ground.csv is the road model's own ground there (mountain_road.glb, Road_terrain*), a metre a cell from (GX, GZ).
"""
import json, math, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
G = np.genfromtxt(os.path.join(HERE, 'data', 'sled_ground.csv'), delimiter=',')
GX, GZ = -150.0, 325.0
PTS = [(-89.5, 449.43), (-85.8, 439.82), (-79.13, 429.8), (-68.79, 424.31), (-61.13, 414.14), (-62.94, 401.27), (-58.53, 389.54), (-48.06, 385.04), (-38.17, 390.72), (-28.28, 396.4), (-19.08, 390.05), (-17.78, 377.75), (-22.28, 367.28), (-21.33, 356.04), (-21.66, 342.95)]
STEP, BACK, LEAD, RUNOUT, HALF = 0.25, 9.0, 4.0, 17.0, 2.6
TOP = 28.6
# the fall, as [share of the way, share of the drop]: a steep push off, a breather over the bridge, a plunge, a run to the road
FALL = [(0, 0), (.05, .035), (.15, .20), (.27, .37), (.36, .43), (.46, .58), (.58, .72), (.68, .79), (.80, .91), (.90, .975), (1, 1)]
CALM = [(51, 67), (128, 141)]   # under the bridge and in the hollow log the banks stay low
KICKS = [(.20, .62), (.625, .78), (.843, .55)]   # jumps: share of the way, m at the lip
RAMP = 4.5


def ground(x, z):
    a, b = np.clip(np.asarray(z, float) - GZ, 0, G.shape[0] - 1.001), np.clip(np.asarray(x, float) - GX, 0, G.shape[1] - 1.001)
    i, j = a.astype(int), b.astype(int); a, b = a - i, b - j
    return (G[i, j] * (1 - b) + G[i, j + 1] * b) * (1 - a) + (G[i + 1, j] * (1 - b) + G[i + 1, j + 1] * b) * a


def smooth(a, b, v): t = np.clip((np.asarray(v, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def pchip(pts, t):   # a smooth line through the points that never overshoots
    X, Y = np.array(pts, float).T; d = np.diff(Y) / np.diff(X); m = np.concatenate([[d[0]], np.where(d[1:] * d[:-1] > 0, 2 * d[1:] * d[:-1] / (d[1:] + d[:-1] + 1e-9), 0), [d[-1]]])
    i = np.clip(np.searchsorted(X, t, 'right') - 1, 0, len(X) - 2); h = X[i + 1] - X[i]; u = (t - X[i]) / h
    return (2 * u**3 - 3 * u**2 + 1) * Y[i] + (u**3 - 2 * u**2 + u) * h * m[i] + (3 * u**2 - 2 * u**3) * Y[i + 1] + (u**3 - u**2) * h * m[i + 1]


class Course:
    def __init__(s):
        P = np.array(PTS, float); out = []
        for i in range(len(P) - 1):
            q = lambda k: P[min(max(k, 0), len(P) - 1)]
            a, b = P[i] + (q(i + 1) - q(i - 1)) / 6, P[i + 1] - (q(i + 2) - q(i)) / 6
            for t in np.linspace(0, 1, 80, endpoint=False): out.append((1 - t)**3 * P[i] + 3 * (1 - t)**2 * t * a + 3 * (1 - t) * t * t * b + t**3 * P[i + 1])
        out = np.array(out + [P[-1]])
        for _ in range(420): out[1:-1] = (out[:-2] + 2 * out[1:-1] + out[2:]) / 4   # no kink where two curves meet
        L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(out, axis=0).T))]); s.len = L[-1]
        l = np.arange(-BACK, s.len, STEP); s.l = l; d0 = (out[8] - out[0]) / np.hypot(*(out[8] - out[0]))
        xy = np.stack([np.interp(np.maximum(l, 0), L, out[:, k]) + np.minimum(l, 0) * d0[k] for k in (0, 1)], 1)
        d = np.gradient(xy, axis=0); d /= np.hypot(*d.T)[:, None]; s.xy, s.d = xy, d; s.n = len(l)
        yaw = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); k = np.gradient(yaw, STEP)
        s.k = np.convolve(np.pad(k, 16, 'edge'), np.hanning(33) / np.hanning(33).sum(), 'valid')   # + turns right
        s.end = s.len - RUNOUT; t = np.clip((l - LEAD) / (s.end - LEAD), 0, 1); s.t = t
        gr = ground(*xy.T); s.ground = gr; foot = ground(*xy[-1]) + .10
        h = TOP + (foot - TOP) * pchip(FALL, t); h = np.maximum(h, gr + .12)
        for _ in range(40): h[1:-1] = (h[:-2] + 2 * h[1:-1] + h[2:]) / 4
        h = np.maximum.accumulate(h[::-1])[::-1]   # never uphill, whatever the ground does
        s.kicks = []
        for share, high in KICKS:
            lip = LEAD + share * (s.end - LEAD); u = l - lip; s.kicks.append(lip)
            h = h + high * np.where((u > -RAMP) & (u <= 0), np.clip(1 + u / RAMP, 0, 1)**1.7, 0) + high * np.where((u > 0) & (u < 2.2), 1 - smooth(0, 2.2, u), 0)
        s.h = h
        on = smooth(1, LEAD + 4, l) * (1 - smooth(s.len - 7, s.len - 1, l))   # the banks, [left, right]: the outside of a bend stands up like a wall
        on2 = 1.0
        for a, z in CALM: calm = 1 - smooth(a - 4, a, l) * (1 - smooth(z, z + 4, l)); on2 = on2 * calm
        s.bl = on * (.55 + 1.25 * on2 * smooth(.02, .085, s.k)); s.br = on * (.55 + 1.25 * on2 * smooth(.02, .085, -s.k))
        weave = 1.15 * np.sin((l - LEAD - 6) * 2 * math.pi / 46) * (1 - smooth(.03, .06, np.abs(s.k)))
        ice = (weave - np.sign(s.k) * 1.0 * smooth(.03, .08, np.abs(s.k))) * smooth(LEAD + 4, LEAD + 14, l) * (1 - smooth(s.end - 12, s.end, l))   # out on the bank in a bend
        s.ice = np.convolve(np.pad(ice, 20, 'edge'), np.hanning(41) / np.hanning(41).sum(), 'valid')

    def at(s, l, off=0.0):
        """(x, y, z) of the snow `off` m right of the middle, `l` m along."""
        f = lambda a: float(np.interp(l, s.l, a)); x, z, dx, dz = f(s.xy[:, 0]), f(s.xy[:, 1]), f(s.d[:, 0]), f(s.d[:, 1])
        return x - dz * off, f(s.h) + f(s.bl if off < 0 else s.br) * min(abs(off) / HALF, 1)**2.6, z + dx * off

    def dir(s, l): return float(np.interp(l, s.l, s.d[:, 0])), float(np.interp(l, s.l, s.d[:, 1]))

    def near(s, x, z):
        """For arrays of points: metres along of the nearest place on the run, and metres off it, right positive."""
        x, z = np.ravel(x), np.ravel(z); L, O = np.empty(len(x)), np.empty(len(x))
        for a in range(0, len(x), 4000):
            dx, dz = x[a:a + 4000, None] - s.xy[None, :, 0], z[a:a + 4000, None] - s.xy[None, :, 1]; i = np.argmin(dx**2 + dz**2, 1); r = np.arange(len(i))
            along = dx[r, i] * s.d[i, 0] + dz[r, i] * s.d[i, 1]; L[a:a + 4000] = s.l[i] + np.clip(along, -STEP, STEP)
            O[a:a + 4000] = np.sign(-dx[r, i] * s.d[i, 1] + dz[r, i] * s.d[i, 0]) * np.hypot(dx[r, i] - np.clip(along, -STEP, STEP) * s.d[i, 0], dz[r, i] - np.clip(along, -STEP, STEP) * s.d[i, 1])
        return L, O


if __name__ == '__main__':   # a look at the line: python sled_course.py out.png
    import sys
    from PIL import Image, ImageDraw
    c = Course(); print('length %.0f  timed %.0f  tightest bend %.1f m  kicks %s' % (c.len, c.end - LEAD, 1 / np.abs(c.k).max(), [round(k) for k in c.kicks]))
    im = Image.new('RGB', (1100, 1250), 'white'); d = ImageDraw.Draw(im); K = 8; X = lambda p: ((p[0] + 130) * K, (p[1] - 335) * K)
    for i in range(c.n - 1): d.line([X(c.xy[i]), X(c.xy[i + 1])], fill=(120, 150, 200), width=int(5.2 * K))
    for i in range(c.n - 1): r = np.array([-c.d[i][1], c.d[i][0]]); d.line([X(c.xy[i] + r * c.ice[i]), X(c.xy[i + 1] + r * c.ice[i + 1])], fill=(20, 60, 200), width=5)
    for i in range(0, c.n, 20): d.text(X(c.xy[i]), '%d' % c.l[i], fill='red')
    for i in range(c.n):
        x = 60 + i * 2.2; d.point((x, 1200 - (c.h[i] - 10) * 20), 'black'); d.point((x, 1200 - (c.ground[i] - 10) * 20), 'green')
        if i % 20 == 0: d.text((x, 1210), '%d' % c.l[i], fill='red')
    im.save(sys.argv[1])
