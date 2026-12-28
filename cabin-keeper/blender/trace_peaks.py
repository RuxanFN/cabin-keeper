"""
Kevin's mountain sheets (2026-12-28, peaks/sheet_a.webp and sheet_b.webp) turned into solid shape, so the game's mountains have the drawn outline,
the drawn rock faces and the drawn snow:
    python blender/trace_peaks.py          (needs numpy, scipy, pillow)
Every pixel is rock or snow. Snow lies back at SNOW, rock stands at ROCK, and the painted light (from the left) says which way each face turns; one
least-squares solve finds the depth that fits all of it, held at the skyline. Writes, for build_ranges.py:
    peaks/<kind>.npz                              v: how far back each pixel lies (in pixels), its skyline and its foot
    godot/assets/models/peaks/<kind>.png          R snow (edge at half), G open sky (1) or hollow (0), B the rock's own tone and its cracks
    godot/assets/models/peaks/<kind>_n.png        which way it faces, in the mountain's own axes (right, up, toward the viewer)
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../godot/assets/models/peaks'); os.makedirs(OUT, exist_ok=True)
SNOW, ROCK = 1.0, .42       # metres back per metre up
# sheet, the box round it, neighbours to leave out (boxes), how far its skyline bows away in the middle (a share of its height)
PEAKS = {
    'cirque': ('a', (30, 120, 545, 470), [], .42), 'tower': ('a', (530, 70, 1040, 475), [], .0), 'twin': ('a', (1035, 100, 1510, 465), [], .05),
    'whale': ('a', (30, 620, 565, 865), [(430, 170, 535, 245)], .1), 'steps': ('a', (440, 540, 1000, 905), [(0, 90, 130, 262), (515, 268, 560, 365)], .0),
    'slab': ('a', (945, 505, 1520, 905), [(0, 100, 50, 330)], .05), 'bowl': ('b', (0, 655, 530, 935), [], .42), 'horn': ('b', (535, 570, 1040, 940), [], .0),
    'towers': ('b', (1040, 640, 1536, 940), [], .12), 'crag': ('c', (712, 120, 1385, 474), [], .0)}   # crag: the hero of his view over the lake
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def trace(kind):
    sheet, (x0, y0, x1, y1), skip, bow = PEAKS[kind]
    im = np.asarray(Image.open(os.path.join(HERE, 'peaks/sheet_%s.webp' % sheet)).convert('RGB')).astype(float)[y0:y1, x0:x1]
    bg = np.median(im[:12].reshape(-1, 3), 0)
    for a, b, c, d in skip: im[b:d, a:c] = bg
    im = np.vstack([im, np.repeat(bg[None, None], round(im.shape[0] * .25), 0).repeat(im.shape[1], 1)])   # room for the foot that goes under the ground
    h, w = im.shape[:2]; lum = im @ [.3, .59, .11]; far = np.linalg.norm(im - bg, axis=2)
    if sheet == 'c': far = np.where((im[..., 2] - im[..., 0] < 88) & (np.arange(h)[:, None] > 31) & ~((np.arange(h)[:, None] < 49) & (np.arange(w)[None] > 300)), 99.0, 0)   # against the blue sky, without the wisp of cloud at its top
    m = nd.binary_opening(far > 14); lab, n = nd.label(nd.binary_closing(m, iterations=2)); big = lab == 1 + np.argmax(nd.sum(m, lab, range(1, n + 1))); big = nd.binary_fill_holes(big)
    cols = np.flatnonzero(big.sum(0) > 4); top = np.full(w, -1); top[cols] = [np.argmax(big[:, c]) for c in cols]
    # the mountain is all that lies under its skyline, down to the foot (the pale halo under it is ground)
    dark = big & (lum < 172); foot = np.array([np.flatnonzero(dark[:, c]).max() if dark[:, c].any() else (top[c] if top[c] >= 0 else 0) for c in range(w)])
    foot = np.clip(nd.gaussian_filter1d(nd.maximum_filter1d(foot.astype(float), 41), 12) + 6, 0, h - 1).astype(int)
    on = np.zeros((h, w), bool)
    for c in cols: on[top[c]:, c] = True
    under = ss(-4, 5, np.arange(h)[:, None] - foot[None, :])                       # below the drawn foot: a plain snow slope
    score = lum + .5 * (im[..., 2] - im[..., 0])                                  # snow in the shade is blue, rock in the light is grey
    s = nd.gaussian_filter(score, .6); s = s * (1 - under) + 235 * under; snow = ss(172, 192, s)
    H = int(foot[cols].max() - top[cols].min())
    sf = nd.gaussian_filter(snow, 1.0); k = ROCK + (SNOW - ROCK) * sf + .6 * under
    # the painted light: within the rock and within the snow, brighter faces turn left (toward it), darker ones right
    rk = on & (snow < .3); sn = on & (snow > .7); flat = nd.median_filter(lum, 5); turn = np.zeros((h, w))
    for q, g in ((rk, .85), (sn, .45)):
        q = q & (under < .5); wt = nd.gaussian_filter(q.astype(float), 26) + 1e-6; mean = nd.gaussian_filter(flat * q, 26) / wt; dev = (flat - mean) * q; turn += -g * np.clip(dev / (2.0 * dev[q].std()), -1.3, 1.3) * q
    turn = nd.gaussian_filter(turn, .8)
    idx = -np.ones((h, w), int); idx[on] = np.arange(on.sum()); I, J, D, b = [], [], [], []; e = 0
    def eq(p, q, val, wgt):   # depth at q minus depth at p is val
        nonlocal e
        r = np.arange(e, e + len(p)); I.extend([r, r]); J.extend([q, p]); D.extend([np.full(len(p), wgt), np.full(len(p), -wgt)]); b.append(val * wgt); e += len(p)
    a = on[:-1] & on[1:]; eq(idx[1:][a], idx[:-1][a], ((k[:-1] + k[1:]) / 2)[a], 1.0)                     # up a pixel is k further back
    a = on[:, :-1] & on[:, 1:]; eq(idx[:, :-1][a], idx[:, 1:][a], ((turn[:, :-1] + turn[:, 1:]) / 2)[a], .75)
    u = (np.arange(w) - cols.mean()) / (len(cols) / 2); sky = bow * H * (1 - np.clip(u, -1, 1) ** 2)
    t = idx[top[cols], cols]; r = np.arange(e, e + len(t)); I.append(r); J.append(t); D.append(np.full(len(t), .35)); b.append(.35 * sky[cols]); e += len(t)   # the skyline
    A = coo_matrix((np.concatenate(D), (np.concatenate(I), np.concatenate(J))), shape=(e, on.sum())).tocsr(); v = np.zeros((h, w)); v[on] = spsolve((A.T @ A).tocsc(), A.T @ np.concatenate(b))
    near = nd.distance_transform_edt(~on, return_distances=False, return_indices=True); v = v[tuple(near)]
    # the pictures: twice the sheet's size
    up = lambda q, o=3: nd.zoom(q, 2, order=o); fill = lambda q: q[tuple(near)]
    sv = nd.gaussian_filter(v, .6); nrm = np.stack([np.gradient(sv, axis=1), -np.gradient(sv, axis=0), np.ones_like(v)], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    pr = -v; hollow = sum(np.clip(nd.gaussian_filter(pr, q) - pr, 0, None) / q for q in (3., 8., 20.)); ao = np.clip(1 - hollow * .7, 0, 1); ao = ao * (1 - under) + under
    med = nd.median_filter(lum, 7); crack = np.clip((lum - nd.gaussian_filter(lum, 2.2)) / 34, -.5, .5); q = rk; wt = nd.gaussian_filter(q.astype(float), 40) + 1e-6
    tone = np.where(q, .5 + np.clip((med - nd.gaussian_filter(med * q, 40) / wt) / 160, -.22, .22) + crack * .55, .5)
    R = np.clip(.5 + (s - 182) / 50, 0, 1); R = np.where(on, R, fill(R)); ao = fill(np.where(on, ao, 0)); tone = fill(tone)
    img = np.clip(np.stack([up(R), up(ao), up(tone)], -1), 0, 1); Image.fromarray((img * 255).astype(np.uint8)).save(os.path.join(OUT, kind + '.png'))
    nn = np.stack([up(fill(nrm[..., i])) for i in range(3)], -1); nn /= np.linalg.norm(nn, axis=-1, keepdims=True); Image.fromarray(((nn * .5 + .5) * 255).round().astype(np.uint8)).save(os.path.join(OUT, kind + '_n.png'))
    np.savez_compressed(os.path.join(HERE, 'peaks', kind + '.npz'), v=v.astype(np.float32), on=on, snow=snow.astype(np.float16), top=top.astype(np.int16), foot=foot.astype(np.int16), H=H)
    print(kind, on.shape, 'H', H, 'depth %.0f .. %.0f' % (v[on].min(), v[on].max())); return v, on, nrm


def tile(N=1024):
    """The same rock as a tile that repeats, for the hills under the peaks (build_ranges.py `ground`): leaning splinters, each a flat face of its own, thin joints
    between. peaks/hill.png: R, B its tone, G its hollows; peaks/hill_n.png: its facing, right and up the picture."""
    v, u = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing='ij'); fr = lambda i, j, s: (lambda q: q - np.floor(q))(np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453)
    def cells(nu, nv, lean, s):
        x, y = (u + lean * v) * nu, v * nv; ci, cj = np.floor(x), np.floor(y); f1 = np.full(u.shape, 9.); f2 = f1.copy(); Z = np.zeros(u.shape); T = Z.copy()
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                i, j = ci + a, cj + b; w = i - np.floor(j / nv) * lean * nu; wi, wj = w % nu, j % nv; ox, oy = x - i - .1 - .8 * fr(wi, wj, s), y - j - .1 - .8 * fr(wi, wj, s + 1); d = ox * ox + oy * oy; m = d < f1
                Z = np.where(m, (fr(wi, wj, s + 2) - .5) * .8 + 1.5 * (fr(wi, wj, s + 3) - .5) * ox + .8 * (fr(wi, wj, s + 4) - .4) * oy, Z); T = np.where(m, fr(wi, wj, s + 5), T); f2 = np.where(m, f1, np.minimum(f2, d)); f1 = np.where(m, d, f1)
        return Z, T, np.clip((np.sqrt(f2) - np.sqrt(f1)) / .10, 0, 1)
    z1, t1, e1 = cells(7, 3, 1, 5); z2, t2, e2 = cells(17, 7, 1, 11); z = nd.gaussian_filter(z1 * 30 + z2 * 9 - 7 * (1 - e1) - 2 * (1 - e2), 1.3, mode='wrap')
    gx, gy = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) / 2, (np.roll(z, -1, 0) - np.roll(z, 1, 0)) / 2; n = np.stack([-gx * 1.6, gy * 1.6, np.ones_like(z)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    tone = .5 + .16 * (t1 - .5) + .10 * (t2 - .5) - .16 * (1 - e1) - .05 * (1 - e2); img = np.clip(np.stack([tone, .55 + .45 * e1, tone], -1), 0, 1)
    Image.fromarray((img * 255).astype(np.uint8)).save(os.path.join(OUT, 'hill.png')); Image.fromarray(((n * .5 + .5) * 255).round().astype(np.uint8)).save(os.path.join(OUT, 'hill_n.png'))


if __name__ == '__main__':
    tile()
    from concurrent.futures import ProcessPoolExecutor; ex = ProcessPoolExecutor(5); list(ex.map(trace, sys.argv[1:] or PEAKS)); ex.shutdown()
