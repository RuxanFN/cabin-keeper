"""
Tiling surfaces for the keeper's car's cabin (car_cabin.py), plain numpy: `python cabin_tex.py <dir>` writes each as a PNG
to look at. Each maker returns (albedo sRGB 0..1 HxWx3, height HxW); rows run v bottom-up as Blender stores them.
"""
import math
import numpy as np
from po_textures import Noise, _hex, N


def normal(h, strength=1.0):
    """A tangent-space normal map (OpenGL, +Y up) of a tiling height field."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * .5 + .5


def _cells(k, seed):
    """Tiling cell noise: distance to the nearest and second nearest of k x k jittered points, in cells."""
    rng = np.random.default_rng(seed); px, py = rng.uniform(.1, .9, (2, k, k))
    g = (np.arange(N) + .5) / N * k; X, Y = np.meshgrid(g, g); ix, iy = X.astype(int), Y.astype(int)
    d = np.stack([np.hypot(ix + a + px[(iy + b) % k, (ix + a) % k] - X, iy + b + py[(iy + b) % k, (ix + a) % k] - Y) for a in (-1, 0, 1) for b in (-1, 0, 1)])
    d.sort(0); return d[0], d[1]


def leather(col, seed=4):
    """Pebbled hide: soft grains with creases between, paler where it is rubbed, darker in the creases."""
    nz = Noise(seed); f1, f2 = _cells(58, seed); crease = np.clip((f2 - f1) * 2.6, 0, 1) ** .6
    h = crease * 1.5 + nz(40) * .3
    a = _hex(col) * (1 + nz(3) * .07 + nz(11) * .06)[..., None] * (.86 + .16 * crease)[..., None]
    return np.clip(a, 0, 1), h


def cloth(col, seed=9):
    """A plain close weave: headliner, visors, the blanket."""
    nz = Noise(seed); t = np.arange(N) / N * math.tau * 64; X, Y = np.meshgrid(t, t)
    w = np.sin(X) * np.sin(Y); slub = nz(8, 150) * .5 + nz(150, 8) * .5
    a = _hex(col) * (1 + w * .035 + slub * .06 + nz(4) * .03)[..., None]
    return np.clip(a, 0, 1), w * .6 + slub * .6


def carpet(col, seed=13):
    """Loop pile: a tight field of tufts, each its own shade."""
    nz = Noise(seed); f1, f2 = _cells(72, seed); tuft = np.clip(1 - f1 * 1.5, 0, 1)
    a = _hex(col) * (.72 + .38 * tuft + nz(70) * .16 + nz(4) * .08)[..., None]
    return np.clip(a, 0, 1), tuft * 1.6


def walnut(col, dark, seed=17):
    """Figured walnut, grain along u: wavy growth lines pinched into a few swirls, fine pores, a slow change of tone."""
    nz = Noise(seed); v = (np.arange(N) / N)[:, None]
    warp = nz(1.6, 3) * .30 + nz(4, 7) * .07
    line = .5 + .5 * np.sin((v * 9 + warp * 9) * math.tau + nz(3, 30) * 1.5); line = line ** 1.6
    fine = nz(5, 150) * .5 + nz(12, 230) * .5; pore = np.clip(nz(14, 240) * 2 - .75, 0, 1)
    k = np.clip(.12 + line * .5 + fine * .28 + nz(2.5) * .22 + pore * .3, 0, 1)[..., None]
    a = _hex(col) * (1 - k) + _hex(dark) * k
    return np.clip(a * (1 + nz(2)[..., None] * .06), 0, 1), -pore * .6 + fine * .2


def plaid(seed=21):
    """A tartan in rust, bark, pine and cream, woven as a twill: each thread's colour shows where it passes over."""
    nz = Noise(seed); rust, bark, pine, cream = (_hex(c) for c in (0x98442D, 0x50322A, 0x445A47, 0xE0CC9E))
    s = np.arange(N) / N; w = np.tile(rust, (N, 1))
    for a, b, c in ((.06, .26, bark), (.145, .175, cream), (.52, .74, pine), (.61, .65, rust), (.37, .385, cream), (.88, .895, cream)): w[(s >= a) & (s < b)] = c
    i = np.arange(N); X, Y = np.meshgrid(i, i); over = ((X + Y) % 8 < 4)[..., None]
    a = np.where(over, w[None, :, :], w[:, None, :]); thread = np.sin((X + Y) / 8 * math.tau)
    a = a * .72 + (w[None, :, :] + w[:, None, :]) * .14   # wool: the threads' fuzz softens the check
    a = a * (1 + thread * .05 + nz(120) * .10 + nz(5) * .05)[..., None]
    return np.clip(a, 0, 1), thread * .45 + nz(110) * .9


if __name__ == '__main__':
    import sys, os
    from PIL import Image
    for nm, t in (('leather', leather(0x9C5F3A)), ('cloth', cloth(0xD9CDB2)), ('carpet', carpet(0x5C4636)), ('walnut', walnut(0x8A5531, 0x482A19)), ('plaid', plaid())):
        for k, im in (('', t[0]), ('_n', normal(t[1]))):
            assert np.isfinite(im).all() and im.shape == (N, N, 3)
            Image.fromarray((im[::-1] * 255).astype('uint8')).save(os.path.join(sys.argv[1], nm + k + '.png'))
