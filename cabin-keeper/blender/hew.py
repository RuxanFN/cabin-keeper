"""
Hews stone out of a height map, as a sculptor's trim brush does: flat cuts with sharp straight rims (Kevin, 2027-01-01: the fishing village's rocks were soft
lumps). Used for the wall (build_village_cliffs.py), the bowl (build_village_bowl.py) and the stone's close surface (build_cliff_rock.py). Only numpy.
"""
import numpy as np
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(H, size, cell, wrap=False):   # a soft copy, `size` metres wide
    p = 0 if wrap else int(size * 2 / cell) + 1; A = np.pad(H, p, 'edge') if p else H; f = [np.fft.fftfreq(n, cell) for n in A.shape]
    B = np.fft.irfft2(np.fft.rfft2(A) * np.exp(-((f[0][:, None] ** 2 + np.abs(f[1][None, :A.shape[1] // 2 + 1]) ** 2) * (size * 2) ** 2)), A.shape); return B[p:-p, p:-p] if p else B
def band(shape, cell, size, rng, sx=1, sy=1, wide=.45):   # noise about `size` metres big, wrapping; about -1 to 1
    fy, fx = np.meshgrid(*(np.fft.fftfreq(n, cell) for n in shape), indexing='ij'); w = np.exp(-(np.log(np.maximum(np.hypot(fx * sx, fy * sy), 1e-6) * size) / wide) ** 2); w[0, 0] = 0; a = np.fft.ifft2(np.fft.fft2(rng.standard_normal(shape)) * w).real; return a / (a.std() * 2)
def hew(H, cell, r, n, tilt, deep, seed, ok=None, wrap=False, follow=.6, steep=9.0):
    """n flat cuts about r metres across, each a plane laid nearly along the surface and `deep` into it, so what stands over it is gone and its rim is a sharp straight
    edge. H: heights, metres, `cell` apart. steep: the steepest slope a cut follows. ok: how likely a cut is, 0..1, by place. Returns the new heights and each place's last cut's number (-1..1)."""
    q = np.random.default_rng(seed); H = H.copy(); a_, b_ = H.shape; w = int(r * 3.4 / cell); w = min(w, min(H.shape) // 2 - 1); i = np.arange(-w, w + 1); far = np.hypot(*np.meshgrid(i, i)) * cell; far = 9 * np.maximum(far - w * .92 * cell, 0)
    G = blur(H, r * .5, cell, wrap); out = H > G; gy, gx = (np.clip(v, -steep, steep) for v in np.gradient(G, cell)); num = np.zeros(H.shape)
    for _ in range(n):
        a, b = q.integers(0, a_), q.integers(0, b_); k = q.uniform(.55, 1.25) * r; tx, ty = q.normal(0, tilt, 2); dp = deep * q.uniform(.2, 1.2); an = q.uniform(0, 2 * np.pi) + np.arange(6) * 1.047 + q.normal(0, .16, 6); ln = q.uniform(.7, 1.2, 6); luck, mine = q.random(), q.uniform(-1, 1)
        if not out[a, b] or ok is not None and luck > ok[a, b]: continue   # only what stands out
        if wrap: I = np.ix_((a + i) % a_, (b + i) % b_); dv, du, f = i[:, None] * cell, i[None, :] * cell, far
        else: y, x = (i[(c + i >= 0) & (c + i < m)] for c, m in ((a, a_), (b, b_))); I = (slice(a + y[0], a + y[-1] + 1), slice(b + x[0], b + x[-1] + 1)); dv, du = y[:, None] * cell, x[None, :] * cell; f = far[y[0] + w:y[-1] + w + 1, x[0] + w:x[-1] + w + 1]
        d = np.max([(du * np.cos(t) + dv * np.sin(t)) / l for t, l in zip(an, ln)], 0)
        pl = G[a, b] + (gx[a, b] * follow + tx) * du + (gy[a, b] * follow + ty) * dv - dp + 2.2 * np.maximum(d - k, 0) + f; h = H[I]; m = pl < h; H[I] = np.where(m, pl, h); num[I] = np.where(m, mine, num[I])
    return H, num
def look(A, cell, u, v):   # a map's value at (u along its rows, v down its columns), metres from its first corner
    i, j = np.clip(v / cell, 0, A.shape[0] - 1.001), np.clip(u / cell, 0, A.shape[1] - 1.001); I, J = i.astype(int), j.astype(int); i, j = i - I, j - J
    return (A[I, J] * (1 - j) + A[I, J + 1] * j) * (1 - i) + (A[I + 1, J] * (1 - j) + A[I + 1, J + 1] * j) * i
def gentle(H, cell, reach=.9):   # what to scale (height - z) by so it is a true distance or less: one over the steepest slope near by
    gy, gx = np.gradient(H, cell); g = np.hypot(gx, gy); n = int(reach / cell / 2); k = max(1, n // 2)
    for s in [k] * 4:
        for ax in (0, 1): g = np.maximum(g, np.maximum(np.roll(g, s, ax), np.roll(g, -s, ax)))
    return blur(1 / np.sqrt(1 + np.minimum(g, 6) ** 2), reach * .3, cell)
