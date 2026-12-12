"""
The far mountains' heights and snow (numpy only; build_road.py's massif() turns them into the Vista_ridge* meshes).

A range is laid out as landforms along a ring (broad domes, sharp summits with arêtes, sloping ridges, and a few designed hero
peaks where the player looks), roughened by ridged noise in world space, then carved the way water and frost carve a face:
ribs and gullies that follow the fall line, octave by octave, each finer set branching off the slopes the last one made, at
10-40 m on the near range (simulated droplet erosion was tried: its few-metre gullies vanish from 600 m away).
The snow is decided here too, per vertex: it holds where the ground is flat enough (judged on the land smoothed over a few
metres, so it lies in fields, not per triangle), fills the gullies as couloirs while the ribs between stay bare rock, lies
deeper above a jagged snow line and on the lee (east) faces.

Grids are (cols, rows): cols run along the ring's crest line (closed rings wrap), rows across it (+ further away).
"""
import math, random
import numpy as np


def vnoise(x, y, seed):   # smooth value noise on a unit lattice (numpy arrays in, 0..1 out); same as build_road.py's
    def h(i, j): return ((np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453) % 1.0)
    i, j = np.floor(x), np.floor(y); fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b, c, d = h(i, j), h(i + 1, j), h(i, j + 1), h(i + 1, j + 1)
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy


def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


# Hero peaks: designed landforms, each one or more (dx, dd, h, w, g, n, arm, el, th, skew) parts relative to where it stands
# (dx along the crest line and dd across it, in units of the range's height H; h and w in H; th 0 = faces the ring's centre).
# skew > 0 lifts the far side: a gentle snow ramp toward the viewer, a cliff behind, or < 0 the other way round.
HEROES = {
    'horn': [(0, 0, 1.3, 1.05, 2.0, 4, .42, 1.0, .35, 0), (.55, .25, .62, .6, 1.4, 3, .3, 1.0, 1.2, 0),   # one proud pyramid
             (-.6, .3, .55, .55, 1.3, 3, .3, 1.0, 2.0, 0)],
    'twin': [(-.42, 0, 1.12, .95, 1.75, 3, .38, 1.0, .2, 0), (.42, .08, 1.02, .9, 1.7, 4, .36, 1.0, 1.0, 0),   # two summits, a notch
             (0, .5, .7, 1.1, 1.2, 2, .2, 1.3, 0, 0)],
    'dome': [(0, .1, .95, 2.3, 1.05, 3, .22, 1.25, .5, .2), (.9, .4, .6, 1.2, 1.15, 3, .25, 1.0, 1.0, 0)],   # a broad glacier dome
    'fin': [(-.9, 0, .82, .75, 1.6, 3, .34, 1.0, .0, 0), (-.35, .05, .98, .7, 1.8, 4, .38, 1.0, .4, 0),       # a serrated ridge
            (.2, 0, .9, .7, 1.7, 3, .36, 1.0, .9, 0), (.75, .05, .8, .7, 1.6, 3, .34, 1.0, 1.4, 0),
            (0, .25, .7, 2.0, 1.25, 2, .3, 2.4, 0, 0)],
    'slab': [(0, 0, 1.08, 1.4, 1.35, 2, .3, 1.7, .25, .75), (.8, .35, .55, .7, 1.3, 3, .3, 1.0, 1.0, 0)],   # a tilted slab: ramp, cliff
}


def landforms(rr, H, L, closed, heroes=()):
    """The ring's peaks: random landforms along it (as before, from the same seed), with each hero (s, kind) in its place."""
    peaks, s_ = [], rr.uniform(0, H * .6)
    while s_ < L - (0 if closed else H * .4):
        k = rr.random()
        if k < .3:   # broad: a wide dome, two or three soft spurs
            h, w, g, n, arm, el = H * rr.uniform(.45, .7), rr.uniform(1.7, 2.3), rr.uniform(1.0, 1.15), rr.choice((2, 3)), .22, rr.uniform(1.0, 1.4)
        elif k < .68:   # sharp summit: steep concave faces, three or four arêtes
            h, w, g, n, arm, el = H * rr.uniform(.74, 1.0), rr.uniform(1.0, 1.35), rr.uniform(1.45, 1.8), rr.choice((3, 4)), .34, 1.0
        else:   # a long ridge that slopes away to one side
            h, w, g, n, arm, el = H * rr.uniform(.5, .8), rr.uniform(1.4, 1.9), rr.uniform(1.15, 1.35), 2, .36, rr.uniform(1.5, 2.2)
        if rr.random() < .22: h *= 1.2                     # now and then a dominant massif
        w *= h
        d = H * rr.uniform(.05, .6)                       # in front of or behind the crest line
        th = rr.uniform(0, math.tau)
        peaks.append((s_, d, h, w, g, n, arm, el, th, 0.0))
        if k >= .3 and rr.random() < .7:                   # a lower shoulder off a summit or a ridge
            sa = th + rr.uniform(-.6, .6)
            peaks.append((s_ + math.cos(sa) * w * .45, d + math.sin(sa) * w * .3, h * rr.uniform(.5, .68), w * .55, 1.1, 3, .25, 1.0, rr.uniform(0, math.tau), 0.0))
        s_ += w * rr.uniform(.42, .8)
    for hs, kind in heroes:   # clear the hero's ground of random peaks taller than its foothills, then raise it
        span = H * 1.6
        def gap(p): d_ = abs(p[0] - hs); return min(d_, L - d_) if closed else d_
        peaks = [p for p in peaks if gap(p) > span or p[2] < H * .35]
        for (dx, dd, h, w, g, n, arm, el, th, sk) in HEROES[kind]:
            peaks.append((hs + dx * H, H * .2 + dd * H, h * H, w * h * H, g, n, arm, el, th, sk))
    return peaks


def heights(X, Y, peaks, H, L, closed, seed):
    """The landforms summed into one height grid (smooth max: saddles, not creases), then uneven, with foothills."""
    Z = np.zeros_like(X)
    for (ps, pd, h, w, g, n, arm, el, th, sk) in peaks:
        dx = X - ps
        if closed: dx = (dx + L / 2) % L - L / 2
        dy = Y - pd
        u = dx * math.cos(th) + dy * math.sin(th); v = (-dx * math.sin(th) + dy * math.cos(th)) * el
        r = np.hypot(u, v); phi = np.arctan2(v, u)
        reff = r * (1 - arm * np.abs(np.cos(n * phi / 2)))               # spurs: the faces fold into arêtes
        hp = h * np.clip(1 - reff / w, 0, 1) ** g
        if sk: hp = hp * np.clip(1 + sk * dy / w, .25, 1.6)               # a tilted landform: one side higher, the other a ramp
        kk = H * .06
        Z = np.maximum(Z, hp) + (hp > 0) * np.clip(kk - np.abs(Z - hp), 0, None) ** 2 / (4 * kk)
    sc = H * 1.3
    Z *= .86 + .28 * vnoise(X / sc, Y / sc, seed + 3)                      # uneven: some stretches higher, saddles deeper
    Z += H * .11 * (vnoise(X / (H * .4), Y / (H * .4), seed + 5) - .5) * np.clip(Z / H, 0, 1)   # buttresses on the faces
    Z += H * .08 * vnoise(X / (H * 1.1), Y / (H * 1.1), seed + 7)           # foothills between the peaks
    return Z


def ridged(WX, WZ, H, seed, Z, cell):
    """Rock structure in world space (no seam round the ring): ridged octaves down to a few grid cells, strongest on the mid
    slopes and faint on the feet, so the water has ribs and buttresses to carve between."""
    zr = np.clip(Z / H, 0, 1)
    band = np.clip(zr * (1 - zr) * 4, 0, 1) * .75 + zr * .25
    out, amp, wl = np.zeros_like(Z), .05, H * .55
    for o in range(5):
        if wl < cell * 4: break
        rv = 2 * vnoise(WX / wl + o * 7.3, WZ / wl - o * 3.1, seed + 11 + o) - 1
        out += amp * (1 - np.sqrt(rv * rv + .02))
        amp *= .5; wl *= .5
    return H * band * (out - out.mean())


def _hash2(i, j, seed):
    a = np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
    b = np.sin(i * 269.5 + j * 183.3 + seed * 12.9) * 43758.5453
    return a - np.floor(a), b - np.floor(b)


def gully_wave(px, pz, ux, uz, seed):
    """Stripes that run down the slope: cosine waves across the downhill way (ux, uz), from jittered points in the cells
    round (px, pz) (noise space), each fading with distance. Returns -1 (deep in a gully) to 1 (on a rib)."""
    ci, cj = np.floor(px), np.floor(pz)
    va, wt = np.zeros_like(px), np.zeros_like(px)
    for di in (-1, 0, 1, 2):
        for dj in (-1, 0, 1, 2):
            hx, hz = _hash2(ci + di, cj + dj, seed)
            ox, oz = px - (ci + di + hx * .8 + .1), pz - (cj + dj + hz * .8 + .1)
            w = np.exp(-(ox * ox + oz * oz) * 2.0)
            va += np.cos((ox * -uz + oz * ux) * math.tau) * w
            wt += w
    return va / np.maximum(wt, 1e-6)


def gullies(Z, WX, WZ, H, cell, t_dir, n_dir, ds_x, ds_y, closed, seed, octaves=4, wl0=.36, amp0=.085):
    """Erosion by pattern: ribs and gullies that follow the fall line, octave by octave (each finer set branching off the
    slopes the last one made). Strongest on steep mid slopes; flats, feet and the very summits keep their shape.
    Returns the carved heights, `gl`: the finest-weighted gully value, -1 in a couloir, +1 on a rib, and `gf`: the finest
    octave alone (the flutes down a snow face; snow uses both)."""
    gl = np.zeros_like(Z); gw = 0.0; gf = np.zeros_like(Z)
    wl, amp = H * wl0, H * amp0
    for o in range(octaves):
        if wl < cell * 2.0: break
        gx, gy = grad(blur(Z, max(1, int(wl / cell / 6)), closed), ds_x, ds_y, closed)
        dw = -(gx[..., None] * t_dir + gy[..., None] * n_dir)                # downhill, world (x, z)
        sl = np.linalg.norm(dw, axis=-1)
        ux, uz = dw[..., 0] / np.maximum(sl, 1e-6), dw[..., 1] / np.maximum(sl, 1e-6)
        g = gully_wave(WX / wl, WZ / wl, ux, uz, seed + 31 + o)
        zr = np.clip(Z / H, 0, 1)
        k = sm(.12, .55, sl) * sm(.02, .2, zr) * (1 - .55 * sm(.75, 1.05, zr))
        Z = Z + amp * k * (g - .25)                                           # mostly cut: gullies deeper than ribs are tall
        gl += g * k * (o + 1); gw += (o + 1); gf = g * k
        wl *= .5; amp *= .48
    return Z, gl / max(gw, 1e-6) * 2.2, gf


def blur(A, r, closed):
    """Box blur, three passes (about Gaussian), r cells; wraps along the ring when closed."""
    for _ in range(3):
        for ax in (0, 1):
            pad = 'wrap' if (ax == 0 and closed) else 'edge'
            p = [(0, 0), (0, 0)]; p[ax] = (r, r)
            P = np.pad(A, p, mode=pad); c = np.cumsum(P, axis=ax)
            c = np.concatenate([np.zeros_like(np.take(c, [0], axis=ax)), c], axis=ax)
            A = (np.take(c, np.arange(2 * r + 1, c.shape[ax]), axis=ax) - np.take(c, np.arange(0, c.shape[ax] - 2 * r - 1), axis=ax)) / (2 * r + 1)
    return A


def grad(Z, ds_x, ds_y, closed):
    if closed: gx = (np.roll(Z, -1, 0) - np.roll(Z, 1, 0)) / (2 * ds_x)
    else: gx = np.gradient(Z, axis=0) / ds_x
    gy = np.gradient(Z, axis=1) / ds_y
    return gx, gy


def snow(Z, gl, gf, H, ds_x, ds_y, closed, WX, WZ, t_dir, n_dir, seed, snow_line, jag, bias):
    """Per vertex: B = snow field (snow where > .5, scaled so the edge between two vertices is crisp in the shader),
    A = 1 deep snow, 0 wind-scoured. Like a real winter face (Kevin's references, 2026-12-12): snow nearly everywhere, the
    rock showing only as thin dark ribs and flutes on the steep faces and as cliff bands where it is steepest; judged on the
    land smoothed over a few metres, so snow lies in fields and couloirs, not per triangle."""
    r = max(1, int(round(H * .03 / min(ds_x, ds_y))))
    Zs = blur(Z, r, closed)
    gx, gy = grad(Zs, ds_x, ds_y, closed)
    ny_ = 1 / np.sqrt(1 + gx * gx + gy * gy)                                 # the smoothed land's up-ness: 1 flat, .5 at 60°
    # the face's compass direction (world x, z): the downhill way
    hx = -(gx[..., None] * t_dir + gy[..., None] * n_dir)
    hl = np.maximum(np.linalg.norm(hx, axis=-1), 1e-6)
    east = hx[..., 0] / hl                                                     # +1 faces east (the lee: snow drifts there)
    nz = vnoise(WX / (H * .5), WZ / (H * .5), seed + 21) * .65 + vnoise(WX / (H * .14), WZ / (H * .14), seed + 23) * .35
    line = snow_line + (nz - .5) * jag * 2
    high = sm(line - jag * .5, line + jag * .5, Z)
    fl = np.clip(-gl, 0, 1)                                                    # the gullies: couloirs hold snow
    lap = Z - blur(Z, 2, closed)
    conc = np.clip(-lap / (H * .008), -1, 1)                                   # + hollows, - ribs and crests
    fine = vnoise(WX / (H * .05), WZ / (H * .05), seed + 25)
    steep = 1 - ny_                                                            # 0 flat, .29 at 45°, .5 at 60°
    rib = np.clip(gf * .6 + gl * .6 - conc * .3, -1, 1)                        # + on a rib or flute, - in a gully
    rk = steep * 2.2 + rib * .35 - fl * .25 - east * .05 + (fine - .5) * .06 + (nz - .5) * .08 - high * .08 - bias
    field = np.clip(.5 + (1.0 - rk) * 3.0, 0, 1)                               # rock where rk > 1; .5 is the edge, crisp
    deep = np.clip(.5 + (.8 - rk) * 2.5 + fl * .3 - np.clip(-east, 0, 1) * .2, 0, 1)
    return field, deep, conc
