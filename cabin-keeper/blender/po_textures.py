"""
Tileable surface textures for the post office's outside (post_office.py), plain numpy so they can be previewed without
Blender: `python po_textures.py <dir>` writes every one as a PNG sheet. A small town in the 90s: the paint is decades
old, chalky and chipped at the edges, with grey wood showing through and dirt run down from the sills; the asphalt
shingles have lost granules and carry the black algae streaks every old roof had; the concrete is stained and cracked.

Each maker returns (albedo sRGB 0..1 HxWx3, roughness HxW, height HxW), rows running v bottom-up as Blender stores them,
columns u. Box-mapped UVs (post_office.py) put u along the wall and v up it, so grain and drips go the right way.
"""
import math
import numpy as np

N = 512


def _hex(c):
    return np.array([(c >> 16) & 255, (c >> 8) & 255, c & 255]) / 255.0


class Noise:
    """Tileable band-limited noise. su/sv: how fine the features run along u (columns) and v (rows); a small su makes
    features long in u (wood grain), a small sv long in v (drips)."""
    def __init__(self, seed, n=N):
        self.rng = np.random.default_rng(seed); self.n = n
        f = np.fft.fftfreq(n) * n; self.fv, self.fu = f[:, None], f[None, :]

    def __call__(self, su, sv=None):
        sv = su if sv is None else sv
        q = np.fft.ifft2(np.fft.fft2(self.rng.standard_normal((self.n, self.n))) * np.exp(-(self.fu / su) ** 2 - (self.fv / sv) ** 2)).real
        return q / (np.abs(q).max() + 1e-9)


def _cracks(rng, n, count, length, width, wander=.08, along=None):
    """Thin tileable random-walk lines (0..1): hairline cracks, scratches. along: a fixed heading in radians."""
    m = np.zeros((n, n)); yy, xx = np.mgrid[-3:4, -3:4]; d = np.sqrt(yy * yy + xx * xx)
    for _ in range(count):
        p = rng.uniform(0, n, 2); a = rng.uniform(0, math.tau) if along is None else along + rng.normal(0, .15)
        L = int(rng.uniform(.4, 1) * length * 2.5)   # half-pixel steps: a continuous line, not a dotted one
        for s in range(L):
            a += rng.normal(0, wander * .6); p += (math.sin(a) * .6, math.cos(a) * .6)
            r = width * math.sin(math.pi * s / L) ** .5
            iy = (np.arange(-3, 4) + int(p[0])) % n; ix = (np.arange(-3, 4) + int(p[1])) % n
            m[np.ix_(iy, ix)] = np.maximum(m[np.ix_(iy, ix)], np.clip(r + .5 - d, 0, 1))
    return m


def paint(col, under, seed, chips=.25, grime=.5, chalk=.3, rough=.72, vertical=False):
    """Old house paint on wood: brush marks and the grain telegraphing through, chalky fading in blotches, chips to the
    grey wood (`under`) with lifted edges, fine cracking along the grain, and dirt streaks run down from above."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    g = (lambda a, b: nz(b, a)) if vertical else nz   # vertical boards: grain along v
    grain = g(4, 110) * .5 + g(10, 200) * .3
    brush = g(2, 60) * .6
    mottle = nz(5) * .6 + nz(14) * .4
    chalky = np.clip(nz(3) * .8 + nz(9) * .4 + .2, 0, 1) * chalk
    worn = np.clip(nz(2.5) * 1.4 + .1, 0, 1)   # chips gather on the worn patches, leaving others sound
    c = (nz(9) * .55 + nz(24) * .3 + nz(70) * .12 + grain * .12) * (.35 + worn)
    t = np.quantile(c, 1 - chips)   # chips: the share of the surface bare to the wood
    chip = np.clip((c - t) * 30, 0, 1)
    ring = np.clip((c - t + .04) * 30, 0, 1) - chip   # the paint's lifted edge round each chip
    crack = _cracks(rng, N, 14, 70, .8, wander=.03, along=(math.pi / 2 if vertical else 0)) * (1 - chip)
    drip = np.clip(nz(160, 3) * .8 + .15, 0, 1) * np.clip(nz(4) + .5, 0, 1) * grime
    dirt = np.clip(nz(2) * .5 + .4, 0, 1) * grime * .5
    base = _hex(col); wood = _hex(under)
    paint_c = base[None, None, :] * (1 + mottle[..., None] * .035 + brush[..., None] * .025 + grain[..., None] * .03)
    paint_c = paint_c + (np.array([.93, .93, .9]) - paint_c) * chalky[..., None] * .35   # chalking pales the colour
    wood_c = wood[None, None, :] * (1 + grain[..., None] * .22)
    a = paint_c * (1 - chip[..., None]) + wood_c * chip[..., None]
    a = a * (1 - ring[..., None] * .05) * (1 - crack[..., None] * .06)
    a = a * (1 - drip[..., None] * .04) * (1 - dirt[..., None] * .03) * np.array([1, .99, .96])   # grime is a little brown
    r = np.clip(rough + chalky * .15 + chip * .18 + drip * .05, 0, 1)
    h = grain * .18 + brush * .08 - chip * .5 + ring * .3 - crack * .35
    return np.clip(a, 0, 1), r, h


def shingles(seed=3):
    """Asphalt shingles, 1 m tile: granules in greys with a few blue and brown flecks, three tabs a course with a little
    tone change tab to tab, bald patches where the granules washed off, and black algae streaks running down."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    gran = rng.random((N, N)); fleck = rng.random((N, N))
    v = (np.arange(N) + .5) / N; u = v.copy()
    course = np.floor(v * 7)[:, None] + 0 * u[None, :]
    tab = np.floor(u[None, :] * 3 + (course % 2) * .5) % 3
    tint = 1 + (np.sin(course * 12.9898 + tab * 78.233) * 43758.5453 % 1 - .5) * .12
    base = .38 + (gran - .5) * .22
    a = np.stack([base, base * 1.01, base * 1.05], -1) * tint[..., None]
    a = np.where((fleck > .985)[..., None], np.array([.36, .4, .5]), a)
    a = np.where((fleck < .012)[..., None], np.array([.42, .33, .26]), a)
    bald = np.clip((nz(20) * .7 + nz(60) * .4 - .55) * 5, 0, 1)
    a = a * (1 - bald[..., None] * .18)
    algae = np.clip(nz(28, 2.2) * 1.2 - .1, 0, 1) * np.clip(nz(3) * .9 + .4, 0, 1)
    a = a * (1 - algae[..., None] * .22)
    edge = 0 * v[:, None]   # the courses are modelled; no lines painted on
    r = np.clip(.88 + (gran - .5) * .1 - bald * .15, 0, 1)
    h = (gran - .5) * .5 * (1 - bald) - edge * .8
    return np.clip(a, 0, 1), r, h


def concrete(seed=5, col=0xB4B0A8):
    """Old poured concrete: fine aggregate, trowel swirls, water and rust stains, and a few hairline cracks."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    grain = nz(200) * .5 + nz(90) * .5
    agg = rng.random((N, N)); dots = (agg > .975) * (rng.random((N, N)) - .3)
    swirl = nz(12) * .5
    stain = np.clip(nz(3) * .7 + nz(8) * .4, -1, 1)
    rust = np.clip((nz(5) - .55) * 4, 0, 1) * np.clip(nz(60, 4) + .3, 0, 1)
    crack = _cracks(rng, N, 3, 260, 1.0)
    a = _hex(col)[None, None, :] * (1 + grain[..., None] * .05 + dots[..., None] * .25 + swirl[..., None] * .03 + stain[..., None] * .04)
    a = a * (1 - rust[..., None] * np.array([.03, .08, .12])) * (1 - crack[..., None] * .15)
    r = np.clip(.9 + grain * .04 - np.clip(stain, 0, 1) * .1, 0, 1)
    h = grain * .3 + dots * .6 + swirl * .2 - crack * 1.2
    return np.clip(a, 0, 1), r, h


def stone(seed=7, col=0x8E8A84):
    """Field stone: lumpy grain, darker pits, and grey-green lichen blooms."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    lump = nz(6) * .6 + nz(20) * .3 + nz(80) * .2
    pits = (rng.random((N, N)) > .985) * .6
    lichen = np.clip((nz(9) * .8 + nz(40) * .3 - .45) * 5, 0, 1)
    a = _hex(col)[None, None, :] * (1 + lump[..., None] * .18 - pits[..., None] * .5)
    a = a * (1 - lichen[..., None]) + np.array([.6, .64, .52]) * lichen[..., None] * (1 + lump[..., None] * .1)
    r = np.clip(.88 + lump * .06 - lichen * .05, 0, 1)
    h = lump * 1.0 - pits
    return np.clip(a, 0, 1), r, h


def rockface(seed=31, col=0x5C6470):
    """A blasted road cut in layered rock: bedding bands of slightly different greys, long along the face, vertical joints
    and bedding cracks, a rough grain, frost caught on the top of each band and dark seep stains run down below."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    v = np.linspace(0, 1, N, endpoint=False)[:, None]
    band = np.sin((v * 5 + nz(3, 2) * .35) * math.tau)                      # five beds a tile, gently wavy
    bed = np.floor((v * 5 + nz(3, 2) * .35) % 5)                              # which bed: each its own grey
    shade = (bed * .37 % 1 - .5) * .22
    grain = nz(60) * .5 + nz(180) * .35 + nz(14, 40) * .4 + nz(8) * .5   # broad blotches, then grit
    joints = _cracks(rng, N, 9, 60, .9, wander=.03, along=math.pi / 2)              # vertical joints (v is up)
    beds = _cracks(rng, N, 7, 110, .8, wander=.02, along=0.0)        # cracks along the beds
    crack = np.maximum(joints, beds)
    frost = np.clip((band - .88) * 8, 0, 1) * np.clip(nz(40) * 1.5 + .2, 0, 1) * .2
    seep = np.clip((nz(30, 3) - .35) * 3, 0, 1) * .35
    a = _hex(col)[None, None, :] * (1 + shade[..., None] + grain[..., None] * .14 - seep[..., None] - crack[..., None] * .35)
    a = a * (1 - frost[..., None] * .7) + np.array([.82, .86, .92]) * frost[..., None] * .7
    r = np.clip(.9 + grain * .05 - frost * .25, 0, 1)
    h = grain * .6 + band * .35 - crack * 1.2
    return np.clip(a, 0, 1), r, h


def wood(seed=9, col=0x7A5638, grey=.45):
    """Bare outdoor wood gone silver-grey in the weather, deep grain, and splits along it."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    grain = nz(3, 140) * .6 + nz(8, 260) * .4
    ring = np.sin(grain * 18) * .5 + .5
    split = _cracks(rng, N, 14, 160, 1.0, wander=.02, along=0)
    c = _hex(col); silver = np.array([.55, .53, .5])
    w = np.clip(nz(3) * .4 + grey, 0, 1)
    base = c * (1 - w[..., None]) + silver * w[..., None]
    a = base * (1 + grain[..., None] * .15 - ring[..., None] * .12) * (1 - split[..., None] * .55)
    r = np.clip(.85 + ring * .06, 0, 1)
    h = grain * .4 - ring * .25 - split
    return np.clip(a, 0, 1), r, h


def metal(col, seed=11, rust=0.12):
    """Painted sheet metal (the drop box, lantern iron, the pole): orange-peel paint, scratches through to grey steel,
    and rust blooming from the chips and running down."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    peel = nz(120) * .5
    scr = _cracks(rng, N, 60, 40, .7, wander=.01)
    chip = np.clip((nz(25) * .7 + nz(60) * .3 - (1 - rust * .9)) * 10, 0, 1)
    run = np.clip(nz(140, 3) - .2, 0, 1) * np.clip(nz(6) + .2, 0, 1) * rust
    fade = np.clip(nz(3) * .6 + .3, 0, 1) * .25
    p = _hex(col)[None, None, :] * (1 + peel[..., None] * .04)
    p = p + (np.array([.75, .76, .78]) - p) * fade[..., None] * .3
    a = p * (1 - scr[..., None]) + np.array([.55, .56, .58]) * scr[..., None]
    rc = np.array([.45, .24, .12]) * (1 + nz(80)[..., None] * .3)
    a = a * (1 - chip[..., None]) + rc * chip[..., None]
    a = a * (1 - run[..., None] * np.array([.15, .35, .5]))
    r = np.clip(.45 + fade * .3 + chip * .45 - scr * .2, 0, 1)
    h = peel * .15 - scr * .5 - chip * .3
    return np.clip(a, 0, 1), r, h


def steel(col, seed=15, polish=.3):
    """Brushed stainless (the diner): fine streaks along u, soft smudges and water marks, a few scuffs and small dents."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    brush = nz(2, 320) * .6 + nz(4, 140) * .4
    smudge = np.clip(nz(4) * .8 + .1, 0, 1)
    spot = np.clip(nz(30) - .55, 0, 1) * 3
    scuff = _cracks(rng, N, 25, 30, .6, wander=.02, along=0)
    dent = nz(12) * .5
    a = _hex(col)[None, None, :] * (1 + brush[..., None] * .06 - smudge[..., None] * .05 - spot[..., None] * .03 + scuff[..., None] * .08)
    r = np.clip(polish + brush * .06 + smudge * .12 + spot * .1 - scuff * .1, 0, 1)
    h = brush * .05 + dent * .12 - scuff * .2
    return np.clip(a, 0, 1), r, h


def terracotta(seed=13, col=0x9A5A3A):
    """An old clay pot: blotchy firing, white efflorescence crusting from the bottom up, and moss at the rim."""
    nz = Noise(seed)
    m = nz(5) * .6 + nz(30) * .4
    v = (np.arange(N) + .5) / N
    eff = np.clip((nz(10) * .6 + nz(40) * .3 + .5 - v[:, None] * 1.1) * 3, 0, 1)
    a = _hex(col)[None, None, :] * (1 + m[..., None] * .1)
    a = a * (1 - eff[..., None] * .25) + np.array([.82, .8, .76]) * eff[..., None] * .25
    return np.clip(a, 0, 1), np.clip(.9 + m * .04, 0, 1), m * .4 + eff * .3


def hardboard(col, seed=17, fibre=.5, scuff=.3):
    """Pressed board and card (pegboard, cartons, signboards): fine fibre speckle, soft mottling, a few scuffs and dents,
    and edge grime. `fibre` scales the speckle (cardboard is coarser than hardboard)."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    sp = (rng.random((N, N)) - .5) * fibre
    fine = nz(220) * .5 + nz(120) * .3
    mot = nz(5) * .6 + nz(14) * .4
    sc = _cracks(rng, N, int(30 * scuff), 30, .6, wander=.04)
    grime = np.clip(nz(2) * .6 + .1, 0, 1) * .5
    a = _hex(col)[None, None, :] * (1 + sp[..., None] * .12 + fine[..., None] * .06 + mot[..., None] * .07 - sc[..., None] * .1)
    a = a * (1 - grime[..., None] * .08) * np.array([1, .99, .97])
    r = np.clip(.78 + fine * .05 + sc * .1 + grime * .05, 0, 1)
    h = fine * .25 + sp * .2 - sc * .6 + nz(10) * .1
    return np.clip(a, 0, 1), r, h


def brickwork(seed=51, col=0x8E3A2C, mortar=0xC9C1B2, courses=16, per=5):
    """Old red brick in running bond (the town hall, Christian 2026-12-13): `courses` courses and `per` bricks a course
    over the tile, each brick its own shade (a few overburnt dark ones), soft-edged, pitted, the mortar recessed and
    frosted pale, and a little soot and white bloom washed down the wall."""
    nz = Noise(seed); rng = np.random.default_rng(seed + 1)
    v, u = np.mgrid[0:N, 0:N].astype(float) / N
    row = np.floor(v * courses).astype(int); fv = v * courses - row
    uu = u * per + .5 * (row % 2); col_i = np.floor(uu).astype(int) % per; fu = uu - np.floor(uu)
    shade = rng.uniform(.82, 1.12, (courses, per)); dark = rng.random((courses, per)) < .08
    tone = shade[row, col_i] * np.where(dark[row, col_i], .62, 1.0)
    jw, jh = .028 * per / 5, .085   # joint widths as fractions of a brick's length and height
    edge = np.minimum(np.minimum(fu, 1 - fu) / jw, np.minimum(fv, 1 - fv) / jh)
    brick = np.clip((edge - 1) * 2.5, 0, 1)   # 0 in the joint, 1 on the brick's face, a soft arris between
    grain = nz(160) * .5 + nz(60) * .5; pits = (rng.random((N, N)) > .985) * brick
    bloom = np.clip((nz(4, 10) - .45) * 2, 0, 1) * .25; soot = np.clip((nz(3, 18) - .45) * 2, 0, 1) * .18
    b_ = _hex(col)[None, None, :] * tone[..., None] * (1 + grain[..., None] * .07) * (1 - pits[..., None] * .35)
    m_ = _hex(mortar)[None, None, :] * (1 + grain[..., None] * .05)
    a = b_ * brick[..., None] + m_ * (1 - brick[..., None])
    a = a * (1 - soot[..., None]) + np.array([.86, .84, .8]) * bloom[..., None] * .35
    r = np.clip(.86 + grain * .05 + (1 - brick) * .06, 0, 1)
    h = brick * 1.0 + grain * .15 * brick - pits * .5
    return np.clip(a, 0, 1), r, h


def normal_map(h, k=1.6):
    gv = np.roll(h, -1, 0) - np.roll(h, 1, 0); gu = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    n = np.stack([-gu * k, -gv * k, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


# name: (maker, args, tile metres, bump strength). post_office.py swaps each flat material for its textured copy.
SPECS = {
    'CutRock': (rockface, dict(), 3.0, 2.2),   # the mountain road's rock cuts (build_road.py)
    'PoClapboard': (paint, dict(col=0xE9E4D6, under=0xC9C3B4, seed=21, chips=0.011, grime=.55), 1.4, 1.4),
    'PoClapEdge': (paint, dict(col=0xC6C1B5, under=0xA8A296, seed=22, chips=0.011, grime=.6), 1.4, 1.4),
    'PoNavy': (paint, dict(col=0x2E4064, under=0x8E93A0, seed=23, chips=0.013, grime=.35, chalk=.55, vertical=True), .9, 1.2),
    'PoRed': (paint, dict(col=0x8A2F2A, under=0xD8CFBF, seed=24, chips=0.016, grime=.3, chalk=.4, rough=.6), .7, 1.2),
    'PoCream': (paint, dict(col=0xEDE1C6, under=0xC9C3B4, seed=25, chips=0.010, grime=.4), 1.0, 1.2),
    'PoParapet': (paint, dict(col=0x78402E, under=0x9A8E82, seed=26, chips=0.013, grime=.55, chalk=.5), 1.2, 1.3),
    'PoConcrete': (concrete, dict(seed=27), 1.6, 1.0),
    'PoShingle': (shingles, dict(seed=28), 1.0, 1.4),
    'PoShingleDark': (shingles, dict(seed=29), 1.0, 1.4),
    'Stone': (stone, dict(seed=30), .7, 1.6),
    'StoneDark': (stone, dict(seed=31, col=0x6F6A64), .7, 1.6),
    'BenchWood': (wood, dict(seed=32, col=0x6E4A2E, grey=.35), .9, 1.6),
    'SledWood': (wood, dict(seed=33, col=0xA0703E, grey=.15), .9, 1.6),
    'MailBlue': (metal, dict(col=0x2E4A7A, seed=34, rust=0.10), .6, 1.0),
    'LanternIron': (metal, dict(col=0x2A2826, seed=35, rust=0.14), .4, 1.0),
    'Pole': (metal, dict(col=0xC9CDD2, seed=36, rust=0.06), .8, .8),
    'Terracotta': (terracotta, dict(seed=37), .6, 1.0),
    # the diner (town_map.py diner_bld)
    'DinerSteel': (steel, dict(col=0xB9BEC4, seed=41, polish=.3), 1.2, .8),
    'Chrome': (steel, dict(col=0xD8DCE0, seed=42, polish=.14), .8, .5),
    'DinerCream': (paint, dict(col=0xEFE6D2, under=0xB9BEC4, seed=43, chips=0.006, grime=.3, chalk=.25, rough=.55), 1.2, 1.0),
    'DinerRed': (paint, dict(col=0xB33A30, under=0xB9BEC4, seed=44, chips=0.006, grime=.25, chalk=.3, rough=.5), 1.0, 1.0),
    'DinerTeal': (paint, dict(col=0x2F8A86, under=0xB9BEC4, seed=45, chips=0.008, grime=.3, chalk=.35, rough=.45), 1.2, 1.0),
    'Brick': (concrete, dict(seed=46, col=0x8A3E2E), .5, 1.4),
    'Mortar': (concrete, dict(seed=47, col=0x6A625A), .8, 1.2),
    'BinGreen': (metal, dict(col=0x2E4A3E, seed=48, rust=0.08), .6, 1.0),
    # the hardware store (build_town.py build_shop style 'hardware'): its own navy, cream and orange, worn
    'HardwareSiding': (paint, dict(col=0x4C6577, under=0x5E7482, seed=51, chips=0.006, grime=.5), 1.4, 1.4),
    'HardwareLap': (paint, dict(col=0x3B4E5C, under=0xA8A296, seed=52, chips=0.012, grime=.55), 1.4, 1.4),
    'HardwareAwning': (paint, dict(col=0xC8662F, under=0xEFE3C8, seed=53, chips=0.01, grime=.4), 1.0, 1.0),
    'ShopTrim': (paint, dict(col=0xEFE3C8, under=0xA8A296, seed=54, chips=0.01, grime=.5), 1.2, 1.2),
    'ShopFloor': (wood, dict(seed=55, col=0x7A5234, grey=.05), .9, 1.6),
    'ShopWood': (wood, dict(seed=56, col=0x8A5A36, grey=.05), .9, 1.6),
    'PorchWood': (wood, dict(seed=57, col=0x7A5638, grey=.3), .9, 1.6),
    'Lumber': (wood, dict(seed=58, col=0xD9B47E, grey=.1), .9, 1.6),
    'Timber': (wood, dict(seed=59, col=0x5A3A26, grey=.25), .9, 1.6),
    'ShelfWood': (wood, dict(seed=60, col=0x9A6A40, grey=.05), .9, 1.6),
    # the hardware store's inside (Christian's screenshots: the pegboard and tools, the counter, register, buckets, signs)
    'Pegboard': (hardboard, dict(col=0x8E6A44, seed=61, fibre=.4), .6, 1.0),
    'SectionBoard': (paint, dict(col=0xEFE3C8, under=0x9A6A40, seed=62, chips=0.008, grime=.35), .8, 1.0),
    'HandleWood': (wood, dict(seed=63, col=0xC89B62, grey=0.0), .3, 1.2),
    'RegWood': (wood, dict(seed=64, col=0x5A3A26, grey=0.0), .4, 1.2),
    'ToolSteel': (steel, dict(col=0x9AA0A6, seed=65, polish=.28), .3, .8),
    'Galvanised': (steel, dict(col=0xA8AEB2, seed=66, polish=.4), .4, .9),
    'RegBrass': (steel, dict(col=0xC9A15A, seed=67, polish=.25), .3, .8),
    'RegBrassDark': (steel, dict(col=0x8A6A32, seed=68, polish=.35), .3, .8),
    'ToolRed': (metal, dict(col=0xB0302A, seed=69, rust=0.03), .3, .8),
    'LevelYellow': (metal, dict(col=0xE0B23A, seed=70, rust=0.02), .3, .8),
    'CaseFelt': (hardboard, dict(col=0x2E4A3E, seed=71, fibre=1.0, scuff=0), .4, .6),
    'Rope': (wood, dict(seed=72, col=0xC9B07A, grey=.1), .15, 1.6),
    'PriceCard': (hardboard, dict(col=0xF4EBD8, seed=73, fibre=.3), .3, .6),
    'CalPaper': (hardboard, dict(col=0xF2EAD6, seed=74, fibre=.3), .4, .6),
    'RunnerRed': (hardboard, dict(col=0x7A2A26, seed=75, fibre=1.2, scuff=.2), .6, .8),
    # the record shop (build_town.py records_inside)
    'RecWall': (paint, dict(col=0xE9E2D0, under=0xC9C3B4, seed=100, chips=0.004, grime=.35, chalk=.2), 1.2, 1.0),
    'BinWhite': (paint, dict(col=0xEDE8DC, under=0xB9B4A8, seed=101, chips=0.006, grime=.4, chalk=.15, rough=.55), .8, 1.0),
    'RecTileA': (hardboard, dict(col=0xE8E2D2, seed=102, fibre=.6, scuff=.6), .6, .6),
    'RecTileB': (hardboard, dict(col=0xA8A69E, seed=103, fibre=.6, scuff=.6), .6, .6),
    'CashierYellow': (paint, dict(col=0xF2C230, under=0xEFE3C8, seed=104, chips=0.006, grime=.3), .6, 1.0),
    'GenreCard': (hardboard, dict(col=0xE0B23A, seed=105, fibre=.3), .4, .6),
    'TurntableWood': (wood, dict(seed=106, col=0x5A3A26, grey=0.0), .4, 1.2),
    **{'Cover%06X' % c: (hardboard, dict(col=c, seed=110 + k, fibre=.25, scuff=.25), .35, .6)
       for k, c in enumerate((0xD9534F, 0xE0A23A, 0x2E4E6E, 0x4FA3A5, 0x1C1A1C, 0xF4E8D4, 0x6B4C6F, 0x7FA35A, 0xC0392B, 0x3F8C86, 0xE07A2E, 0x8A6A9A))},
    **{'Toolbox%06X' % c: (metal, dict(col=c, seed=76 + k, rust=0.06), .4, 1.0) for k, c in enumerate((0xB0302A, 0x3F7F4A))},
    **{'Carton%06X' % c: (hardboard, dict(col=c, seed=80 + k, fibre=.9, scuff=.5), .5, 1.0)
       for k, c in enumerate((0xC9A46A, 0xB88A52, 0xE0C890, 0xD8C8A8, 0xC0392B, 0xE0B23A))},
    **{'Can%06X' % c: (paint, dict(col=c, under=0xA8AEB2, seed=90 + k, chips=0.006, grime=.3, chalk=.2, rough=.55), .3, .8)
       for k, c in enumerate((0xC0392B, 0x2E5A8C, 0xE0B23A, 0x3F7F4A, 0xEFE3C8, 0x6B4C6F, 0xD9772E, 0x4C6577))},
    # the coffee shop (town_map.py cafe_bld): butter clapboard, slate-blue trim, dark oak inside, copper and brass
    'CafeSiding': (paint, dict(col=0xE6CF84, under=0xC9C3B4, seed=110, chips=0.009, grime=.45), 1.4, 1.4),
    'CafeTrim': (paint, dict(col=0x5E7A8E, under=0xD8D2C4, seed=111, chips=0.012, grime=.4, chalk=.4, vertical=True), .9, 1.2),
    'CafeSash': (paint, dict(col=0xF2EEE4, under=0xA8A296, seed=112, chips=0.008, grime=.35), .6, 1.0),
    'CafeDoor': (wood, dict(seed=113, col=0xA2552C, grey=0.0), .5, 1.4),
    'CafeFloor': (wood, dict(seed=114, col=0x5E3E26, grey=.05), .9, 1.6),
    'CafeOak': (wood, dict(seed=115, col=0x4A2E1C, grey=0.0), .7, 1.4),
    'CafeTable': (wood, dict(seed=116, col=0x3E2618, grey=0.0), .5, 1.2),
    'CafeWall': (paint, dict(col=0xE9D9A8, under=0xC9C3B4, seed=117, chips=0.003, grime=.3, chalk=.2), 1.2, 1.0),
    'CafeTin': (paint, dict(col=0xEFE6CF, under=0xB9B4A8, seed=118, chips=0.004, grime=.35, chalk=.2, rough=.5), .6, .6),
    'CafeCopper': (steel, dict(col=0xB8693C, seed=119, polish=.22), .4, .8),
    'CafeBrass': (steel, dict(col=0xC9A052, seed=120, polish=.2), .4, .8),
    'CafeChalk': (hardboard, dict(col=0x2B2E2C, seed=121, fibre=.4, scuff=.8), .8, .8),
    # Hollis Oil & Gas (gas_station.py): white clapboard, signal red, the pumps' enamel, a stained forecourt
    'GasClapboard': (paint, dict(col=0xECE7DA, under=0xC9C3B4, seed=130, chips=0.010, grime=.5), 1.4, 1.4),
    'GasClapEdge': (paint, dict(col=0xCFC9BC, under=0xA8A296, seed=131, chips=0.012, grime=.55), 1.4, 1.4),
    'GasTrim': (paint, dict(col=0xF2EEE4, under=0xA8A296, seed=132, chips=0.008, grime=.4), .9, 1.2),
    'GasRed': (paint, dict(col=0xB52F27, under=0xD8CFBF, seed=133, chips=0.010, grime=.3, chalk=.35, rough=.55), .9, 1.1),
    'GasPumpRed': (metal, dict(col=0xC2322A, seed=134, rust=0.04), .5, .9),
    'GasPumpCream': (metal, dict(col=0xEFE6D0, seed=135, rust=0.03), .5, .9),
    'GasBlue': (metal, dict(col=0x2D5A8E, seed=136, rust=0.05), .5, .9),
    'GasSignGreen': (metal, dict(col=0x2F5E3E, seed=137, rust=0.06), .5, .9),
    'GasYellow': (paint, dict(col=0xE0B23A, under=0xA9A59D, seed=138, chips=0.03, grime=.5, chalk=.3, rough=.6), .6, 1.0),
    # the ice cream parlour (town_map.py icecream_bld)
    'IceStucco': (paint, dict(col=0xF1E8D6, under=0xC9C3B4, seed=140, chips=0.006, grime=.45, chalk=.25), 1.4, 1.4),
    'IceRed': (paint, dict(col=0xB8322B, under=0xEFE3C8, seed=141, chips=0.008, grime=.3, chalk=.3, rough=.5), 1.0, 1.0),
    'IceMint': (paint, dict(col=0x9FD9C2, under=0xEFE3C8, seed=142, chips=0.004, grime=.25, chalk=.2, rough=.55), 1.2, 1.0),
    'IceMintDark': (paint, dict(col=0x7FBFA6, under=0xEFE3C8, seed=143, chips=0.004, grime=.3, rough=.55), .8, 1.0),
    'IceWhiteTop': (paint, dict(col=0xF4F1EA, under=0xC9C3B4, seed=144, chips=0.002, grime=.15, rough=.35), 1.0, .8),
    'IceTileBlack': (hardboard, dict(col=0x1E1D20, seed=145, fibre=.3, scuff=.5), .6, .6),
    'IceTileWhite': (hardboard, dict(col=0xEDEBE4, seed=146, fibre=.3, scuff=.6), .6, .6),
    'IceSteel': (steel, dict(col=0xB9BEC4, seed=147, polish=.3), 1.0, .8),
    'IceChrome': (steel, dict(col=0xDDE1E5, seed=148, polish=.12), .6, .5),
    'IceCeiling': (paint, dict(col=0xF2F0EA, under=0xC9C3B4, seed=149, chips=0.002, grime=.2), 1.2, 1.0),
    'IceBoard': (hardboard, dict(col=0xF3E6C8, seed=150, fibre=.3), .6, .8),
    'IcePicnicRed': (paint, dict(col=0xB8322B, under=0x8A6A4A, seed=151, chips=0.014, grime=.4, chalk=.3), .9, 1.0),
    'IcePicnicWhite': (paint, dict(col=0xEDE8DC, under=0x8A6A4A, seed=152, chips=0.014, grime=.45), .9, 1.0),
    'IceChalk': (hardboard, dict(col=0x2B2E2C, seed=153, fibre=.4, scuff=.8), .8, .8),
    'GasBoard': (paint, dict(col=0xEFE3C4, under=0xA8A296, seed=139, chips=0.010, grime=.35, chalk=.3), 1.0, 1.1),
    'GasConcrete': (concrete, dict(seed=140, col=0xA9A59D), 1.8, 1.0),
    'GasBlock': (concrete, dict(seed=141, col=0xE4DDCB), 1.2, 1.1),
    'GasFoundation': (concrete, dict(seed=142, col=0x8E8A84), 1.0, 1.1),
    'GasShingle': (shingles, dict(seed=143), 1.0, 1.4),
    # the bakery (town_map.py bakery_bld): cream clapboard, rose trim, oak and brick inside
    'BakeSiding': (paint, dict(col=0xEDE0C6, under=0xC9C3B4, seed=130, chips=0.009, grime=.45), 1.4, 1.4),
    'BakeTrim': (paint, dict(col=0xC2707E, under=0xD8D2C4, seed=131, chips=0.012, grime=.4, chalk=.4, vertical=True), .9, 1.2),
    'BakeSash': (paint, dict(col=0xF6F1E6, under=0xA8A296, seed=132, chips=0.008, grime=.35), .6, 1.0),
    'BakeDoor': (wood, dict(seed=133, col=0x9A4656, grey=0.0), .5, 1.4),
    'BakeOak': (wood, dict(seed=134, col=0x6E4A30, grey=0.0), .7, 1.4),
    'BakeBeam': (wood, dict(seed=135, col=0x5A3C26, grey=.05), .9, 1.6),
    'BakeWall': (paint, dict(col=0xF1E6CE, under=0xC9C3B4, seed=136, chips=0.003, grime=.3, chalk=.2), 1.2, 1.0),
    'BakeBead': (paint, dict(col=0xC98490, under=0xD8D2C4, seed=137, chips=0.004, grime=.3, chalk=.25, vertical=True), .8, 1.0),
    'BakeBrick': (concrete, dict(seed=138, col=0x9A4A34), .5, 1.4),
    'BakeChalk': (hardboard, dict(col=0x2B2E2C, seed=139, fibre=.4, scuff=.8), .8, .8),
    # the grocery (town_map.py grocery_bld): mustard clapboard, green trim, oak and sage plaster inside
    'GroSiding': (paint, dict(col=0xD8B76A, under=0xC9C3B4, seed=150, chips=0.009, grime=.45), 1.4, 1.4),
    'GroTrim': (paint, dict(col=0x3E6A48, under=0xD8D2C4, seed=151, chips=0.012, grime=.4, chalk=.4, vertical=True), .9, 1.2),
    'GroSash': (paint, dict(col=0xF2ECDC, under=0xA8A296, seed=152, chips=0.008, grime=.35), .6, 1.0),
    'GroDoor': (wood, dict(seed=153, col=0x2F5A3C, grey=0.0), .5, 1.4),
    'GroOak': (wood, dict(seed=154, col=0x6E4A30, grey=0.0), .7, 1.4),
    'GroTop': (wood, dict(seed=155, col=0x8A6038, grey=0.0), .7, 1.4),
    'GroShelf': (wood, dict(seed=156, col=0x8E6A44, grey=.05), .7, 1.4),
    'GroBeam': (wood, dict(seed=157, col=0x5A3C26, grey=.05), .9, 1.6),
    'GroWall': (paint, dict(col=0xC9D2B4, under=0xC9C3B4, seed=158, chips=0.003, grime=.3, chalk=.2), 1.2, 1.0),
    'GroBead': (paint, dict(col=0xEDE6D2, under=0xD8D2C4, seed=159, chips=0.004, grime=.3, chalk=.25, vertical=True), .8, 1.0),
    'GroChalk': (hardboard, dict(col=0x2B2E2C, seed=160, fibre=.4, scuff=.8), .8, .8),
    'LibAshlar': (stone, dict(seed=170, col=0xA8A39A), 1.6, 1.6),
    'LibAshlarFace': (stone, dict(seed=171, col=0xB4AFA6), 1.2, 1.6),
    'LibStoneTrim': (concrete, dict(seed=172, col=0xD2CCBE), 1.2, 1.2),
    'LibColumn': (paint, dict(col=0xE8E2D4, under=0xB4AFA6, seed=173, chips=0.006, grime=.4, chalk=.3, vertical=True), 1.0, 1.0),
    'LibDoor': (wood, dict(seed=174, col=0x5A3420, grey=0.0), .5, 1.4),
    'LibOak': (wood, dict(seed=175, col=0x7A5232, grey=0.0), .7, 1.4),
    'LibOakDark': (wood, dict(seed=176, col=0x4A3020, grey=0.0), .7, 1.4),
    'LibFloor': (wood, dict(seed=177, col=0x8A6038, grey=.05), .9, 1.6),
    'LibPlaster': (paint, dict(col=0xE8DFC8, under=0xC9C3B4, seed=178, chips=0.002, grime=.25, chalk=.2), 1.4, .8),
    'LibBeam': (wood, dict(seed=179, col=0x5A3C26, grey=.05), .9, 1.6),
    # the town hall (town_map.py townhall_bld): red brick, white limestone and painted trim, slate, a gilt dome
    'HallBrick': (brickwork, dict(seed=190), 1.2, 1.6),
    'HallLimestone': (concrete, dict(seed=191, col=0xE4DDCD), 1.2, 1.0),
    'HallWhite': (paint, dict(col=0xF1ECE0, under=0xC9C3B4, seed=192, chips=0.004, grime=.35, chalk=.25, vertical=True), 1.0, .9),
    'HallSlate': (shingles, dict(seed=193), 1.0, 1.4),
    'HallDoor': (paint, dict(col=0x2E4A3E, under=0x8A7A66, seed=194, chips=0.006, grime=.3, rough=.5), .6, 1.0),
    'HallGold': (metal, dict(col=0xC9A04A, seed=195, rust=0.02), .8, .8),
    'HallStep': (concrete, dict(seed=196, col=0xCFC8B8), 1.0, 1.2),
    'HallMarbleWhite': (concrete, dict(seed=197, col=0xE6E1D6), .7, .7),
    'HallMarbleBlack': (concrete, dict(seed=198, col=0x34302E), .7, .7),
    'HallCork': (concrete, dict(seed=199, col=0xB08A5A), .5, .5),
    'LibSash': (paint, dict(col=0x3A2E26, under=0x8A7A66, seed=180, chips=0.008, grime=.3), .6, 1.0),
    # the arcade (arcade.py arcade_bld): blue corrugated metal, pink and purple enamel, dark walls inside, laminate cabinets
    'ArcBlue': (metal, dict(col=0x2F72B8, seed=210, rust=0.03), .6, 1.0),
    'ArcTrim': (steel, dict(col=0xD8DCE2, seed=211, polish=.3), .8, .8),
    'ArcPlinth': (concrete, dict(seed=212, col=0x6E6C6A), 1.0, 1.0),
    'ArcFrame': (steel, dict(col=0x26282E, seed=213, polish=.4), .6, .8),
    'ArcPink': (paint, dict(col=0xE0509A, under=0xD8D2C4, seed=214, chips=0.004, grime=.2, chalk=.15, rough=.45), .8, 1.0),
    'ArcPurple': (paint, dict(col=0x6A34B0, under=0xC9C3B4, seed=215, chips=0.004, grime=.2, chalk=.15, rough=.45), .8, 1.0),
    'ArcNavy': (metal, dict(col=0x1C2350, seed=216, rust=0.01), .6, .9),
    'ArcPavers': (concrete, dict(seed=217, col=0xA9A59D), 1.6, 1.0),
    'ArcWallIn': (paint, dict(col=0x1E1A36, under=0x34304A, seed=218, chips=0.002, grime=.2, chalk=.1), 1.4, 1.0),
    'ArcCeiling': (hardboard, dict(col=0x34343E, seed=219, fibre=.6), .6, .6),
    'ArcCab0': (hardboard, dict(col=0x1E1E24, seed=220, fibre=.2, scuff=.5), .6, .8),
    'ArcCab1': (hardboard, dict(col=0xC8382E, seed=221, fibre=.2, scuff=.5), .6, .8),
    'ArcCab2': (hardboard, dict(col=0x2E5FB8, seed=222, fibre=.2, scuff=.5), .6, .8),
    'ArcCab3': (hardboard, dict(col=0xE6B83A, seed=223, fibre=.2, scuff=.5), .6, .8),
    'ArcCab4': (hardboard, dict(col=0x3E9A4E, seed=224, fibre=.2, scuff=.5), .6, .8),
    'ArcCab5': (hardboard, dict(col=0x7A3FB0, seed=225, fibre=.2, scuff=.5), .6, .8),
    'ArcCab6': (wood, dict(seed=226, col=0x8A5A34, grey=0.0), .5, 1.0),
    'ArcClawYellow': (paint, dict(col=0xF2C21E, under=0xD8D2C4, seed=227, chips=0.006, grime=.25, chalk=.15, rough=.4), .8, 1.0),
    # the church (church.py): white lap siding and trim, cream plaster, oak, a stone base, a standing-seam roof, red steps
    'ChurchSiding': (paint, dict(col=0xEFECE4, under=0xC9C3B4, seed=230, chips=0.004, grime=.35, chalk=.3), 1.2, 1.0),
    'ChurchTrim': (paint, dict(col=0xF7F5EF, under=0xC9C3B4, seed=231, chips=0.004, grime=.3, chalk=.25), .8, .8),
    'ChurchPlaster': (paint, dict(col=0xF1EBDD, under=0xD6CFBE, seed=232, chips=0.001, grime=.15, chalk=.15), 1.4, 1.0),
    'ChurchOak': (wood, dict(seed=233, col=0x6A4226, grey=0.0), .6, 1.2),
    'ChurchOakDark': (wood, dict(seed=234, col=0x3E2616, grey=0.0), .6, 1.2),
    'ChurchFloor': (wood, dict(seed=235, col=0x8A6038, grey=.05), .9, 1.6),
    'ChurchStone': (stone, dict(seed=236, col=0x9A958C), 1.2, 1.2),
    'ChurchRoof': (metal, dict(col=0x5C636C, seed=237, rust=0.05), .8, 1.0),
    'ChurchStepRed': (paint, dict(col=0x9A2E26, under=0x7A6A5A, seed=238, chips=0.01, grime=.4, chalk=.2), .8, .8),
    'ChurchDoor': (paint, dict(col=0x8E2A26, under=0x5A3420, seed=239, chips=0.004, grime=.25, chalk=.15, rough=.5), .6, 1.0),
    'ChurchCarpet': (hardboard, dict(col=0x7A1E24, seed=240, fibre=.9, scuff=.2), .5, .5),
    'ChurchApse': (wood, dict(seed=241, col=0x7A5232, grey=0.0), .7, 1.4),
}


def make(name):
    f, kw, tile, k = SPECS[name]
    a, r, h = f(**kw)
    return a, r, normal_map(h, k), tile


if __name__ == '__main__':   # preview sheets: python po_textures.py <dir>
    import os, sys
    from PIL import Image
    out = sys.argv[1]
    for nm in SPECS:
        a, r, nrm, _ = make(nm)
        sheet = np.concatenate([a, np.repeat(r[..., None], 3, -1), nrm], 1)[::-1]   # rows top-down for the PNG
        Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, nm + '.png'))
        print(nm)
