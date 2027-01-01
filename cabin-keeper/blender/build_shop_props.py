"""
Clay props for the inside of Maplewood Falls' stores: each shop's own stock, tools of the trade, things left mid-use and
something of whoever works there (data/town_folk.gd). The look is the Tripo townsfolk's; clay_kit.py makes it.

  blender.exe -b --factory-startup --python build_shop_props.py -- <shop>[,<shop>...] [--out <dir>]

Writes <out>/props_<shop>.glb (default godot/assets/models), laid out in the shop's own space, so its scene just holds it as
`Props`: one mesh, `NoColClay` (one draw), and for each thing on the floor a plain hull, `Block_<prop>`, that Godot imports as a
collider only. Shops can build side by side, one Blender each.
Props are set down on the shop's real model (town_<shop>.glb): put() drops one onto whatever is under it, hang() pushes one
against the wall. Each is then tested against the shop and its neighbours; the build prints CLASH or LOOSE and exits 1 if
one is in something or stands on air. Prop space: front -Y, up Z. Shop space (x, z, heights): the game's, front wall z 0.
"""
import bmesh, bpy, math, os, random, sys, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
from mathutils import Euler
from mathutils.bvhtree import BVHTree
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
MODELS = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
OUT = A[A.index('--out') + 1] if '--out' in A else MODELS

# ---------------------------------------------------------------- the pieces props share
WOOD, WOOD_D, OAK, OAK_D = 0x8A5A34, 0x5C3A20, 0xC08E58, 0x94663A
CREAM, INK, BRASS, STEEL, STEEL_D = 0xEFE3C8, 0x2E2620, 0xC99A45, 0x9AA0A2, 0x6C7276
LEAF, LEAF_D, STRAW, STRAW_D = 0x5F8A44, 0x3E6430, 0xC79A5A, 0x8E6434
def wood(axis=0): return grain(WOOD, WOOD_D, axis)
def oak(axis=0): return grain(OAK, OAK_D, axis)
def mug(c, at, col, r=.042, h=.088, drink=0x3A2014, az=0, band=None, txt=None, ink=INK):
    with c.at(at, az=az):
        c.cup((0, 0, 0), r, h, col, wall=.007, r0=r * .9, fill=drink, level=.82)
        c.torus((r + .004, 0, h * .5), h * .27, .0068, col, axis=1, arc=lambda x, z: -x - .012)
        if band: c.torus((0, 0, h * .24), r * .93, .0035, band, flat=2.0)
        if txt: c.text(txt, (0, -r * .97, h * .55), .017, ink, th=.004)
def plate(c, at, r, col, rim=None):
    c.lathe([(0, .002), (r * .6, .002), (r - .002, r * .16), (r - .006, r * .16 + .004), (r * .58, .008), (0, .008)], col, at, .0025)
    if rim: c.torus((at[0], at[1], at[2] + r * .16 + .002), r - .004, .0032, rim)
def basket(c, at, rx, ry, h, col=STRAW, dark=STRAW_D, rows=7, n=26, wall=.009, handle=0.0, flare=.16):
    with c.at(at):
        def shell(x, y, z):
            s = 1 - flare + flare * z / h; t = np.arctan2(y / ry, x / rx); q = (np.hypot(x / rx, y / ry) / s - 1) * min(rx, ry) * s
            w = .0032 * np.sin(t * n) * np.sign(np.sin(z / h * pi * rows)) - .003 * np.abs(np.cos(z / h * pi * rows))
            return smax(smax(np.abs(q) - wall * .5 - w, z - h, .004), -z, .004)
        def tone(x, y, z):
            t = np.arctan2(y / ry, x / rx); return mix(paint(len(x), col), dark, .55 * ss(np.sin(t * n) * np.sign(np.sin(z / h * pi * rows)), .3, -.6) + .35 * np.abs(np.cos(z / h * pi * rows)) ** 6)
        c.P(shell, tone, (-rx - .015, rx + .015, -ry - .015, ry + .015, 0, h), .002)
        c.P(lambda x, y, z: smax((np.hypot(x / rx, y / ry) - (1 - flare)) * min(rx, ry), np.abs(z - .006) - .006, .002), dark, (-rx, rx, -ry, ry, 0, .012))
        T = [(rx * math.cos(a), ry * math.sin(a), h) for a in np.linspace(0, tau, 25)]
        c.line(T, .0085, lambda x, y, z: mix(paint(len(x), col), dark, .5 * ss(np.sin(np.arctan2(y, x) * n * 1.5 + z * 400), 0, 1)), n=1)
        if handle: c.line([(-rx, 0, h), (-rx * .8, 0, h + handle * .72), (0, 0, h + handle), (rx * .8, 0, h + handle * .72), (rx, 0, h)], .008, lambda x, y, z: mix(paint(len(x), col), dark, .6 * ss(np.sin(x * 260 + z * 260), 0, 1)))
BW, BD, BH, BF = .152, .104, .130, .16   # Pruitt's basket inside: half its floor, how deep, how much the walls lean out (three stand in one another)
def splint(x, y, z, s=.0217):   # flat strips woven over and under: how far this one stands out, which way it runs, how near its edge
    side = np.abs(x) - BW > np.abs(y) - BD; u = np.where(side, y, x) / s; v = z / .0186; i, j = np.floor(u + .5), np.floor(v); over = (i + j) % 2 == 0
    e = np.where(over, np.abs(v - j - .5), np.abs(u - i)) * 2; across = np.where(over, np.abs(u - i), np.abs(v - j - .5)) * 2; return np.cos(across * math.pi / 2), over, e, j
def market_basket(c, h, lean=0):   # Pruitt's own (Kevin, 2026-12-26): a market basket of woven ash splints, a green band round it, a bent handle high over what lies in it. lean: its handle laid over to one side, degrees
    RED = 0xA8412F; T = .0052; tone = [0xD9B177, 0xCDA164, 0xE0BC86, 0xC4975A]
    def wall(x, y, z): g = BF * np.clip(z, 0, BH); q = np.hypot(np.maximum(np.abs(x) - (BW + g - .030), 0), np.maximum(np.abs(y) - (BD + g - .030), 0)); return q + np.minimum(np.maximum(np.abs(x) - (BW + g - .030), np.abs(y) - (BD + g - .030)), 0) - .030
    name = word("PRUITT'S", .0190, os.path.join(HERE, 'fonts', FONTS['round']))   # painted flat on the side, nothing stands out (Kevin, 2026-12-26)
    def sign(x, y, z): return (y < -BD) * ss(-rbox(x, np.zeros_like(x), z, (0, 0, .0560), (.066, 1, .0190), .006), -.0008, .0008)
    def d(x, y, z):
        w = splint(x, y, z)[0] * (1 - sign(x, y, z)); o = wall(x, y, z); fl = np.cos(((x / .0217 + .5) % 1 - .5) * math.pi) * .5 + np.cos(((y / .0217 + .5) % 1 - .5) * math.pi) * .5
        shell = np.abs(o - T / 2) - T / 2 - .0014 * w; return smin(smax(shell, np.abs(z - BH / 2) - BH / 2, .001), smax(o - T * .6, np.abs(z - .004) - .0036 - .0010 * fl, .001), .002)
    def col(x, y, z):
        w, over, e, j = splint(x, y, z); k = (np.floor(np.where(over, z / .0186, x / .0217 + y / .0217)) % 4).astype(int); q = sum(paint(len(x), t) * (k == i).reshape(-1, 1) for i, t in enumerate(tone))
        q = mix(q, 0x3E7A55, .92 * over * (j == 4)); f = np.where(z < .010, 0, 1); q = mix(mix(q, 0x7E5528, .75 * f * ss(e, .70, 1.0)), 0x9A6E3A, .35 * ss(noise(x * .3, y * .3, z * 2, 190), .1, 1))
        t = sign(x, y, z); return mix(q * (1 - t[:, None]) + lumpy(CREAM, 0xDCCBA0, .4, 60)(x, y, z) * t[:, None], RED, t * (1 - ss(name(x, z - .0560), -.0003, .0005)))
    c.P(d, col, (-.188, .188, -.140, .140, -.004, BH + .003), .001)
    ash = lambda x, y, z: mix(lumpy(0xB98546, 0x8F6030, .5, 26)(x, y, z), 0x74491F, .3 * ss(noise(x * .4, y * .4, z * 3, 150), .1, 1))
    c.P(lambda x, y, z: smax(np.abs(wall(x, y, np.full_like(z, BH - .008)) - T / 2) - .0068, np.abs(z - BH + .006) - .0088, .003), ash, (-.192, .192, -.144, .144, BH - .018, BH + .006), .001)   # the rim, one bent strip inside and one out
    for s in (1, -1):   # and the lashing that holds the handle
        for k in (-1, 1): c.rod((s * .1840, k * .016, BH - .020), (s * .1840, -k * .016, BH + .006), .0030, 0xE6D3A8)
    A = [(.1862, .096), (.1885, .130), (.1930, .205), (.176, .262), (.132, .304), (.070, .326), (0, .332)]; line = np.array(curve([(x, z) for x, z in A] + [(-x, z) for x, z in A[-2::-1]], 6))
    def hoop(x, y, z):
        q = np.full(np.shape(x), 9.); P = np.stack([x, z], -1)
        for a, b in zip(line[:-1], line[1:]): t = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); q = np.minimum(q, np.linalg.norm(P - a - t[..., None] * (b - a), axis=-1))
        return smax(q - .0036, np.abs(y) - np.where(np.abs(x) < .066, .0080, .0115), .003)
    up = lambda f: lambda x, y, z: f(x, y, z + .110)
    with h.at((0, 0, .110), ax=lean):
        h.P(up(hoop), up(ash), (-.202, .202, -.016, .016, -.024, .232), .001)
        h.P(up(lambda x, y, z: smax(np.hypot(y, z - .332 + .0045 * (x / .055) ** 2) - .0122 - .0010 * np.abs(np.sin(x * 420)), np.abs(x) - .058, .003)), lumpy(0x3E7A55, 0x28573A, .5, 90), (-.062, .062, -.017, .017, .198, .240), .002)   # wound with green cord where you hold it
def crate(c, at, w, d, h, slats=3, txt=None, ink=0x7A2E22, col=None):   # a slatted box, open on top; hollow above its floor
    t = .012; col = col or oak(0)
    with c.at(at):
        c.box((0, 0, 0), (w, d, t), col, .004)
        g = h / slats
        for i in range(slats):
            for s in (1, -1):
                c.box((0, s * (d / 2 - t / 2), t * .4 + i * g + .004), (w, t, g - .010), col, .004)
                c.box((s * (w / 2 - t / 2), 0, t * .4 + i * g + .004), (t, d - t, g - .010), oak(1), .004)
        for sx in (1, -1):
            for sy in (1, -1): c.box((sx * (w / 2 - t * 1.4), sy * (d / 2 - t * 1.4), 0), (.022, .022, h), oak(2), .004)
        if txt: c.text(txt, (0, -d / 2 - .001, t * .4 + (slats // 2 + .5) * g), min(.05, h * .3), ink, th=.003)
def leaf(c, at, L, W, az, tilt, col=LEAF, dark=LEAF_D, bend=.0):   # from `at` outwards, rising `tilt` degrees, drooping by bend
    with c.at(at, az=az):
        with c.at(ax=-tilt):
            def d(x, y, z):
                v = np.clip(-y / L, 0, 1); w = W * np.sin(np.clip(v, 0, 1) ** .75 * pi) ** .8 * .5 + .001; zz = z + bend * L * v * v
                return np.maximum(np.sqrt((x / np.maximum(w, 1e-4)) ** 2 + (zz / .005) ** 2) - 1, 0) * .004 + np.minimum(np.abs(x) - w, 0) * .0 + np.maximum(np.maximum(-y - L, y), 0) - .0022 + .0012 * np.exp(-(x / .002) ** 2)
            c.P(d, lambda x, y, z: mix(mix(paint(len(x), col), dark, .5 * ss(-y / L, .4, 0)), 0xA9BF6A, .35 * np.exp(-(x / .003) ** 2)), (-W / 2 - .006, W / 2 + .006, -L - .004, .004, -abs(bend) * L - .008, .010 + max(-bend, 0) * L), .002)
def pot(c, at, r, h, col=0xB5623C, dark=0x8A4428, soil=0x3A281C):
    c.lathe([(0, 0), (r * .72, 0), (r * .94, h * .78), (r * 1.06, h * .78), (r * 1.08, h), (r * .92, h), (r * .9, h * .8), (0, h * .8)], lumpy(col, dark, .4, 38), at, .003)
    c.cyl((at[0], at[1], at[2] + h * .6), r * .93, h * .3, lumpy(soil, 0x20150E, .6, 160), .003)
def book(c, at, w, d, t, col, az=0, page=CREAM, band=BRASS):
    with c.at(at, az=az):
        c.box((0, 0, 0), (w, d, t * .16), col, .002); c.box((0, 0, t * .84), (w, d, t * .16), col, .002); c.box((-w / 2 + .004, 0, 0), (.009, d, t), col, .004)
        c.box((.003, 0, t * .12), (w - .012, d - .012, t * .76), stripes(page, 0xCFC0A0, .003, 2), .001)
        if band:
            for s in (1, -1): c.box((-w / 2 + .001, s * d * .3, t * .05), (.007, .008, t * .9), band, .002)
def pencil(c, p, q, col=0xD8A23A, r=.0042):
    p, q = np.array(p, float), np.array(q, float); u = (q - p) / np.linalg.norm(q - p)
    c.rod(p, q, r, col, k=.0008); c.rod(q, q + u * .012, r, 0xE2C296, .0012, k=.0008); c.rod(p, p - u * .008, r * 1.05, 0xC9685A, k=.0008)
def jar(c, at, r, h, col, lid, txt=None, ink=INK, label=CREAM, cloth=False):
    c.lathe([(0, 0), (r, 0), (r, h * .74), (r * .78, h * .86), (r * .78, h * .9), (0, h * .9)], col, at, .004)
    if label: c.P(lambda x, y, z: smax(np.abs(np.hypot(x - at[0], y - at[1]) - r - .004) - .0016, smax(np.abs(x - at[0]) - r * .72, np.abs(z - at[2] - h * .38) - h * .2, .003), .001), label, (at[0] - r * .8, at[0] + r * .8, at[1] - r - .008, at[1], at[2] + h * .1, at[2] + h * .66), .0008)
    if txt: c.text(txt, (at[0], at[1] - r - .006, at[2] + h * .38), min(.02, h * .16), ink, th=.003)
    if cloth:
        c.P(lambda x, y, z: smax(np.hypot(x - at[0], y - at[1]) - (r * .92 + .010 * np.sin(np.arctan2(y - at[1], x - at[0]) * 9) + (at[2] + h * .98 - z) * .5), np.abs(z - at[2] - h * .89) - h * .10, .006), check(CREAM, lid, .022), (at[0] - r * 1.4, at[0] + r * 1.4, at[1] - r * 1.4, at[1] + r * 1.4, at[2] + h * .78, at[2] + h), .002)
        c.torus((at[0], at[1], at[2] + h * .86), r * .86, .004, 0xB33A2E)
    else: c.cyl((at[0], at[1], at[2] + h * .86), r * .86, h * .14, lid, .004)
def bottle(c, at, r, h, col, cap_, label=None):
    c.lathe([(0, 0), (r, 0), (r, h * .55), (r * .42, h * .74), (r * .42, h * .92), (0, h * .92)], col, at, .004); c.cyl((at[0], at[1], at[2] + h * .9), r * .5, h * .1, cap_, .003)
    if label: c.lathe([(0, 0), (r + .0015, 0), (r + .0015, h * .28), (0, h * .28)], label, (at[0], at[1], at[2] + h * .14), .001, k=.0006)
def cloth(c, at, w, d, col, az=0, th=.007, wave=.008, f=26):   # a rag or towel, laid down in soft waves
    with c.at(at, az=az):
        c.P(lambda x, y, z: smax(smax(np.abs(z - th - wave - wave * noise(x, y, 0 * z, f)) - th * .5, np.abs(x + .008 * np.sin(y * 34)) - w / 2, .004), np.abs(y + .008 * np.sin(x * 31)) - d / 2, .004), col, (-w / 2 - .01, w / 2 + .01, -d / 2 - .01, d / 2 + .01, 0, th * 2 + wave * 2), .002)
def yarn(c, at, r, col, dark): c.P(lambda x, y, z: ell(x, y, z, at, (r, r, r)) - .0028 * np.sin((x - at[0]) * 520 * .04 / r + 6 * np.sin((y - at[1]) * 30) + (z - at[2]) * 260 * .04 / r), lambda x, y, z: mix(paint(len(x), col), dark, .5 * ss(np.sin((x - at[0]) * 520 * .04 / r + 6 * np.sin((y - at[1]) * 30) + (z - at[2]) * 260 * .04 / r), .2, -.8)), sum(((v - r - .004, v + r + .004) for v in at), ()), .002)
def mitten(c, at, col, cuff, az=0, ax=0, s=1.0):   # lying on its back, fingers toward -Y
    with c.at(at, az=az, ax=ax):
        c.ball((0, -.045 * s, .016 * s), (.036 * s, .055 * s, .016 * s), col); c.rod((.028 * s, -.012 * s, .015 * s), (.050 * s, -.045 * s, .015 * s), .013 * s, col, k=.008)
        c.box((0, .024 * s, 0), (.062 * s, .034 * s, .031 * s), stripes(cuff, CREAM, .012, 0), .011 * s)
def apple(c, at, r=.036, col=0xB8322A, blush=0xD9A441):
    c.lathe([(0, r * .2), (r * .5, 0), (r * .95, r * .6), (r, r * 1.2), (r * .62, r * 1.78), (r * .15, r * 1.62), (0, r * 1.5)], lumpy(col, blush, .5, 44), at, r * .12); c.line([(at[0], at[1], at[2] + r * 1.5), (at[0] + .003, at[1], at[2] + r * 2.2)], .0026, 0x4A3020)
def board(c, w, h, txts, back, ink, frame=None, th=.018, size=.05):   # a hung sign: its back on y 0
    c.box((0, -th / 2, 0), (w, th, h), back, .006)
    if frame:
        for s in (1, -1): c.box((s * (w / 2 - .008), -th * .7, 0), (.020, th * 1.4, h), frame, .005); c.box((0, -th * .7, (h - .020) if s > 0 else 0), (w, th * 1.4, .020), frame, .005)
    for i, t in enumerate(txts): c.text(t, (0, -th, h * (1 - (i + .5) / len(txts))), size, ink, th=.004)
def tin_scoop(c, at, az, grip):   # half pushed into what it scoops, handle up
    with c.at(at, az=az, ax=-24):
        c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (0, 0, 0), (.036, .056, .032))) - .0045, z - .004, .003), STEEL, (-.042, .042, -.062, .062, -.038, .008)); c.rod((0, .052, -.002), (0, .078, .0), .0065, STEEL); c.rod((0, .078, .0), (0, .140, .0), .0105, grip)
MAKE = {}
def prop(name, vox=.0028, tris=1200):
    def reg(f): MAKE[name] = (f, vox, tris); return f
    return reg

# ---------------------------------------------------------------- the grocery: Walt Pruitt, his produce and his niece Pip
@prop('leek_basket', .0026, 4600)
def _(c):
    basket(c, (0, 0, 0), .20, .14, .15, handle=.17)
    for i, (x, y, a) in enumerate([(-.12, .03, -14), (-.06, -.03, -8), (-.09, .07, -3)]):   # leeks
        with c.at((x, y, .06), ay=a, ax=8):
            c.rod((0, 0, 0), (0, 0, .17), .017, lambda x, y, z: mix(paint(len(x), 0xF0EDD6), 0x9CB86A, ss(z, .08, .18)), k=.002)
            for j, b in enumerate((-26, -8, 12, 28)): c.line([(0, 0, .16), (b * .0012, .006 * (j % 2), .24), (b * .0034, .01 * (j % 2), .31)], .012, 0x4F7A3C, .004)
    for i, (x, y, a, t) in enumerate([(.05, -.05, 20, -12), (.10, .0, 32, 4), (.04, .05, 12, 10), (.13, .05, 38, 10)]):   # carrots, tops up
        with c.at((x, y, .10), ay=a, ax=t):
            c.rod((0, 0, -.06), (0, 0, .07), .006, lumpy(0xE07A2C, 0xB85A1C, .5, 110), .019)
            for b in (-22, 0, 20, 8): c.line([(0, 0, .08), (b * .0010, .004, .12), (b * .0026, .010, .165)], .0052, lumpy(0x5E9040, 0x3E6A2C, .5, 160), .007)
@prop('squash_crate', .0032, 2800)
def _(c):
    crate(c, (0, 0, 0), .46, .32, .15, 2, 'SQUASH')
    def pumpkin(at, r, col, dk, sq=.78):
        c.P(lambda x, y, z: ell(x, y, z, (at[0], at[1], at[2] + r * sq), (r, r, r * sq)) + .10 * r * np.abs(np.sin(np.arctan2(y - at[1], x - at[0]) * 4.5)) ** 4 - .0, lambda x, y, z: mix(paint(len(x), col), dk, .6 * np.abs(np.sin(np.arctan2(y - at[1], x - at[0]) * 4.5)) ** 6), (at[0] - r, at[0] + r, at[1] - r, at[1] + r, at[2], at[2] + 2 * r * sq), .002)
        c.line([(at[0], at[1], at[2] + r * sq * 1.8), (at[0] + .008, at[1], at[2] + r * sq * 2 + .03), (at[0] + .028, at[1] - .006, at[2] + r * sq * 2 + .045)], .011, 0x7A7A3A, .008)
    pumpkin((-.12, -.02, .05), .098, 0xD9772B, 0xA8501A); pumpkin((.10, .05, .04), .088, 0x4F6F4A, 0x33502F, .72); pumpkin((.09, -.09, .06), .058, 0xE8C27A, 0xC08E3A, .7)
    c.ball((-.02, .10, .11), (.05, .045, .085), lumpy(0xDDB36A, 0xB88A44, .4, 40)); c.rod((-.02, .10, .17), (.02, .08, .25), .026, 0xDDB36A, .015, k=.02)
@prop('egg_hen', .0024, 2200)
def _(c):   # an egg crock shaped like a sitting hen, a few eggs beside it on a cloth
    c.lathe([(0, 0), (.095, 0), (.115, .03), (.118, .075), (0, .075)], lambda x, y, z: mix(paint(len(x), CREAM), 0x7C94A8, .8 * (np.abs(z - .058) < .008)), (0, 0, 0), .005, ribs=22, rib=.004, sq=.8)
    c.ball((.012, 0, .10), (.105, .078, .055), lumpy(0xC87A3C, 0x9A5424, .5, 70), k=.006, lump=.002)
    c.ball((-.078, 0, .165), (.034, .032, .04), 0xCB8040, k=.03); c.rod((-.055, 0, .11), (-.076, 0, .16), .044, 0xC87A3C, .032, k=.02)
    c.rod((-.112, 0, .163), (-.128, 0, .158), .008, 0xE2A93A, .002)
    for i in range(3): c.ball((-.092 + i * .017, 0, .204 - i * .004), (.012, .007, .015), 0xB8322A)
    c.ball((-.106, 0, .143), (.007, .006, .012), 0xB8322A)
    for s in (1, -1): c.ball((-.096, s * .026, .172), .0055, INK, k=.0008); c.ball((.025, s * .070, .112), (.056, .014, .034), lumpy(0xA8602C, 0x7E431C, .5, 90), k=.004)
    for a in (-24, 0, 24):
        with c.at((.095, 0, .125), ax=a, ay=30): c.ball((0, 0, .032), (.014, .012, .048), 0x8A4A22, k=.006)
    for x, y, h in ((.165, -.03, 0xE8D2B4), (.17, .035, 0xD8B28C), (.215, .0, 0xF0E4CE)): c.ball((x, y, .024), (.030, .023, .023), lumpy(h, 0xC09A70, .25, 120))
@prop('walt_lunch', .0018, 2000)
def _(c):   # Walt's mug, a cheese sandwich one bite in, his pencil and the order pad
    mug(c, (-.10, .03, 0), 0x5C7A4A, txt='WALT', ink=CREAM)
    plate(c, (.06, .02, 0), .085, CREAM, 0x5C7A4A)
    for i, (z, th, col, w) in enumerate(((.010, .018, 0xD9B07A, 1), (.028, .007, 0x7FA050, 1.12), (.035, .008, 0xE8B840, 1.06), (.043, .018, 0xD9B07A, 1))):
        c.P(lambda x, y, z_, z=z, th=th, w=w: smax(smax(poly2(x - .06, y - .02, [(-.055 * w, -.035 * w), (.055 * w, -.035 * w), (0, .055 * w)]) - .006, np.abs(z_ - z - th / 2) - th / 2, .004), .020 - np.hypot(x - .115, y + .018), .004), col if i != 1 else lumpy(0x7FA050, 0x4E7A34, .6, 140), (-.02, .14, -.04, .10, z, z + th), .001)
    with c.at((-.02, -.095, 0), az=8):
        c.box((0, 0, 0), (.10, .07, .010), 0xF4ECD6, .002); c.box((0, .031, .001), (.10, .012, .012), 0x5C7A4A, .002)
        for i in range(3): c.box((-.008 * i, .012 - i * .016, .008), (.066 - .016 * i, .0035, .0032), 0x7A7468, .0012)
    pencil(c, (.03, -.115, .014), (-.05, -.060, .016))
@prop('radio', .0024, 1700)
def _(c):   # the grocer's wireless
    c.P(lambda x, y, z: smax(poly2(x, z, [(-.15, 0), (.15, 0), (.15, .13), (.11, .19), (.05, .215), (-.05, .215), (-.11, .19), (-.15, .13)]) - .012, np.abs(y) - .065, .014), grain(0x9A5E34, 0x6A3A1E, 0, 70), (-.165, .165, -.07, .07, -.012, .23))
    c.P(lambda x, y, z: smax(np.hypot(x, z - .135) - .058, np.abs(y + .064) - .005, .003) - .0022 * np.abs(np.sin(x * 190)), stripes(0xD8BE8C, 0xA88A54, .0165, 0), (-.062, .062, -.074, -.056, .07, .20))
    c.box((0, -.066, .030), (.16, .008, .034), 0xF2E2B0, .004); c.box((.022, -.071, .032), (.005, .005, .030), 0xB33A2E, .001)
    for s in (1, -1):
        with c.at((s * .115, -.066, .047), ax=90): c.cyl((0, 0, 0), .017, .018, 0x4A2C1A, .004)
@prop('ivy', .0026, 2600)
def _(c):   # a pot of ivy trailing over a shelf's edge (toward -Y)
    pot(c, (0, .02, 0), .062, .095, 0xD8CDB4, 0xB0A484)
    r = random.Random(5)
    for k, (x0, L, sw) in enumerate(((-.05, .30, -.05), (.0, .42, .02), (.045, .24, .06), (.02, .16, -.02))):
        pts = [(x0 * .4, -.01, .085), (x0, -.060, .100), (x0 + sw * .4, -.092, .050), (x0 + sw, -.098, -.06), (x0 + sw * 1.2 + .01, -.100, -L)]
        c.line(pts, .0032, 0x4A6A34); P = curve(pts, 5)
        for i, p in enumerate(P[3:]):
            s = 1 if i % 2 else -1; leaf(c, tuple(p + np.array([0, -.004, 0])), .048 - .0008 * i, .042, s * 62 + r.uniform(-12, 12), r.uniform(-35, 0), r.choice((0x4F7E3E, 0x639247, 0x3F6C36)), 0x2F5228, .2)
    for a in range(0, 360, 40): leaf(c, (0, .02, .085), .07, .045, a + r.uniform(-12, 12), 38 + r.uniform(-12, 18), 0x5A8A44, 0x33582A, .3)
@prop('garlic_braids', .0024, 2600)
def _(c):   # a braid of garlic, one of onions and one of red peppers, on a peg rail; back on y 0
    c.box((0, -.010, .50), (.42, .020, .050), wood(0), .006)
    for x, kind in ((-.14, 0), (.0, 1), (.14, 2)):
        c.rod((x, -.018, .525), (x, -.050, .532), .009, OAK); c.line([(x, -.042, .540), (x - .004, -.036, .34), (x, -.030, .10)], .010, lumpy(0xC8B484, 0x9A8454, .5, 200))
        for i in range(8 if kind < 2 else 11):
            s = (-1, 1, 0)[i % 3]; z = .47 - i * (.052 if kind < 2 else .038); y = -.048 if s else -.066
            if kind == 0: c.ball((x + s * .026, y, z), (.027, .026, .025), lumpy(0xF1E8DA, 0xCDB6C0, .5, 130)); c.rod((x + s * .024, y, z + .018), (x + s * .010, -.044, z + .046), .009, 0xE4DAC0, .004)
            elif kind == 1: c.ball((x + s * .027, y, z), (.029, .028, .025), lumpy(0xC27A34, 0x8C4A20, .6, 150)); c.rod((x + s * .024, y, z + .018), (x + s * .010, -.044, z + .048), .008, 0xC9A060, .003)
            else: c.line([(x + s * .006, -.046, z + .02), (x + s * .024, y, z), (x + s * .038, y - .006, z - .040)], .011, lumpy(0xB5281E, 0x7E1812, .4, 80), .003)
@prop('shop_baskets', .0026, 7000)
def _(c):   # the baskets by the door, one in another, their handles laid down
    for i in range(2):   # the third, on top, is the one you take (godot/scripts/shop_basket.gd)
        with c.at((0, 0, i * .075)): market_basket(c, c, (72, -72)[i])
@prop('unpacking', .0036, 2600)
def _(c):   # a delivery half unpacked: straw, jars still in it, the crowbar on top
    crate(c, (0, 0, 0), .50, .36, .30, 3, 'FRAGILE')
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .17), (.235, .165, .055), .02) - .010 * noise(x, y, z, 95) - .004 * noise(x, y, z, 260), lumpy(0xDCC07A, 0xA8863C, .7, 170), (-.24, .24, -.17, .17, .10, .25), .004)
    for x, y, col in ((-.14, .05, 0x8E2F4A), (-.05, .07, 0xD08A2A), (-.12, -.05, 0x8E2F4A), (.05, .04, 0x4F6E3A)): jar(c, (x, y, .20), .036, .105, col, 0xD9C27A, label=None)
    with c.at((.12, -.02, .315), az=70, ax=0): c.line([(-.17, 0, -.02), (-.12, 0, -.004), (.12, 0, -.004), (.19, 0, .0), (.215, 0, .03), (.19, 0, .055)], .0105, 0x7A3028, .008)
@prop('broom', .0034, 1500)
def _(c):   # leaning back on the wall behind it, a dustpan on the same nail
    c.rod((0, -.10, .30), (0, -.012, 1.32), .0125, oak(2)); c.cyl((0, -.101, .27), .030, .055, 0xB33A2E, .008)
    c.P(lambda x, y, z: smax(smax(np.abs(x) - (.055 + (.29 - z) * .26), np.abs(y + .108) - (.022 + (.29 - z) * .05), .02), np.abs(z - .148) - .142, .012) + .003 * np.abs(np.sin(x * 260)), lambda x, y, z: mix(mix(paint(len(x), 0xD9B25A), 0x9A7430, .6 * np.abs(np.sin(x * 260)) ** 4), 0xB33A2E, 1.0 * ((np.abs(z - .20) < .007) | (np.abs(z - .24) < .006))), (-.14, .14, -.15, -.06, .004, .29), .003)

# ---------------------------------------------------------------- the hardware store: Gus Brennan, who carves birdhouses, and his old dog's corner
def birdhouse(c, at, wall_, roof, az=0, done=True, s=1.0):
    with c.at(at, az=az):
        w, h = .075 * s, .12 * s
        c.P(lambda x, y, z: smax(poly2(x, z, [(-w, 0), (w, 0), (w, h), (0, h + w * .8), (-w, h)]) - .004, np.abs(y) - w * .85, .005), wall_, (-w - .005, w + .005, -w, w, -.004, h + w))
        c.P(lambda x, y, z: smax(np.hypot(x, z - h * .72) - .023 * s, np.abs(y + w * .82) - .008, .001), 0x241A14, (-.03, .03, -w, -w * .7, h * .4, h), .0006)
        c.torus((0, -w * .86, h * .72), .025 * s, .004, roof if done else OAK_D, axis=1); c.rod((0, -w * .8, h * .32), (0, -w * 1.35, h * .32), .0055, OAK_D)
        for sd in ((1, -1) if done else (-1,)):
            with c.at((sd * w * .56, 0, h + w * .42), ay=sd * 39): c.box((0, 0, 0), (w * 1.55, w * 2.2, .013), roof, .005)
@prop('birdhouses', .0028, 3400)
def _(c):   # two finished and painted, one still bare wood with half a roof, the knife and curls of wood
    c.box((0, 0, .425), (.70, .27, .035), oak(0), .010)
    for s in (1, -1):
        c.box((s * .24, 0, .37), (.05, .22, .06), wood(1), .008)
        for u in (1, -1): c.rod((s * .24, u * .07, .40), (s * .29, u * .115, .018), .019, wood(2))
    c.rod((-.27, 0, .17), (.27, 0, .17), .013, wood(0))
    with c.at((0, 0, .459)):
        birdhouse(c, (-.235, .01, 0), 0x7E9BB0, 0x8E3B35, 8); birdhouse(c, (-.01, .02, 0), 0xD8A94A, 0x3F5E4A, -6, s=1.12); birdhouse(c, (.215, .01, 0), oak(2), OAK, 14, done=False)
        with c.at((.09, -.095, 0), az=-20): c.rod((0, 0, .010), (.075, 0, .010), .010, WOOD_D, .008); c.box((.115, 0, .006), (.08, .016, .004), STEEL, .002)
        r = random.Random(3)
        for i in range(12): c.torus((.12 + r.uniform(-.10, .15), -.085 + r.uniform(-.04, .05), .009), .008 + r.random() * .004, .0032, r.choice((0xE2BE88, 0xCFA468)), axis=r.choice((0, 1, 2)), flat=1.4)
@prop('gus_coffee', .002, 1500)
def _(c):   # a dented thermos, its cup poured, a folding rule
    c.lathe([(0, 0), (.040, 0), (.040, .19), (.030, .215), (.030, .235), (0, .235)], lambda x, y, z: mix(paint(len(x), 0x4A6A52), 0xD8CDB4, 1.0 * (np.abs(z - .15) < .009)), (-.05, .02, 0), .005); c.cyl((-.05, .02, .0), .042, .016, STEEL, .004); c.cyl((-.05, .02, .222), .027, .034, 0x8E3B35, .006)
    mug(c, (.055, .0, 0), STEEL, r=.036, h=.060)
    with c.at((.0, -.085, 0), az=6):
        for i, a in enumerate((16, -14, 18, -10)):
            with c.at((-.09 + i * .056, 0, .001 + .004 * (i % 2)), az=a): c.box((.012, 0, 0), (.075, .018, .006), 0xE2B53A, .002); [c.box((-.012 + j * .012, .004, .004), (.002, .008, .003), INK, .0005) for j in range(5)]
@prop('winter_barrel', .0042, 3600)
def _(c):   # snow shovels, an axe and a broom standing in a barrel
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - (.185 + .035 * np.sin(np.clip(z / .56, 0, 1) * pi))) - .011 + .003 * np.abs(np.cos(np.arctan2(y, x) * 9)) ** 16, np.abs(z - .28) - .28, .006), lambda x, y, z: mix(paint(len(x), WOOD), WOOD_D, .7 * np.abs(np.cos(np.arctan2(y, x) * 9)) ** 10), (-.24, .24, -.24, .24, 0, .56))
    c.cyl((0, 0, 0), .19, .30, 0x3A2A1E, .01)
    for z in (.09, .47): c.torus((0, 0, z), .205 if z < .3 else .204, .008, STEEL_D, flat=2.4)
    def shovel(at, az, ay, col):
        with c.at(at, az=az, ay=ay):
            c.rod((0, 0, 0), (0, 0, .92), .0145, oak(2)); c.rod((0, .0, .88), (0, 0, .99), .020, STEEL_D)
            c.P(lambda x, y, z: smax(smax(np.abs(x) - .135 + .02 * ss(z, 1.24, 1.34), np.abs(y - 1.1 * x * x + .006) - .0075, .005), np.abs(z - 1.13) - .165, .02) - .004 * bump(np.abs(x), .07, .01), col, (-.14, .14, -.03, .04, .95, 1.31), .006)
    shovel((-.07, .03, .28), 12, -5, 0xB33A2E); shovel((.08, .06, .28), -14, 6, 0x3F6A8A)
    with c.at((.02, -.10, .28), ay=3, ax=6):
        c.line([(0, 0, 0), (.006, 0, .30), (0, 0, .60)], .0155, oak(2)); c.P(lambda x, y, z: smax(smax(poly2(x, z, [(-.045, .55), (.02, .565), (.10, .52), (.105, .66), (.02, .615), (-.045, .625)]) - .004, np.abs(y) - .022 + .16 * np.maximum(x, 0), .004), -.5 + 0 * x, .001), lambda x, y, z: mix(paint(len(x), 0x7A3028), 0xC8CCCC, ss(x, .055, .075)), (-.05, .115, -.026, .026, .51, .67))
@prop('salt_sack', .0036, 1700)
def _(c):   # ice salt, open, with its scoop
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .19), (.17, .12, .20), .06) - .010 * noise(x, y, z, 22), -(rbox(x, y, z, (0, 0, .42), (.135, .085, .12), .04)), .012), lumpy(0xD8CBAA, 0xB4A27A, .5, 60), (-.20, .20, -.15, .15, 0, .40))
    c.torus((0, 0, .375), .125, .016, 0xE0D4B4, flat=.8); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .33), (.130, .082, .035)) - .004 * noise(x, y, z, 170), lumpy(0xF6F8FA, 0xC4D2DC, .6, 150), (-.14, .14, -.09, .09, .29, .37), .003)
    c.text('ICE', (0, -.128, .235), .058, 0x3F6A8A, th=.007); c.text('SALT', (0, -.130, .150), .058, 0x3F6A8A, th=.007)
    tin_scoop(c, (.035, -.01, .392), 30, 0xB33A2E)
@prop('paint_cans', .0034, 2600)
def _(c):   # a pyramid of paint, the top one open with the stick still in it, drips down its side
    def can(at, col, lid=True):
        c.cyl(at, .082, .165, stripes(0xD6D2C6, 0xD6D2C6, 1), .005); c.lathe([(0, 0), (.0835, 0), (.0835, .085), (0, .085)], col, (at[0], at[1], at[2] + .038), .0015, k=.0008)
        c.torus((at[0], at[1], at[2] + .163), .078, .006, STEEL); c.cyl((at[0], at[1], at[2] + .156), .070, .008, STEEL if lid else col, .002)
    for x, col in ((-.17, 0x8E3B35), (.0, 0x3F6A8A), (.17, 0xD8A94A)): can((x, .0, 0), col)
    can((-.085, .0, .172), 0x5C7A4A); can((.085, .0, .172), 0xC97A5A, False)
    for a, L in ((-95, .09), (-70, .05), (-118, .035)):
        p = (.085 + .084 * math.cos(math.radians(a)), .084 * math.sin(math.radians(a))); c.rod((*p, .33), (*p, .33 - L), .0065, 0xC97A5A, .008, k=.004)
    with c.at((.105, .01, .33), ay=24): c.box((0, 0, 0), (.026, .008, .15), lambda x, y, z: mix(paint(len(x), 0xD9B98A), 0xC97A5A, ss(z, .07, .05)), .003)
    c.ball((.03, -.105, .003), (.040, .025, .004), 0xC97A5A, k=.002)
@prop('dog_corner', .0036, 2800)
def _(c):   # his old dog's bed, blanket thrown back, a chewed bone and the bowl. The dog is out with somebody
    c.P(lambda x, y, z: np.hypot((np.hypot(x / .30, y / .22) - 1) * .22, (z - .055) * 1.0) - .058 - .005 * noise(x, y, z, 30), lumpy(0x7A4A3A, 0x57301F, .5, 40), (-.38, .38, -.30, .30, 0, .12), .012)
    c.ball((0, 0, .045), (.27, .19, .038), lumpy(0xD9C3A0, 0xB0946A, .5, 45), k=.01, lump=.005, f=36)
    c.P(lambda x, y, z: smax(smax(np.abs(z - .088 - .020 * noise(x, y, 0 * z, 17) - .03 * ss(x, .08, .22)) - .010, np.abs(x - .13) - .16, .008), np.abs(y - .02 - .02 * np.sin(x * 20)) - .17, .008), check(0x8E3B35, 0x2E3A4A, .055), (-.05, .31, -.19, .22, .04, .16), .004)
    with c.at((-.12, -.05, .082), az=34):
        c.rod((-.05, 0, .012), (.05, 0, .012), .013, 0xEFE3C8)
        for sx in (1, -1):
            for sy in (1, -1): c.ball((sx * .058, sy * .013, .013), .0175, 0xEFE3C8)
    c.cup((.20, -.33, 0), .085, .060, 0x3F6A8A, .009, r0=.098, fill=0x7FA6B8, level=.6); c.text('MOSS', (.20, -.422, .030), .024, CREAM, th=.008)
@prop('trout', .0028, 2000)
def _(c):   # Gus's one good fish, on its plaque; back on y 0
    c.P(lambda x, y, z: smax(np.sqrt((x / .30) ** 2 + ((z - .13) / .125) ** 4) * .125 - .125, np.abs(y + .012) - .012, .006), grain(0x6E4526, 0x452814, 0, 80), (-.31, .31, -.025, 0, 0, .26))
    def col(x, y, z):
        o = mix(mix(paint(len(x), 0x6F7F52), 0xE9CDB0, ss(z + .10 * x * x, .135, .085)), 0xC9685A, .7 * np.exp(-((z - .128 + .35 * x * x) / .012) ** 2)); p, q = x / .022, z / .020
        return mix(o, 0x33402A, .8 * (np.hypot((p + .5 * (np.floor(q) % 2)) % 1 - .5, q % 1 - .5) < .22) * (z > .125))
    c.P(lambda x, y, z: ell(x, y, z + .35 * x * x, (-.01, -.045, .135), (.205, .034, .055)), col, (-.225, .20, -.085, -.005, .05, .20), .004)
    c.P(lambda x, y, z: smax(poly2(x, z, [(.17, .105), (.265, .175), (.245, .12), (.265, .045), (.175, .098)]) - .004, np.abs(y + .038) - .009 + .0025 * np.abs(np.sin(z * 260)), .003), 0x7A6A42, (.16, .27, -.05, -.02, .04, .185), .01)
    c.P(lambda x, y, z: smax(poly2(x, z, [(-.05, .18), (.0, .225), (.05, .205), (.055, .175)]) - .003, np.abs(y + .042) - .007, .003), 0x7A6A42, (-.055, .06, -.052, -.03, .17, .23), .006)
    c.ball((-.165, -.074, .142), .0095, 0xF2E2B0, k=.001); c.ball((-.166, -.081, .142), .0055, INK, k=.0006); c.line([(-.212, -.052, .112), (-.180, -.074, .112), (-.160, -.077, .118)], .003, 0x5A3A30)
    c.box((0, -.026, .014), (.15, .006, .032), BRASS, .002); c.text('9 LB', (0, -.030, .030), .020, 0x4A3010, th=.003)

# ---------------------------------------------------------------- the record shop: Theo Marsh, who plays a bit
def guitar_body(c, th, top, side):
    f = lambda x, z: smin(smin(np.hypot(x, z - .17) - .165, np.hypot(x, z - .385) - .122, .10), np.hypot(x, z - .29) - .09, .05)
    c.P(lambda x, y, z: smax(f(x, z), np.abs(y) - th / 2, .010), lambda x, y, z: mix(mix(paint(len(x), side), top, 1.0 * (y < -th / 2 + .006)), 0x4A2412, .85 * ss(f(x, z), -.040, .0) * (y < -th / 2 + .006)), (-.18, .18, -th / 2, th / 2, 0, .52), .002)
@prop('guitar', .003, 3400)
def _(c):   # his acoustic on its stand, a pick tucked in the strings
    for s in (1, -1): c.line([(s * .03, .09, .42), (s * .11, .05, .15), (s * .16, .06, .02)], .010, 0x2A2624); c.line([(s * .11, .045, .14), (s * .11, -.05, .125), (s * .11, -.085, .15)], .010, 0x2A2624); c.ball((s * .16, .06, .014), .016, 0x2A2624)
    c.rod((0, .09, .42), (0, .24, .012), .010, 0x2A2624); c.ball((0, .24, .014), .016, 0x2A2624); c.rod((-.03, .09, .42), (.03, .09, .42), .012, 0x2A2624); c.rod((-.11, .045, .14), (.11, .045, .14), .009, 0x2A2624)
    with c.at((0, -.02, .152), ax=-9):
        guitar_body(c, .095, 0xD99A4E, 0x7A4320)
        c.P(lambda x, y, z: smax(np.hypot(x, z - .315) - .047, np.abs(y + .048) - .006, .001), 0x1E140E, (-.05, .05, -.056, -.040, .26, .37), .0006); c.torus((0, -.048, .315), .052, .0042, 0x7A2E22, axis=1)
        c.box((0, -.052, .115), (.125, .014, .028), 0x3A2014, .005); c.box((0, -.052, .37), (.050, .020, .50), 0x4A2A18, .006); c.box((0, -.042, .86), (.068, .022, .130), 0x3A2014, .008)
        for i in range(4): c.box((0, -.0625, .46 + i * .095), (.050, .003, .005), BRASS, .001)
        for i in range(4): x = -.0165 + i * .011; c.rod((x, -.0665, .13), (x, -.0665, .87), .0021, 0xE8DCC0, k=.0006)
        for s in (1, -1):
            for i in range(3): c.rod((s * .034, -.042, .885 + i * .036), (s * .054, -.042, .885 + i * .036), .0068, 0xE8DCC0)
@prop('amp', .0036, 2600)
def _(c):   # his amplifier, a cactus and a set list on top
    c.box((0, 0, .02), (.46, .24, .40), lumpy(0x4A3A2E, 0x32261E, .4, 90), .022)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.118, .185), (.195, .010, .135), .008) - .0018 * np.sin(x * 300) * np.sin(z * 300), lambda x, y, z: mix(paint(len(x), 0xC8AE7C), 0x8E7446, .6 * ss(np.sin(x * 300) * np.sin(z * 300), -.2, -1)), (-.2, .2, -.13, -.10, .04, .33), .002)
    c.box((0, -.120, .345), (.40, .014, .050), 0xD8CDB4, .004)
    for i in range(5):
        with c.at((-.15 + i * .062, -.126, .370), ax=90): c.cyl((0, 0, 0), .0145, .018, INK, .004)
    c.ball((.165, -.128, .370), .010, 0xD8402E)
    for sx in (1, -1):
        for sy in (1, -1): c.cyl((sx * .19, sy * .085, 0), .020, .026, INK, .004)
    c.line([(-.09, 0, .425), (-.07, 0, .447), (.07, 0, .447), (.09, 0, .425)], .011, 0x2A2220)
    pot(c, (.16, .02, .418), .042, .060)
    c.P(lambda x, y, z: ell(x, y, z, (.16, .02, .505), (.033, .033, .055)) + .005 * np.abs(np.sin(np.arctan2(y - .02, x - .16) * 5)), lumpy(0x5E8C50, 0x3E6A38, .4, 80), (.12, .20, -.02, .06, .45, .565)); c.ball((.16, .02, .562), .013, 0xE07A9A)
    with c.at((-.13, -.02, .419), az=14): c.box((0, 0, 0), (.10, .14, .004), 0xF4ECD6, .0015); [c.box((-.006, .046 - i * .02, .003), (.07 - .018 * (i % 3), .005, .003), 0x3A4A6A, .001) for i in range(5)]
@prop('headphones', .002, 1900)
def _(c):   # his big headphones, set down by the turntable, the cord in a loop
    c.torus((0, .0, .034), .082, .0098, 0x33302E, flat=1.0, arc=lambda x, y: -y - .010); c.torus((0, .0, .034), .084, .0125, 0x8E3B35, flat=1.0, arc=lambda x, y: .035 - y)
    for s in (1, -1):
        with c.at((s * .080, -.022, .040), ay=s * 78): c.torus((0, 0, 0), .029, .0145, 0x3A2A24); c.cyl((0, 0, -.004), .034, .022, 0x8E3B35, .007); c.cyl((0, 0, .016), .020, .005, BRASS, .002)
    c.line([(-.082, -.052, .010), (-.05, -.11, .0055), (.03, -.13, .0055), (.085, -.10, .0055), (.05, -.072, .0055), (.0, -.092, .0065), (-.02, -.14, .0055)], .0045, 0x33302E)
@prop('tapes', .002, 1700)
def _(c):   # mixtapes in the making, and a mug of tea gone cold
    cols = (0xC94F3A, 0x3F7A74, 0xD8A94A, 0x5B4A7A, 0xE6DCC4)
    for i in range(4):
        with c.at((-.045, .0, i * .0195), az=(4, -9, 7, -3)[i]):
            c.box((0, 0, 0), (.108, .070, .018), 0x2E2A2C, .003)
            c.box((0, -.0345, .003), (.090, .003, .012), cols[i], .001)
    with c.at((-.05, .0, .078), az=20):
        c.box((0, 0, 0), (.108, .070, .014), 0xE6DCC4, .004); c.box((0, .008, .012), (.088, .036, .004), 0xC94F3A, .002)
        for s in (1, -1): c.torus((s * .022, .008, .016), .0085, .0028, INK)
    mug(c, (.075, .015, 0), 0x3F7A74, drink=0x9A5A2A, az=-30, band=CREAM); c.line([(.075, -.022, .078), (.075, -.030, .088), (.074, -.034, .066), (.074, -.036, .045)], .0018, CREAM); c.box((.074, -.039, .026), (.020, .004, .022), 0xD8A94A, .001)
@prop('uke_wall', .0026, 2200)
def _(c):   # a ukulele and a tambourine on the wall, a gold record between friends; back on y 0
    with c.at((-.20, -.040, 0)):
        f = lambda x, z: smin(np.hypot(x, z - .10) - .098, np.hypot(x, z - .235) - .073, .06)
        c.P(lambda x, y, z: smax(f(x, z), np.abs(y) - .030, .008), lambda x, y, z: mix(paint(len(x), 0x3F8A84), 0x25565A, .8 * ss(f(x, z), -.03, 0)), (-.11, .11, -.03, .03, 0, .32))
        c.P(lambda x, y, z: smax(np.hypot(x, z - .195) - .027, np.abs(y + .030) - .005, .001), 0x1E140E, (-.03, .03, -.04, -.02, .16, .23), .0006); c.torus((0, -.030, .195), .030, .003, CREAM, axis=1)
        c.box((0, -.032, .060), (.070, .010, .016), 0x3A2014, .003); c.box((0, -.032, .23), (.032, .016, .28), 0x4A2A18, .005); c.box((0, -.030, .50), (.046, .016, .072), 0x3A2014, .006); c.rod((0, .04, .505), (0, -.055, .508), .008, BRASS)
        for i in range(4): x = -.0105 + i * .007; c.rod((x, -.0425, .072), (x, -.0425, .51), .0016, 0xE8DCC0, k=.0005)
        for s in (1, -1): [c.rod((s * .022, -.030, .515 + i * .028), (s * .036, -.030, .515 + i * .028), .0055, CREAM) for i in range(2)]
    c.torus((.16, -.026, .16), .098, .009, oak(0), axis=1, flat=2.5); c.P(lambda x, y, z: smax(np.hypot(x - .16, z - .16) - .097, np.abs(y + .042) - .003, .001), lumpy(0xE8DCC0, 0xC4B08A, .4, 50), (.06, .26, -.046, -.038, .06, .26), .001)
    for i in range(6):
        a = i * tau / 6 + .3; p = (.16 + .101 * math.cos(a), -.026, .16 + .101 * math.sin(a))
        with c.at(p, ay=90 - math.degrees(a)): c.cyl((0, 0, -.004), .016, .010, BRASS, .003)
    c.rod((.16, 0, .272), (.16, -.05, .276), .007, BRASS)
@prop('bongos', .003, 1900)
def _(c):
    for x, r, h, col in ((-.085, .080, .17, 0xB5623C), (.100, .097, .18, 0x3F7A74)):
        c.lathe([(0, 0), (r * .74, 0), (r * .98, h * .75), (r, h), (0, h)], lambda x_, y, z, col=col, h=h: mix(paint(len(x_), col), 0xE8C27A, 1.0 * (np.abs(z - h * .42 + .010 * np.sign(np.sin(np.arctan2(y, x_) * 1.0 + x_ * 160))) < .012)), (x, 0, 0), .004)
        c.torus((x, 0, h - .012), r + .003, .0065, BRASS); c.cyl((x, 0, h - .004), r - .004, .012, lumpy(0xEBDDBE, 0xC9B084, .5, 34), .004)
        for i in range(4): a = i * tau / 4 + .6; c.rod((x + (r + .007) * math.cos(a), (r + .007) * math.sin(a), h - .015), (x + (r * .84 + .006) * math.cos(a), (r * .84 + .006) * math.sin(a), h * .42), .0045, BRASS)
    c.box((.004, 0, .085), (.05, .06, .05), 0x3A2014, .008)

# ---------------------------------------------------------------- the post office: Agnes Vale, tea at four and everybody's lost mittens
def parcel(c, at, s, col=0xC49A66, az=0, stamp=0xB33A2E, twine=0xEADFC2):
    with c.at(at, az=az):
        w, d, h = s; c.box((0, 0, 0), s, lumpy(col, 0x9A7244, .35, 26), .010)
        for a in ((w + .006, .007, h + .005), (.007, d + .006, h + .005)): c.box((0, 0, -.001), a, twine, .003, k=.001)
        for s_ in (1, -1): c.torus((s_ * .020, 0, h + .008), .015, .0036, twine, axis=2, flat=.8)
        if stamp: c.box((w * .32, -d / 2 - .001, h * .60), (.032, .004, .038), stamp, .001); c.box((-w * .14, -d / 2 - .001, h * .18), (w * .36, .004, h * .30), CREAM, .001)
@prop('mail_sled', .0042, 4200)
def _(c):   # the sled that takes the mail up the hill, loaded: parcels, a teddy with a label, a sack of letters
    for s in (1, -1):
        c.line([(-.46, s * .16, .02), (.30, s * .16, .02), (.45, s * .16, .06), (.50, s * .16, .16), (.44, s * .16, .20)], .016, 0xB33A2E)
        for x in (-.34, .0, .28): c.rod((x, s * .16, .02), (x, s * .15, .12), .012, 0xB33A2E)
    for i in range(5): c.box((-.04, -.16 + i * .08, .118), (.84, .068, .020), oak(0), .005)
    parcel(c, (-.27, .03, .138), (.26, .24, .17), az=4); parcel(c, (.03, .05, .138), (.24, .20, .12), 0xB98A56, -8, 0x3F6A8A); parcel(c, (-.24, .04, .315), (.18, .15, .09), 0xD8C49A, -12, 0x5C7A4A, 0xB33A2E); parcel(c, (.04, .06, .264), (.15, .13, .08), 0x9FB3A6, 16, None, CREAM)
    c.ball((.29, .02, .23), (.105, .100, .110), lumpy(0xC8AE84, 0x9A7E52, .5, 34), k=.008, lump=.005, f=30); c.rod((.29, .02, .30), (.29, .02, .37), .040, 0xC8AE84, .055, k=.02); c.torus((.29, .02, .325), .045, .009, 0x8E3B35)
    for i, (a, t) in enumerate(((-22, 0xF4ECD6), (8, 0xE6D8B8), (30, 0xF4ECD6))):
        with c.at((.29 + (i - 1) * .022, .02 - .012 * (i % 2), .355), ay=a): c.box((0, 0, 0), (.085, .005, .060), t, .001); c.box((.028, -.003, .036), (.014, .004, .016), 0xB33A2E, .0005)
    b = 0xA8703C   # the teddy, sat against the parcels
    c.ball((-.06, -.115, .20), (.050, .042, .058), lumpy(b, 0x7E4E26, .5, 90), k=.004, lump=.002); c.ball((-.06, -.122, .283), (.045, .042, .042), lumpy(b, 0x7E4E26, .4, 90), lump=.002); c.ball((-.06, -.158, .272), (.020, .014, .016), 0xD9B98A)
    for s in (1, -1): c.ball((-.06 + s * .036, -.118, .320), (.016, .010, .016), b); c.rod((-.06 + s * .042, -.125, .225), (-.06 + s * .060, -.150, .175), .016, b); c.rod((-.06 + s * .028, -.130, .165), (-.06 + s * .042, -.185, .158), .020, b); c.ball((-.06 + s * .017, -.160, .293), .0048, INK, k=.0006)
    c.ball((-.06, -.172, .278), .006, INK, k=.0006); c.box((-.015, -.162, .180), (.045, .004, .030), CREAM, .001)
    c.line([(.44, -.16, .20), (.60, -.12, .10), (.66, .02, .012), (.56, .12, .012), (.46, .16, .19)], .008, 0xEADFC2)
@prop('tea_set', .0022, 2600)
def _(c):   # the pot under its knitted cosy, her good cup, two shortbreads
    kn = lambda x, y, z: .0032 * np.sqrt(np.abs(np.sin(np.arctan2(y, x) * 17))) + .0014 * np.sin(z * 520)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .062), (.088, .080, .080)) - kn(x, y, z), -z + .010, .004), lambda x, y, z: mix(paint(len(x), 0xD8A0A0), 0x8FA8BC, 1.0 * (np.sin(z * 105 + .5) > .15)), (-.10, .10, -.09, .09, .0, .15))
    c.torus((0, 0, .013), .062, .010, 0xF0E8DC); c.ball((0, 0, .152), .020, lumpy(0xF4ECD6, 0xD0BFA0, .5, 200), lump=.004, f=190)
    c.line([(-.080, 0, .045), (-.115, 0, .070), (-.128, 0, .105), (-.145, 0, .112)], .015, 0xF0E8DC, .009); c.torus((.092, 0, .068), .032, .0085, 0xF0E8DC, axis=1, arc=lambda x, z: -x - .008)
    with c.at((.03, -.145, 0)):
        plate(c, (0, 0, 0), .066, 0xF0E8DC, 0x8FA8BC); c.cup((0, 0, .008), .043, .052, 0xF0E8DC, .005, r0=.024, fill=0xA8642C, level=.78); c.torus((0, 0, .055), .0425, .0026, 0x8FA8BC); c.torus((.047, 0, .036), .015, .0042, 0xF0E8DC, axis=1, arc=lambda x, z: -x - .006)
        c.box((-.046, -.012, .010), (.022, .046, .010), 0xE0BE84, .003)
@prop('lost_mittens', .0026, 2600)
def _(c):   # LOST: a box of odd mittens, a small hat on top
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .075), (.17, .12, .078), .008), -rbox(x, y, z, (0, 0, .12), (.158, .108, .085), .006), .003), lumpy(0xC49A66, 0x9A7244, .35, 26), (-.18, .18, -.13, .13, 0, .16))
    with c.at((0, -.1215, .070), ay=-2): c.box((0, 0, -.034), (.20, .004, .068), 0xF4ECD6, .002); c.text('LOST', (0, -.003, .0), .040, 0x8E3B35, th=.003)
    c.box((0, 0, .012), (.30, .20, .075), 0x5A4A3E, .02)
    mitten(c, (-.09, .02, .085), 0x3F6A8A, 0x2E4A66, 20, 10, 1.05); mitten(c, (-.01, -.02, .095), 0xB33A2E, 0x7A241C, -70, -8, 1.05); mitten(c, (.085, .05, .085), 0x5C7A4A, 0x3E5A34, 40, 6, 1.05); mitten(c, (-.03, .075, .095), 0xD8A94A, 0x9A7430, 110, 0); mitten(c, (.09, -.03, .100), 0x8A5A8A, 0x5E3A5E, -25, -14, .8)
    with c.at((.04, .035, .118), ay=14): c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .0), (.062, .062, .070)) - .0025 * np.sqrt(np.abs(np.sin(np.arctan2(y, x) * 11))), -z, .004), stripes(0xE07A2C, CREAM, .036, 2), (-.07, .07, -.07, .07, 0, .08)); c.torus((0, 0, .008), .061, .011, 0xE07A2C); c.ball((0, 0, .080), .022, lumpy(CREAM, 0xD0BFA0, .5, 200), lump=.004, f=170)
@prop('pillar_box', .0042, 3000)
def _(c):   # the red box for letters to the North Pole, a snowy cap painted on it
    c.lathe([(0, 0), (.185, 0), (.185, .075), (.160, .095), (.160, .86), (.190, .885), (.190, .915), (.150, .965), (.06, .995), (0, 1.0)], lambda x, y, z: mix(paint(len(x), 0xB3271E), INK, 1.0 * (z < .085)), (0, 0, 0), .008)
    c.P(lambda x, y, z: smax(np.hypot(np.hypot(x, y) / .200, (z - .90) / .125) * .125 - .125, .925 + .016 * np.sin(np.arctan2(y, x) * 5) + .010 * np.sin(np.arctan2(y, x) * 9 + 1) - z, .010), lumpy(0xF6F8FA, 0xD2DEE8, .4, 30), (-.21, .21, -.21, .21, .88, 1.04), .003)
    c.box((0, -.158, .775), (.19, .030, .052), 0x8E1C16, .008); c.box((0, -.172, .790), (.155, .012, .020), 0x140C0A, .003); c.box((0, -.152, .30), (.21, .030, .34), 0xB3271E, .010)
    c.box((0, -.163, .46), (.165, .018, .115), CREAM, .004); c.text('NORTH', (0, -.174, .543), .030, 0x2F5E3E, th=.004); c.text('POLE', (0, -.174, .496), .030, 0x2F5E3E, th=.004)
    c.ball((.075, -.170, .385), (.010, .010, .013), BRASS)
    with c.at((-.035, -.180, .795), ax=-12, ay=7): c.box((0, 0, 0), (.095, .006, .066), 0xF4ECD6, .001); c.ball((.0, -.004, .030), (.012, .004, .011), 0xB33A2E, k=.0008)
@prop('stamp_things', .0018, 2100)
def _(c):   # the stamps on their stand, the ink pad, a dish of peppermints
    c.cyl((-.085, .01, 0), .020, .012, 0x3A2A20, .003); c.rod((-.085, .01, .01), (-.085, .01, .115), .0055, BRASS); c.torus((-.085, .01, .105), .040, .0038, BRASS); c.ball((-.085, .01, .125), .010, BRASS); c.cyl((-.085, .01, 0), .048, .008, 0x3A2A20, .003)
    for i in range(5):
        a = i * tau / 5 + .5; x, y = -.085 + .040 * math.cos(a), .01 + .040 * math.sin(a); c.ball((x, y, .098), (.0105, .0105, .013), (0xB33A2E, 0x3F6A8A, 0x5C7A4A, 0xD8A94A, 0x7A4A6A)[i]); c.rod((x, y, .092), (x, y, .050), .0052, OAK); c.cyl((x, y, .032), .0125, .020, 0x4A2C1A, .003)
    with c.at((.02, -.045, 0), az=-12): c.box((0, 0, 0), (.085, .060, .012), 0x3F5E7A, .003); c.box((0, 0, .010), (.070, .046, .005), 0x1E2A4A, .002)
    c.cup((.09, .02, 0), .052, .040, 0x8FB0A8, .005, r0=.030, fill=CREAM, level=.5)
    r = random.Random(2)
    for i in range(11): a = i * 2.4; q = .010 * math.sqrt(i) * 1.05; c.ball((.09 + q * math.cos(a), .02 + q * math.sin(a), .034 + .010 * (i < 5)), (.0105, .0105, .0085), lambda x, y, z, a=a: mix(paint(len(x), 0xF6F0E8), 0xC0342A, 1.0 * (np.sin(np.arctan2(y - .02 - 0 * x, x - .09) * 9 + a) > .2)), k=.0008)
@prop('satchel', .003, 2200)
def _(c):   # her round's bag and scarf on two hooks; back on y 0
    c.box((0, -.010, .52), (.36, .020, .055), wood(0), .006)
    for x in (-.09, .10): c.line([(x, -.018, .555), (x, -.050, .545), (x, -.055, .565)], .0075, BRASS)
    c.line([(-.20, -.030, .24), (-.17, -.032, .42), (-.09, -.046, .562), (-.01, -.032, .42), (.02, -.030, .24)], .0105, 0x5A3420)
    c.box((-.09, -.052, .02), (.27, .090, .235), lumpy(0x8A5230, 0x5E3218, .5, 40), .022); c.P(lambda x, y, z: smax(rbox(x, y, z, (-.09, -.060, .185), (.142, .052, .085), .018), .135 + .5 * (x + .09) ** 2 * 6 - z, .008), lumpy(0x9A6038, 0x6E3E1E, .5, 40), (-.24, .06, -.115, -.005, .10, .275), .002)
    for s in (1, -1): c.box((-.09 + s * .075, -.110, .095), (.024, .010, .085), 0x5A3420, .003); c.box((-.09 + s * .075, -.115, .115), (.030, .006, .026), BRASS, .003)
    for x0, z0, w in ((.085, .10, .030), (.125, .20, .030)): c.P(lambda x, y, z, x0=x0, z0=z0, w=w: smax(smax(np.abs(x - x0 - .010 * np.sin(z * 14)) - w, np.abs(y + .036) - .013 - .002 * np.sin(z * 420), .008), np.abs(z - (z0 + .565) / 2) - (.565 - z0) / 2, .008), stripes(0x3F5E7A, 0xE8D8C0, .10, 2, .35), (x0 - .05, x0 + .05, -.055, -.018, z0, .575), .003)
@prop('geranium', .0024, 2200)
def _(c):
    pot(c, (0, 0, 0), .058, .085); r = random.Random(8)
    for i in range(13): a = i * 137.5; leaf(c, (.012 * math.cos(math.radians(a)), .012 * math.sin(math.radians(a)), .078 + .003 * i), .075, .070, a, 12 + i * 4.5, 0x5E8E48, 0x3A6230, .25)
    for x, y, h, col in ((-.035, -.02, .20, 0xD84A3A), (.040, -.01, .225, 0xD84A3A), (.005, .035, .245, 0xE8705E)):
        c.line([(x * .3, y * .3, .09), (x * .8, y * .8, h * .75), (x, y, h)], .0032, 0x5A8A44)
        for k in range(10): a = k * 2.4; q = .0075 * math.sqrt(k); c.ball((x + q * math.cos(a), y + q * math.sin(a), h + .012 - q * .25), (.0105, .0105, .0085), lumpy(col, 0xA82A22, .5, 260))

# ---------------------------------------------------------------- the diner: Dot Kessler, coffee on, cherry pie tonight
@prop('pancakes', .0022, 2100)
def _(c):   # a short stack, butter sliding, the syrup jug and a fork
    plate(c, (0, 0, 0), .115, CREAM, 0xB33A2E)
    for i in range(5): c.lathe([(0, 0), (.078, .002), (.082, .009), (.078, .016), (0, .017)], lambda x, y, z: mix(paint(len(x), 0xE8BE78), 0xB0702E, ss(np.hypot(x, y), .085, .060) * .85), (.004 * (-1) ** i, .003 * (i % 3 - 1), .008 + i * .0165), .002, k=.0012)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .050 - .016 * np.sin(np.arctan2(y, x) * 5 + .7), np.abs(z - .0935) - .0045, .004), 0x8A4414, (-.075, .075, -.075, .075, .086, .10), .002)
    for a, L in ((250, .055), (300, .036), (200, .045)): a = math.radians(a); c.rod((.078 * math.cos(a), .078 * math.sin(a), .090), (.087 * math.cos(a), .087 * math.sin(a), .090 - L), .0065, 0x8A4414, .008, k=.006)
    with c.at((.006, -.006, .096), az=24, ax=5): c.box((0, 0, 0), (.032, .030, .013), 0xF7E08A, .004)
    c.lathe([(0, 0), (.036, 0), (.038, .045), (.022, .080), (.026, .096), (0, .096)], lambda x, y, z: mix(paint(len(x), 0x7A3A12), CREAM, ss(z, .062, .066)), (.165, .035, 0), .004); c.torus((.200, .035, .055), .022, .0055, CREAM, axis=1, arc=lambda x, z: -x - .006)
    with c.at((-.155, 0, 0), az=4): c.rod((0, -.085, .006), (0, .030, .006), .0055, STEEL, .004); c.box((0, .048, .003), (.024, .030, .005), STEEL, .002); [c.rod((x, .06, .006), (x, .092, .008), .0028, STEEL) for x in (-.009, 0, .009)]
@prop('shake_fries', .0022, 2600)
def _(c):   # cherry milkshake and a basket of fries
    c.lathe([(0, 0), (.044, 0), (.044, .008), (.012, .018), (.012, .030), (.030, .050), (.046, .17), (0, .17)], lambda x, y, z: mix(paint(len(x), 0xD8DEDC), 0xF0A8B4, ss(z, .046, .052)), (-.12, .02, 0), .003, ribs=12, rib=.002)
    c.P(lambda x, y, z: np.minimum(ell(x, y, z, (-.12, .02, .180), (.046, .046, .022)), ell(x, y, z, (-.12, .02, .200), (.032, .032, .024))) - .003 * np.sin(np.arctan2(y - .02, x + .12) * 5 + z * 190), 0xFBF4EA, (-.17, -.07, -.03, .07, .155, .23), .004)
    c.ball((-.12, .015, .230), .0135, 0xB01C22); c.line([(-.12, .015, .240), (-.112, .015, .258), (-.098, .015, .268)], .0018, 0x5A7A34); c.rod((-.10, .035, .17), (-.078, .055, .275), .0058, stripes(CREAM, 0xC0342A, .022, 2))
    c.P(lambda x, y, z: smax(np.abs((np.hypot((x - .07) / .095, y / .065) / (.84 + .16 * z / .05) - 1) * .065) - .0045 - .002 * np.sin(np.arctan2(y, x - .07) * 20) * np.sin(z * 260), np.abs(z - .026) - .026, .003), 0xB3271E, (-.04, .18, -.08, .08, 0, .052)); c.P(lambda x, y, z: smax((np.hypot((x - .07) / .088, y / .058) - 1) * .058, np.abs(z - .020) - .018, .003), check(CREAM, 0xC0342A, .022), (-.03, .17, -.07, .07, 0, .04))
    r = random.Random(4)
    for i in range(24):
        with c.at((.07 + r.uniform(-.055, .055), r.uniform(-.032, .032), .038 + r.random() * .022), az=r.uniform(0, 180), ay=r.uniform(-34, 34)): c.box((0, 0, 0), (.062 + r.random() * .02, .0105, .0105), r.choice((0xE9BE5C, 0xDDA944, 0xF0CC78)), .003, k=.0008)
    c.cup((.145, -.062, 0), .021, .020, 0xD8DEDC, .003, fill=0xB01C12, level=.9)
@prop('tip_jar', .002, 1700)
def _(c):
    c.lathe([(0, 0), (.050, 0), (.054, .03), (.054, .115), (.044, .135), (.047, .150), (0, .150)], lambda x, y, z: mix(paint(len(x), 0xB9862F), 0xCFE0DC, ss(z, .052, .060)), (0, 0, 0), .003)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .0565) - .002, smax(np.abs(x) - .036, np.abs(z - .085) - .022, .003), .001), 0xF4ECD6, (-.04, .04, -.062, 0, .05, .11), .0008); c.text('TIPS', (0, -.059, .085), .018, 0xB3271E, th=.0045)
    with c.at((.008, .0, .135), ay=14, az=20): c.P(lambda x, y, z: smax(smax(np.abs(y - .006 * np.sin(z * 60)) - .003, np.abs(x) - .020, .002), np.abs(z - .035) - .035, .002), 0x7E9A6A, (-.022, .022, -.012, .012, 0, .07))
    for i, (x, y) in enumerate(((.075, -.03), (.082, -.026), (-.070, -.045))): c.cyl((x, y, .004 if i == 1 else 0), .0125, .0045, (BRASS, STEEL, BRASS)[i], .0014)
@prop('batter_bowl', .0024, 2500)
def _(c):   # tomorrow's batter: whisk in the bowl, eggs, a cracked shell, a flour sack
    c.cup((0, 0, 0), .115, .105, lambda x, y, z: mix(paint(len(x), 0xE8D8B4), 0x3F6A8A, 1.0 * ((np.abs(z - .080) < .005) | (np.abs(z - .066) < .0025))), .010, r0=.062, fill=lumpy(0xF2DDA0, 0xE0C070, .4, 40), level=.72)
    with c.at((.02, .01, .072), ay=38, az=30):
        c.rod((0, 0, .085), (0, 0, .20), .010, oak(2)); c.cyl((0, 0, .078), .011, .014, STEEL, .003)
        for a in range(0, 180, 45):
            q = math.radians(a); u, v = math.cos(q), math.sin(q); c.line([(0, 0, .08), (.026 * u, .026 * v, .045), (.022 * u, .022 * v, .005), (0, 0, -.008), (-.022 * u, -.022 * v, .005), (-.026 * u, -.026 * v, .045), (0, 0, .08)], .0026, STEEL)
    c.lathe([(0, 0), (.055, 0), (.066, .05), (.058, .13), (.050, .150), (0, .145)], lumpy(0xEFE6D0, 0xCDBF9C, .4, 44), (-.19, .02, 0), .006); c.torus((-.19, .02, .152), .040, .009, 0xE2D8C0); c.cyl((-.19, .02, .135), .036, .014, 0xFBF7EE, .004); c.text('FLOUR', (-.19, -.048, .070), .020, 0x3F6A8A, th=.008)
    for x, y in ((.15, -.05), (.185, -.01)): c.ball((x, y, .022), (.027, .021, .021), lumpy(0xE8CDA8, 0xC49C70, .3, 120))
    c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (.12, -.095, .020), (.021, .021, .021))) - .002, z - .022 - .005 * np.abs(np.sin(np.arctan2(y + .095, x - .12) * 4)), .001), 0xEFD9BC, (.095, .145, -.12, -.07, 0, .032))
@prop('cherry_pie', .0022, 2300)
def _(c):   # tonight's pie, a slice gone, the server beside it, on a checked cloth
    cloth(c, (0, 0, 0), .34, .27, check(CREAM, 0xC0342A, .04), 6, .004, .002)
    wedge = lambda x, y: np.maximum(-(y * math.cos(.2) + x * math.sin(.2)) * -1 - 0, 0)
    cut = lambda x, y: smin(np.maximum(-x * .20 - y * -.98, x * .75 - y * -.66), np.full(x.shape, 1.0), .001) * -1
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .078 - (z - .01) * .55) - .004, np.abs(z - .030) - .020, .002), 0xC8CCCA, (-.115, .115, -.115, .115, .008, .052)); c.cyl((0, 0, .008), .080, .006, 0xC8CCCA, .002)
    c.P(lambda x, y, z: smax(smax(np.hypot(x, y) - .094, np.abs(z - .034) - .020, .003), cut(x, y), .001), lumpy(0xA3161C, 0x6A0A10, .6, 130), (-.10, .10, -.10, .10, .012, .056), .001)
    for i in range(16): a = i * 2.4; q = .021 * math.sqrt(i + .5); c.P(lambda x, y, z, X=q * math.cos(a), Y=q * math.sin(a): smax(ell(x, y, z, (X, Y, .053), (.0125, .0125, .010)), cut(x, y), .001), 0xB0202A, (q * math.cos(a) - .014, q * math.cos(a) + .014, q * math.sin(a) - .014, q * math.sin(a) + .014, .04, .065), .001)
    for i in range(-2, 3):
        for ax_ in (0, 1): c.P(lambda x, y, z, i=i, ax_=ax_: smax(smax(smax(np.abs((x, y)[ax_] - i * .036) - .0075, np.abs(z - .062 - .003 * np.sin(((x, y)[1 - ax_]) * 87 + pi * (i + ax_))) - .004, .002), np.hypot(x, y) - .096, .002), cut(x, y), .001), lumpy(0xDDA85A, 0xA8682A, .6, 70), (-.10, .10, -.10, .10, .053, .071), .001)
    c.P(lambda x, y, z: smax(np.hypot(np.hypot(x, y) - .099, z - .058) - .0095 - .0025 * np.sin(np.arctan2(y, x) * 26), cut(x, y), .001), lumpy(0xDDA85A, 0xA8682A, .6, 70), (-.115, .115, -.115, .115, .045, .072), .001)
    with c.at((.10, -.105, .008), az=62): c.rod((0, 0, .010), (.0, .09, .012), .009, 0x5A3420, .008); c.flat([(-.012, -.005), (.012, -.005), (.028, -.045), (0, -.095), (-.028, -.045)], .004, STEEL, (0, 0, .005))
@prop('order_pad', .0016, 1500)
def _(c):   # her pad, a pencil through the spring, reading glasses on a chain
    with c.at((-.03, 0, 0), az=-10):
        c.box((0, 0, 0), (.090, .150, .012), 0x8FB08A, .003); c.box((0, -.004, .010), (.084, .138, .004), 0xF6F0DC, .0015); [c.box((-.006, .042 - i * .020, .0125), (.056 - .013 * (i % 3), .004, .0025), 0x3A4A7A, .001) for i in range(5)]; [c.torus((-.034 + i * .0136, .072, .010), .0062, .0017, STEEL, axis=0) for i in range(6)]
    pencil(c, (.045, .06, .0055), (.060, -.055, .0055), 0xC0342A)
    for s in (1, -1): c.torus((.115 + s * .025, -.025, .006), .0205, .0032, 0x7A2E3A); c.line([(.115 + s * .046, -.022, .006), (.115 + s * .050, .015, .008), (.115 + s * .036, .062, .004)], .0028, 0x7A2E3A)
    c.rod((.109, -.021, .007), (.121, -.021, .007), .003, 0x7A2E3A); c.line([(.151, .062, .004), (.170, .10, .003), (.115, .115, .003), (.070, .092, .003), (.079, .062, .004)], .0019, BRASS)
@prop('mop_bucket', .004, 2600)
def _(c):   # the floor's half done
    c.P(lambda x, y, z: smax(np.abs(rbox(x / (.86 + .5 * z), y / (.86 + .5 * z), z, (0, 0, .24), (.165, .115, .25), .05)) - .008, np.abs(z - .20) - .17, .006), 0xE2B53A, (-.21, .21, -.16, .16, .03, .37)); c.box((0, 0, .030), (.27, .18, .02), 0xE2B53A, .01); c.box((0, 0, .04), (.29, .20, .17), lumpy(0x9FC0C8, 0xD8E8EC, .5, 60), .03, k=.001)
    for sx in (1, -1):
        for sy in (1, -1): c.ball((sx * .12, sy * .075, .018), (.018, .012, .018), INK)
    c.box((.09, 0, .335), (.16, .22, .055), 0xC89A2A, .014); c.text('CAUTION', (0, -.147, .235), .032, INK, th=.012)
    with c.at((-.05, .02, .16), ay=-9, ax=-7): c.rod((0, 0, .05), (0, 0, 1.12), .0125, oak(2)); c.box((0, 0, .17), (.10, .04, .04), 0xB33A2E, .01); [c.line([(-.045 + i * .013, -.012 + .024 * (i % 2), .18), (-.055 + i * .0155, (-.03, .03)[i % 2], .11), (-.05 + i * .014, (-.026, .034)[i % 2], .02)], .0095, 0xEDE6D6, .008) for i in range(8)]
@prop('left_behind', .003, 2300)
def _(c):   # somebody's present and mittens, still on the booth seat
    c.box((0, 0, 0), (.20, .16, .13), dots(0x2F5E4A, 0xE8D8A8, .034, .22), .010)
    for a in ((.206, .022, .135), (.022, .166, .135)): c.box((0, 0, -.001), a, 0xC0342A, .003, k=.001)
    for s in (1, -1): c.torus((s * .032, 0, .152), .024, .0085, 0xC0342A, axis=1, flat=1.6); c.line([(0, 0, .142), (s * .035, -.035, .140), (s * .055, -.060, .136)], .0085, 0xC0342A, .006)
    c.ball((0, 0, .146), .012, 0xC0342A); mitten(c, (.16, -.02, 0), 0xD8A94A, 0x9A7430, 14); mitten(c, (.20, .055, .004), 0xD8A94A, 0x9A7430, -52)

# ---------------------------------------------------------------- the coffee house: June Okafor and the regulars' mugs
@prop('latte', .0019, 1600)
def _(c):   # a heart in the foam, a biscotti and a little spoon
    plate(c, (0, 0, 0), .078, 0xD8CDB4, 0xB5623C); c.cup((0, 0, .008), .055, .062, 0xB5623C, .006, r0=.032, fill=0xC98A4E, level=.88); c.torus((.060, 0, .042), .018, .0056, 0xB5623C, axis=1, arc=lambda x, z: -x - .008)
    h = lambda x, y: (lambda u, v: np.hypot(u, v - np.sqrt(np.abs(u) + 1e-6) * .85) - 1.0)(x / .021, (y + .002) / .021)
    c.P(lambda x, y, z: smax(h(x, y) * .014, np.abs(z - .0635) - .0022, .001), 0xFBF0DC, (-.03, .03, -.032, .045, .060, .067), .0006)
    with c.at((-.052, -.030, .012), az=58, ay=3): c.box((0, 0, 0), (.080, .020, .016), lumpy(0xD8A864, 0xA06A2E, .7, 160), .006)
    with c.at((.036, -.058, .014), az=22): c.rod((-.01, 0, 0), (.055, 0, .003), .003, STEEL); c.ball((-.018, 0, 0), (.013, .009, .003), STEEL)
@prop('fig_tree', .0042, 4600)
def _(c):   # a rubber fig in a glazed pot, taller than a table
    c.lathe([(0, 0), (.125, 0), (.170, .10), (.175, .22), (.150, .30), (.160, .32), (.140, .32), (.135, .28), (0, .28)], lambda x, y, z: mix(paint(len(x), 0x3F7A74), CREAM, 1.0 * (np.abs(z - .20 + .016 * np.abs(((np.arctan2(y, x) * 9 / pi) % 2) - 1)) < .012)), (0, 0, 0), .006); c.cyl((0, 0, .22), .14, .075, lumpy(0x3A281C, 0x20150E, .6, 100), .006)
    r = random.Random(6); T = [[(0, 0, .28), (.02, .01, .55), (-.02, .0, .85), (.01, .02, 1.18)], [(.02, .0, .30), (.09, -.02, .55), (.13, -.03, .82)], [(-.02, .01, .30), (-.09, .03, .52), (-.12, .02, .74)]]
    for j, t in enumerate(T):
        c.line(t, .014, 0x7A5A3A, .008); P = curve(t, 6)
        for i in range(4, len(P)):
            a = i * 137.5 + j * 60; leaf(c, tuple(P[i]), .19 + r.uniform(-.03, .02), .095, a, 24 + r.uniform(-14, 26), r.choice((0x3F7240, 0x4C8048, 0x35653A)), 0x274E2C, .32)
        leaf(c, tuple(P[-1]), .13, .06, j * 80, 72, 0x7FA85A, 0x4C8048, .1)
@prop('chess', .002, 3000)
def _(c):   # a game somebody means to come back to
    sq = .0285; c.box((0, 0, 0), (sq * 8 + .026, sq * 8 + .026, .014), wood(0), .004)
    c.box((0, 0, .012), (sq * 8, sq * 8, .005), lambda x, y, z: mix(paint(len(x), 0xE6D2A6), 0x6E4526, 1.0 * ((np.floor(x / sq) + np.floor(y / sq)) % 2 == 0)), .001)
    def man(i, j, col, k):
        x, y = (i - 3.5) * sq, (j - 3.5) * sq; h = (.026, .034, .040, .046)[k]; c.lathe([(0, 0), (.0100, 0), (.0100, .004), (.0050, .009), (.0042, h * .66), (.0075, h * .70), (.0040, h * .76), (0, h * .76)], col, (x, y, .016), .0014, k=.0008)
        if k == 0: c.ball((x, y, .016 + h * .85), .0072, col)
        elif k == 1: c.cyl((x, y, .016 + h * .70), .0080, h * .28, col, .002)
        elif k == 2: c.ball((x, y, .016 + h * .88), (.0068, .0068, .010), col)
        else: c.ball((x, y, .016 + h * .84), (.0082, .0082, .0075), col); c.ball((x, y, .016 + h), .0038, col)
    for i, j, k in ((0, 0, 1), (4, 0, 3), (6, 0, 1), (5, 2, 2), (0, 1, 0), (1, 1, 0), (3, 3, 0), (4, 2, 0), (6, 1, 0), (7, 1, 0)): man(i, j, 0xEAD9B4, k)
    for i, j, k in ((0, 7, 1), (4, 7, 3), (3, 7, 3), (2, 5, 2), (0, 6, 0), (2, 4, 0), (4, 4, 0), (5, 6, 0), (7, 6, 0)): man(i, j, 0x4A2A1A, k)
    for i, (y, col, k) in enumerate(((-.06, 0x4A2A1A, 0), (-.03, 0x4A2A1A, 1), (.045, 0xEAD9B4, 0))):
        with c.at((sq * 4 + .036, y, .0085), ay=90, az=20 * i): c.lathe([(0, -.012), (.0085, -.012), (.0045, -.004), (.004, .012), (0, .012)], col, (0, 0, 0), .001); c.ball((0, 0, .016), .0070, col)
@prop('read_pile', .0024, 2200)
def _(c):   # library books, the top one open face down, glasses
    book(c, (0, 0, 0), .16, .22, .034, 0x3F5E7A, 5); book(c, (.004, .004, .034), .15, .205, .028, 0x8E3B35, -7); book(c, (-.006, 0, .062), .14, .19, .030, 0xB98A3A, 12, band=0x5A3420)
    with c.at((0, .0, .092), az=-16):
        for s in (1, -1): c.P(lambda x, y, z, s=s: smax(smax(np.abs(z - .034 + .40 * np.abs(x) - .8 * x * x) - .0085, np.abs(s * x - .044) - .045, .002), np.abs(y) - .085, .002), 0x5C7A4A, (min(0, s * .09), max(0, s * .09), -.087, .087, 0, .045), .002)
    with c.at((.155, -.03, 0), az=30):
        for s in (1, -1): c.torus((s * .025, 0, .006), .0195, .003, INK); c.line([(s * .044, .002, .006), (s * .048, .04, .007), (s * .040, .085, .003)], .0026, INK)
        c.rod((-.006, .004, .007), (.006, .004, .007), .0028, INK)
@prop('mug_board', .0026, 4600)
def _(c):   # the regulars' own mugs, a name under each; back on y 0
    c.box((0, -.011, 0), (.86, .022, .44), grain(0x7A4A2A, 0x52301A, 0, 90), .008); c.box((0, -.016, .415), (.90, .034, .030), wood(0), .007)
    names = ('MARA', 'PIP', 'BRAM', 'HAZEL', 'OTTO', 'ROSIE', 'THEO', 'DOT'); cols = (0xA87AA0, 0x5A9AC0, 0xE0962E, 0xC8703E, 0x7A8A5A, 0xE2B8A8, 0x3E527E, 0xC24A3A)
    for i, (n, col) in enumerate(zip(names, cols)):
        x, z = -.315 + (i % 4) * .21, .245 if i < 4 else .045
        c.text(n, (x, -.023, z - .017), .023, CREAM, th=.003); c.line([(x, -.02, z + .125), (x, -.055, z + .118), (x, -.064, z + .138)], .0055, BRASS)
        with c.at((x, -.070, z + .124), ay=(8, -6, 4, -9)[i % 4]):   # hung by the handle, its side to the room
            c.torus((0, 0, -.026), .021, .0055, col, axis=1)
            with c.at((0, 0, -.040), ay=90): c.cup((.036, 0, -.040), .034, .076, col, .006, r0=.031); c.torus((.036, 0, .012), .0335, .0032, CREAM, flat=2.2) if i % 2 else c.torus((.036, 0, -.014), .0325, .0028, INK, flat=1.5)
@prop('bean_sack', .0036, 2400)
def _(c):   # beans, open, the tin scoop in them
    c.P(lambda x, y, z: smax(np.hypot(x, y / .9) - (.165 + .018 * np.sin(np.clip(z / .42, 0, 1) * pi) + .010 * noise(x, y, z, 24)), np.abs(z - .20) - .20, .05), lumpy(0xB4935E, 0x86683A, .6, 110), (-.21, .21, -.20, .20, 0, .40)); c.torus((0, 0, .395), .150, .024, lumpy(0xC2A26C, 0x94764A, .6, 110), k=.006)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .385), (.140, .128, .040)) - .005 * np.abs(noise(x, y, z, 210)), lumpy(0x4A2A18, 0x2A160C, .7, 200), (-.15, .15, -.14, .14, .34, .44), .002)
    r = random.Random(9)
    for i in range(46): a = i * 2.4; q = .0185 * math.sqrt(i); c.ball((q * math.cos(a), q * math.sin(a) * .92, .431 - q * q * 1.7), (.0115, .0080, .0070) if i % 2 else (.0080, .0115, .0070), r.choice((0x6A3E22, 0x4E2C14, 0x7A4A2A)), k=.0006)
    c.P(lambda x, y, z: smax(np.abs(rbox(x, y, z, (0, -.178, .20), (.085, .02, .055), .01)) - .004, -.4 + 0 * x, .001), 0x2F5E4A, (-.09, .09, -.21, -.15, .14, .26), .002); c.text('JUNE', (0, -.200, .222), .030, CREAM, th=.004); c.text('NO. 9', (0, -.200, .178), .026, CREAM, th=.004)
    tin_scoop(c, (.045, -.02, .452), -40, OAK)
@prop('carrot_cake', .0022, 2300)
def _(c):   # on a glazed stand, two slices out of it
    c.lathe([(0, 0), (.060, 0), (.056, .012), (.016, .025), (.014, .080), (.030, .092), (.142, .096), (.146, .110), (0, .110)], 0x8FB0A8, (0, 0, 0), .003)
    cut = lambda x, y: -np.maximum(x * -.17 + y * .985, x * -.90 - y * .43) * 1.0
    lay = lambda x, y, z: mix(paint(len(x), 0xB5743A), 0xFBF0DC, 1.0 * ((np.abs(z - .150) < .006) | (z > .190) | ((np.hypot(x, y) > .1065))))
    c.P(lambda x, y, z: smax(smax(np.hypot(x, y) - .114, np.abs(z - .156) - .045, .010), -cut(x, y) * -1, .001), lambda x, y, z: mix(lay(x, y, z), 0x7A4418, .5 * (np.hypot(x, y) < .105) * ss(noise(x, y, z, 210), .1, .6) * (z < .19)), (-.12, .12, -.12, .12, .11, .205), .002)
    for i in range(9):
        a = i * tau / 9 + .35; x, y = .085 * math.cos(a), .085 * math.sin(a)
        if cut(np.array([x]), np.array([y]))[0] > -.012: continue
        with c.at((x, y, .206), az=math.degrees(a) + 90): c.rod((0, .016, 0), (0, -.012, .002), .0085, 0xE07A2C, .003); [c.rod((0, .016, .002), (s * .008, .030, .006), .0032, 0x5E9040) for s in (-1, 0, 1)]
@prop('flower_jug', .0026, 2100)
def _(c):   # dried flowers in an enamel jug
    c.lathe([(0, 0), (.046, 0), (.052, .05), (.036, .10), (.040, .135), (.030, .135), (.028, .10), (0, .08)], lambda x, y, z: mix(paint(len(x), CREAM), 0x3F5E7A, 1.0 * (z > .127)), (0, 0, 0), .003); c.torus((.050, 0, .080), .028, .0055, CREAM, axis=1, arc=lambda x, z: -x - .006)
    r = random.Random(12)
    for i in range(11):
        a = i * 2.4; q = .015 + .0085 * i ** .8; h = .30 - .010 * i + r.uniform(-.02, .02); p = (q * 1.35 * math.cos(a), q * 1.35 * math.sin(a), h); c.line([(0, 0, .10), (p[0] * .45, p[1] * .45, h * .7), p], .0024, 0x8A8A52); k = i % 3
        if k == 0: c.ball(p, .016, lumpy(0xE2B53A, 0xB0802A, .6, 260), lump=.003, f=240)
        elif k == 1: [c.ball((p[0] + .003 * math.sin(j * 3), p[1] + .003 * math.cos(j * 2), h - .020 + j * .012), .0072, 0x8A7AB0) for j in range(5)]
        else: c.ball(p, (.020, .020, .010), lumpy(0xD8876A, 0xB0604A, .5, 200)); c.ball((p[0], p[1], h + .007), .0085, 0x5A3420)

# ---------------------------------------------------------------- the bakery: Rosie Albrecht, flour on everything
@prop('knead_table', .005, 5200)
def _(c):   # her table mid-batch: dough under the pin, flour, cutters, loaves proving in baskets
    W, D, H = 1.15, .58, .80; c.box((0, 0, H - .045), (W, D, .045), oak(0), .012); c.box((0, 0, H - .13), (W - .12, D - .10, .09), wood(0), .008); c.box((0, 0, .16), (W - .10, D - .10, .025), wood(0), .006)
    for sx in (1, -1):
        for sy in (1, -1): c.box((sx * (W / 2 - .06), sy * (D / 2 - .06), 0), (.060, .060, H - .04), wood(2), .010)
    c.P(lambda x, y, z: smax(np.hypot((x + .06) / .34, (y + .05) / .19) * .19 - .19 + .03 * noise(x, y, 0 * z, 24), np.abs(z - H - .001) - .004, .003), lumpy(0xFBF7EE, 0xE8DCC4, .4, 60), (-.44, .32, -.27, .17, H - .004, H + .006), .002)
    c.P(lambda x, y, z: smax(np.hypot((x + .13) / .17, (y + .06) / .125) * .125 - .125 + .010 * noise(x, y, 0 * z, 30), np.abs(z - H - .012) - .011, .010), lumpy(0xF2DDB4, 0xE0C28C, .35, 30), (-.32, .06, -.20, .08, H, H + .026), .003)
    with c.at((-.12, -.055, H + .052), az=20): c.rod((-.12, 0, 0), (.12, 0, 0), .029, oak(0)); [c.rod((s * .125, 0, 0), (s * .185, 0, 0), .012, 0xB33A2E, .015) for s in (1, -1)]
    c.ball((.20, -.09, H + .035), (.075, .070, .045), lumpy(0xF2DDB4, 0xE0C28C, .3, 30), lump=.003, f=30)
    for x, y in ((.38, .11), (.38, -.12)): basket(c, (x, y, H), .115, .085, .06, rows=4, n=20); c.P(lambda x_, y_, z, x=x, y=y: ell(x_, y_, z, (x, y, H + .055), (.098, .068, .050)) + .004 * np.exp(-((x_ - x - .5 * (y_ - y)) / .005) ** 2) * (z > H + .06), lumpy(0xF0D8AC, 0xFBF7EE, .6, 50), (x - .10, x + .10, y - .07, y + .07, H + .01, H + .11), .002)
    c.cup((-.44, .13, H), .085, .095, 0x8FA8BC, .009, r0=.060, fill=0xFBF7EE, level=.9); c.rod((-.43, .12, H + .08), (-.36, .06, H + .16), .009, OAK)
    for i, (x, y) in enumerate(((.03, .17), (.12, .19), (-.08, .19))): c.torus((x, y, H + .010), .028, .0042, BRASS, flat=2.6)
    c.ball((-.26, .02, .185 + .12), (.17, .15, .13), lumpy(0xEFE6D0, 0xCDBF9C, .5, 30), lump=.006, f=22); c.box((.16, .0, .185), (.36, .28, .16), stripes(0xC8CCCA, 0xA4AAAA, .05, 2), .012)
@prop('baguettes', .0036, 5000)
def _(c):   # a tall basket of them, one wrapped to go
    basket(c, (0, 0, 0), .165, .150, .40, rows=13, n=24, flare=.14); c.cyl((0, 0, .02), .12, .25, 0x6A4A28, .01); r = random.Random(7)
    for i in range(7):
        a = i * 2.4; q = .036 * math.sqrt(i + .3); L = .60 + r.uniform(-.05, .06)
        with c.at((q * math.cos(a) * .8, q * math.sin(a) * .8, .12), ax=-math.sin(a) * q * 90, ay=math.cos(a) * q * 90):
            c.P(lambda x, y, z, L=L: cap(x, y, z, (0, 0, 0), (0, 0, L), .043, .032) + .005 * np.abs(np.sin((z + x * .5) * 27)) ** 14 * (y < .01), lambda x, y, z, L=L: mix(lumpy(0xC98A44, 0xA05E24, .5, 40)(x, y, z), 0xF0D29A, .8 * np.abs(np.sin((z + x * .5) * 27)) ** 14 * (y < .01)), (-.047, .047, -.047, .047, -.03, L + .03), .002)
            if i == 1: c.lathe([(0, .22), (.044, .22), (.044, .46), (0, .46)], stripes(CREAM, 0xC9685A, .05, 2), (0, 0, 0), .002)
@prop('ginger_house', .0024, 3600)
def _(c):   # the gingerbread house for the raffle, a gumdrop short
    G_, G_D, IC = 0xA8642E, 0x7E4418, 0xFBF7EE; c.cyl((0, 0, 0), .165, .012, wood(0), .004); c.P(lambda x, y, z: smax(np.hypot(x, y) - .150 + .008 * noise(x, y, 0 * z, 40), np.abs(z - .014) - .007, .005), IC, (-.16, .16, -.16, .16, .008, .022), .002)
    w, d, h, rf = .085, .068, .095, .078
    c.P(lambda x, y, z: smax(poly2(y, z - .018, [(-d, 0), (d, 0), (d, h), (0, h + rf * .82), (-d, h)]) - .002, np.abs(x) - w, .003), lumpy(G_, G_D, .5, 90), (-w, w, -d - .004, d + .004, .016, .20))
    for s in (1, -1):
        with c.at((0, s * .043, .018 + h + .038), ax=s * -43):
            c.box((0, 0, 0), (.198, .118, .011), lumpy(G_, G_D, .5, 90), .003); c.P(lambda x, y, z, s=s: smax(smax(np.abs(x) - .102, np.abs(y) - .062 - .007 * np.sin(x * 130), .004), np.abs(z - .013) - .0045, .003), IC, (-.104, .104, -.072, .072, .007, .019), .001)
            for i in range(4):
                for j in range(2): c.ball((-.066 + i * .044, -.028 + j * .052, .020), (.0088, .0088, .0068), (0xC0342A, 0x5C9A4A, 0xE2B53A, 0x5A8AC0)[(i + j * 2) % 4])
    c.box((-.045, .025, .13), (.034, .034, .085), G_, .003); c.ball((-.045, .025, .216), (.023, .023, .011), IC)
    F = -d - .002; c.box((0, F, .018), (.036, .008, .060), 0x6A3414, .006); c.torus((0, F - .003, .048), .024, .0036, IC, axis=1, arc=lambda x, z: -z - .010); c.ball((.010, F - .006, .048), .0032, 0xE2B53A)
    for s in (1, -1): c.box((s * .052, F, .058), (.028, .007, .028), 0xF2D27A, .002); c.box((s * .052, F - .003, .070), (.030, .004, .0036), IC, .001); c.box((s * .052, F - .003, .057), (.0036, .004, .030), IC, .001)
    for i in range(5): a = -2.4 + i * .42; c.ball((.125 * math.cos(a), .125 * math.sin(a), .026), (.013, .013, .012), (0xC0342A, 0x5C9A4A, 0xE2B53A, 0xC0342A, 0x8A5AA0)[i])
    for s in (1, -1): c.lathe([(0, 0), (.026, 0), (.018, .026), (.021, .026), (.012, .052), (.015, .052), (0, .085)], 0x4F8A4A, (s * .122, .0, .018), .002)
@prop('starter', .002, 1700)
def _(c):   # the sourdough starter has a name
    c.lathe([(0, 0), (.052, 0), (.055, .02), (.055, .115), (.046, .130), (.046, .14), (0, .14)], lambda x, y, z: mix(paint(len(x), 0xF0DFB8), 0xD5E2DE, ss(z, .092, .097)), (0, 0, 0), .003)
    for i in range(16): a = i * 2.4; c.ball((.0555 * math.cos(a), .0555 * math.sin(a), .020 + (i * .0113 % .066)), .0052, 0xDCC48E, k=.002)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - (.050 + .008 * np.sin(np.arctan2(y, x) * 8) + (.150 - z) * .45), np.abs(z - .136) - .018, .005), check(CREAM, 0xC9685A, .020), (-.08, .08, -.08, .08, .115, .156), .002); c.torus((0, 0, .131), .052, .0036, 0xB33A2E)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .058) - .0018, smax(np.abs(x) - .042, np.abs(z - .060) - .019, .003), .001), 0xF6F0DC, (-.045, .045, -.063, 0, .035, .082), .0008); c.text('DOUG', (0, -.0595, .060), .019, 0x5A3420, th=.006)
    with c.at((.088, -.01, 0), az=12): c.rod((0, -.06, .007), (0, .065, .007), .0068, OAK); c.ball((0, .085, .007), (.017, .027, .007), OAK)
@prop('apron_hooks', .003, 2600)
def _(c):   # her apron, floury hand prints and all, and the oven mitts; back on y 0
    c.box((0, -.010, .86), (.52, .020, .055), wood(0), .006)
    for x in (-.11, .15, .205): c.line([(x, -.018, .888), (x, -.046, .880), (x, -.052, .898)], .0070, BRASS)
    c.line([(-.185, -.030, .72), (-.150, -.036, .82), (-.11, -.044, .894), (-.07, -.036, .82), (-.035, -.030, .72)], .0075, 0xC9685A)
    out = [(-.20, .72), (-.02, .72), (.0, .56), (.045, .46), (.03, .06), (-.25, .06), (-.265, .46), (-.22, .56)]
    def ap(x, y, z): f = .011 * np.sin(x * 44 + .6) * ss(z, .60, .10); return smax(poly2(x, z, out) - .010, np.abs(y + .030 - f) - .0085, .006)
    def print_(x, z, X, Z): return np.minimum(np.hypot((x - X) / 1.0, z - Z) - .024, np.minimum.reduce([np.hypot(np.maximum(np.abs(z - Z - .045) - .016, 0), x - X - o) - .0065 for o in (-.021, -.007, .007, .021)]))
    c.P(ap, lambda x, y, z: mix(mix(stripes(0xE8B4A8, 0xF4E6D8, .032, 0)(x, y, z), 0xC9685A, 1.0 * (z < .085)), 0xFFFFFF, .85 * ss(np.minimum(print_(x, z, -.19, .33), print_(x, z, -.03, .30)), .004, -.004)), (-.29, .07, -.056, -.008, .04, .74), .002)
    c.box((-.11, -.044, .38), (.17, .012, .11), 0xC9685A, .005)
    for x, a, col in ((.15, 4, 0x4F7A74), (.225, -5, 0x4F7A74)):
        with c.at((x, -.034, .885), ay=a):
            c.torus((0, 0, -.012), .013, .0038, CREAM, axis=1); c.box((0, 0, -.070), (.080, .034, .048), CREAM, .010); c.ball((0, 0, -.150), (.046, .021, .098), lumpy(col, 0x2F5450, .4, 80), k=.01); c.rod((-.030, 0, -.110), (-.058, 0, -.165), .018, col, .015, k=.012)
@prop('crock_shelf', .003, 3400)
def _(c):   # flour, rye and sugar on a wall shelf, a whisk and spoons hung under it; back on y 0
    c.box((0, -.085, .20), (.86, .170, .026), wood(0), .006)
    for s in (1, -1): c.P(lambda x, y, z, s=s: smax(poly2(-y, z, [(0, .06), (0, .20), (.13, .20), (.10, .185), (.03, .12)]) - .004, np.abs(x - s * .34) - .013, .003), wood(2), (s * .34 - .014, s * .34 + .014, -.14, 0, .05, .21))
    for x, t, r, h, col in ((-.27, 'FLOUR', .072, .17, 0xE8DCC0), (-.09, 'RYE', .062, .145, 0xB98A5A), (.07, 'SUGAR', .056, .125, 0x8FA8BC)):
        c.lathe([(0, 0), (r * .86, 0), (r, h * .2), (r, h * .72), (r * .86, h * .84), (0, h * .84)], lambda x_, y, z, col=col, h=h: mix(paint(len(x_), col), 0x5A3420, .8 * ((np.abs(z - .226 - h * .12) < .003))), (x, -.090, .226), .004); c.cyl((x, -.090, .226 + h * .83), r * .93, h * .10, 0x7A4A2A, .004); c.ball((x, -.090, .226 + h * 1.0), .013, 0x7A4A2A); c.text(t, (x, -.090 - r, .226 + h * .45), .022, 0x5A3420, th=.007)
    c.line([(.19, -.08, .232), (.19, -.08, .30), (.215, -.08, .335)], .004, 0x7A8A4A); book(c, (.235, -.085, .226), .035, .12, .15, 0xB33A2E, 0, band=None); book(c, (.285, -.085, .226), .042, .115, .165, 0x4F7A74, 0, band=None); c.box((.345, -.085, .226), (.05, .09, .06), 0xE2B53A, .006)
    for x, k in ((-.20, 0), (-.10, 1), (.02, 1), (.14, 2)):
        c.rod((x, -.09, .200), (x, -.09, .180), .0045, BRASS); c.rod((x, -.09, .185), (x, -.09, .085), .0072, OAK, .006)
        if k == 0: [c.line([(x, -.09, .09), (x + .022 * math.cos(q), -.09 + .022 * math.sin(q), .045), (x + .015 * math.cos(q), -.09 + .015 * math.sin(q), .008), (x, -.09, -.004)], .0026, STEEL) for q in np.linspace(0, tau, 7)[:-1]]
        elif k == 1: c.ball((x, -.09, .055), (.022, .008, .034), OAK)
        else: c.box((x, -.09, .010), (.044, .009, .080), 0xC9685A, .004)

# ---------------------------------------------------------------- The Scoop: nobody's behind the counter, so the props say hello
def scoop(c, at, r, col, dark): c.P(lambda x, y, z: smin(ell(x, y, z, at, (r, r, r * .94)), np.hypot(np.hypot(x - at[0], y - at[1]) - r * .86, z - at[2] + r * .42) - r * .20 - r * .06 * np.sin(np.arctan2(y - at[1], x - at[0]) * 9), r * .18) - r * .028 * noise(x, y, z, 5.5 / r), lumpy(col, dark, .45, 3.2 / r), sum(((v - r * 1.2, v + r * 1.2) for v in at), ()), r * .05)
def waffle(c, at, r, h, col=0xDDA452, dark=0xA86A28):   # a cone standing on its point: `at` the point
    g = pi * 2 / 12
    def pat(x, y, z): t = np.arctan2(y - at[1], x - at[0]); v = (z - at[2]) / h; return np.maximum(np.abs(np.sin(t * 6 + v * 9)) ** 14, np.abs(np.sin(t * 6 - v * 9)) ** 14)
    c.P(lambda x, y, z: smax((np.hypot(x - at[0], y - at[1]) - r * np.clip((z - at[2]) / h, 0, 1)) * .95 - .02 * r, np.abs(z - at[2] - h / 2) - h / 2, r * .06) + r * .05 * pat(x, y, z), lambda x, y, z: mix(paint(len(x), col), dark, .75 * pat(x, y, z)), (at[0] - r * 1.1, at[0] + r * 1.1, at[1] - r * 1.1, at[1] + r * 1.1, at[2], at[2] + h), r * .04)
@prop('big_cone', .006, 5200)
def _(c):   # the giant cone by the window, pleased to see you
    c.cyl((0, 0, 0), .21, .05, 0xF2ECDC, .012); c.cyl((0, 0, .045), .17, .03, 0xC0342A, .010); waffle(c, (0, 0, .05), .185, .68)
    scoop(c, (0, 0, .83), .205, 0xF0A8B4, 0xE08A9A); scoop(c, (.0, .0, 1.09), .165, 0xF6EBCF, 0xE4CFA0); c.ball((.01, 0, 1.30), .055, 0xB3181E); c.line([(.01, 0, 1.345), (.025, 0, 1.40), (.06, .0, 1.435)], .007, 0x5A7A34)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, 1.10), (.172, .172, .162)), 1.165 + .035 * np.sin(np.arctan2(y, x) * 4 + .8) + .018 * np.sin(np.arctan2(y, x) * 7) - z, .012), 0x5A2E18, (-.18, .18, -.18, .18, 1.09, 1.27), .003)
    for s in (1, -1): c.ball((s * .062, -.186, .865), (.020, .014, .027), INK, k=.002); c.ball((s * .062 + .006, -.199, .876), .0055, 0xFFFFFF, k=.001); c.ball((s * .112, -.165, .815), (.026, .012, .016), 0xE0707E, k=.004)
    c.line([(-.036, -.198, .822), (-.018, -.206, .806), (.018, -.206, .806), (.036, -.198, .822)], .0068, INK)
    r = random.Random(3)
    for i in range(26):
        a, b = r.uniform(0, tau), r.uniform(.15, .55); d = np.array([math.cos(a) * math.sin(b * pi), math.sin(a) * math.sin(b * pi), math.cos(b * pi)]); p = np.array([0, 0, 1.10]) + d * np.array([.170, .170, .160]); t = np.cross(d, [r.uniform(-1, 1), r.uniform(-1, 1), .4]); t = t / np.linalg.norm(t) * .012
        if p[2] > 1.16: c.rod(tuple(p - t), tuple(p + t), .0068, r.choice((0xE2B53A, 0x5AA0C8, 0x7AB05A, 0xE87A94, 0xFFFFFF)), k=.001)
@prop('sundae', .0022, 2500)
def _(c):   # hot fudge, a wafer, two spoons: for sharing
    c.lathe([(0, 0), (.050, 0), (.048, .008), (.013, .018), (.012, .045), (.040, .062), (.070, .115), (.066, .115), (0, .10)], 0xBFD8DC, (0, 0, 0), .003, ribs=10, rib=.003)
    scoop(c, (-.028, -.012, .132), .038, 0xF6EBCF, 0xE4CFA0); scoop(c, (.030, -.008, .132), .038, 0xF0A8B4, 0xE08A9A); scoop(c, (0, .026, .138), .038, 0x7A4A2E, 0x5A3018)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .162), (.050, .046, .026)) - .006 * np.sin(np.arctan2(y, x) * 5), .148 + .010 * np.sin(np.arctan2(y, x) * 5 + 1) - z, .005), 0x4A2412, (-.06, .06, -.06, .06, .13, .20), .004)
    c.P(lambda x, y, z: np.minimum(ell(x, y, z, (0, 0, .188), (.030, .030, .014)), ell(x, y, z, (0, 0, .202), (.018, .018, .016))) - .002 * np.sin(np.arctan2(y, x) * 5 + z * 300), 0xFFF9F0, (-.036, .036, -.036, .036, .17, .225), .003); c.ball((0, -.002, .226), .0125, 0xB3181E); c.line([(0, -.002, .236), (.006, 0, .254)], .0017, 0x5A7A34)
    with c.at((.034, .030, .15), ay=24, ax=-10): c.box((0, 0, 0), (.032, .006, .085), check(0xDDA452, 0xB0742E, .012, (0, 2)), .002)
    for x, a in ((.088, 8), (-.090, -12)):
        with c.at((x, -.01, 0), az=a): c.rod((0, -.065, .005), (0, .05, .005), .0038, STEEL); c.ball((0, .068, .005), (.011, .020, .004), STEEL)
@prop('split_boat', .0022, 2500)
def _(c):   # a banana split
    c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (0, 0, .070), (.155, .070, .062))) - .005, z - .066, .004), 0xBFD8DC, (-.16, .16, -.075, .075, 0, .07)); c.lathe([(0, 0), (.045, 0), (.030, .014), (0, .014)], 0xBFD8DC, (0, 0, 0), .003, sq=.7)
    for s in (1, -1): c.line([(-.135, s * .034, .078), (-.07, s * .046, .058), (.07, s * .046, .058), (.135, s * .034, .078)], .0175, lumpy(0xF6E7A8, 0xE0C060, .4, 60), .013)
    for x, a, b, t in ((-.072, 0xF6EBCF, 0xE4CFA0, 0xB3181E), (0, 0x7A4A2E, 0x5A3018, 0xFFF4E0), (.072, 0xF0A8B4, 0xE08A9A, 0x4A2412)):
        scoop(c, (x, 0, .083), .036, a, b); c.P(lambda x_, y, z, x=x: smax(ell(x_, y, z, (x, 0, .088), (.036, .036, .034)), .098 + .008 * np.sin(np.arctan2(y, x_ - x) * 4) - z, .004), t, (x - .04, x + .04, -.04, .04, .085, .125), .002); c.ball((x, 0, .128), .0115, 0xB3181E)
@prop('topping_tray', .0022, 3000)
def _(c):   # sprinkles, cherries, nuts and fudge, each with its spoon
    c.box((0, 0, 0), (.44, .13, .016), oak(0), .005); r = random.Random(11)
    for i, (x, col) in enumerate(((-.16, 0xF6E7D0), (-.053, 0xA3161C), (.053, 0xC89050), (.16, 0x4A2412))):
        c.cup((x, 0, .014), .045, .062, 0xE8EEEC, .005, r0=.036, fill=col, level=.84); c.torus((x, 0, .073), .043, .003, (0x5AA0C8, 0xC0342A, 0xE2B53A, 0x5C9A4A)[i])
        for j in range((26, 9, 14, 0)[i]):
            a = j * 2.4; q = (.0062, .0115, .0090)[i] * math.sqrt(j); p = (x + q * math.cos(a), q * math.sin(a), .070)
            if i == 0: b = r.uniform(0, pi); c.rod((p[0] - .005 * math.cos(b), p[1] - .005 * math.sin(b), .069), (p[0] + .005 * math.cos(b), p[1] + .005 * math.sin(b), .070), .0024, r.choice((0xC0342A, 0xE2B53A, 0x5AA0C8, 0x7AB05A, 0xE87A94)), k=.0004)
            elif i == 1: c.ball(p, .0115, 0xB3181E, k=.001)
            else: c.ball((p[0], p[1], .069), (.0075, .0055, .0055), r.choice((0xC89050, 0x9A6430, 0xDDB070)), k=.001)
        c.rod((x + .015, .015, .070), (x + .040, .052, .122), .0036, STEEL)
@prop('penguin', .0028, 3000)
def _(c):   # the Scoop's penguin, holding a cone, paper hat on
    c.lathe([(0, 0), (.075, 0), (.105, .05), (.108, .11), (.082, .19), (0, .20)], lambda x, y, z: mix(paint(len(x), 0x2E3A4A), 0xF8F4EA, ss(np.hypot(x / .075, (z - .10) / .092) - 1, .05, -.05) * (y < 0)), (0, 0, .012), .008)
    c.ball((0, 0, .235), (.080, .076, .072), lambda x, y, z: mix(paint(len(x), 0x2E3A4A), 0xF8F4EA, ss(np.minimum(np.hypot((x - .028) / .036, (z - .238) / .042), np.hypot((x + .028) / .036, (z - .238) / .042)) - 1, .06, -.06) * (y < 0)), k=.02)
    for s in (1, -1): c.ball((s * .028, -.071, .245), (.0085, .006, .011), INK, k=.001); c.ball((s * .030, -.077, .249), .0026, 0xFFFFFF, k=.0005); c.ball((s * .046, -.062, .222), (.011, .006, .007), 0xF0A0A0, k=.002); c.ball((s * .042, -.045, .010), (.034, .050, .012), 0xE8962E, k=.004)
    c.rod((0, -.070, .228), (0, -.096, .222), .013, 0xE8962E, .003, k=.003)
    with c.at((-.100, .0, .150), ay=22): c.ball((0, 0, -.045), (.018, .032, .062), 0x2E3A4A, k=.01)
    c.rod((.088, -.01, .155), (.108, -.075, .140), .021, 0x2E3A4A, .017, k=.01); waffle(c, (.112, -.092, .085), .026, .085); scoop(c, (.112, -.092, .188), .030, 0xA8DCC0, 0x7ABE9C); c.ball((.112, -.092, .222), .0085, 0xB3181E)
    c.P(lambda x, y, z: smax(np.hypot(x / 1.0, y / .55) - .066 - .10 * (z - .29), np.abs(z - .318) - .032, .004), stripes(0xF8F4EA, 0xC0342A, .030, 0), (-.08, .08, -.05, .05, .28, .352), .003); c.torus((0, 0, .184), .084, .015, 0xC0342A); c.rod((.03, -.082, .175), (.04, -.098, .115), .013, 0xC0342A, .015)
@prop('clown_cone', .0022, 2000)
def _(c):   # a scoop upside down in a dish, cone for a hat: the children's special
    plate(c, (0, 0, 0), .088, 0xF2ECDC, 0x5AA0C8); scoop(c, (0, 0, .055), .050, 0xF6EBCF, 0xE4CFA0)
    with c.at((.004, .004, .185), ax=180): waffle(c, (0, 0, 0), .042, .095)
    for s in (1, -1): c.ball((s * .018, -.046, .066), .0062, (0x5AA0C8), k=.0006)
    c.ball((0, -.051, .054), .0085, 0xB3181E); c.line([(-.018, -.047, .040), (0, -.052, .033), (.018, -.047, .040)], .0032, 0xB3181E)
    for i in range(9): a = i * tau / 9; c.ball((.052 * math.cos(a), .052 * math.sin(a), .019), (.013, .013, .010), (0xF0A8B4, 0xA8DCC0, 0xF6E090)[i % 3])
@prop('teddy', .0036, 2400)
def _(c):   # a child's bear, saved a seat
    b, bd = 0xB07A44, 0x86562A; f = lambda h=b: lumpy(h, bd, .5, 60)
    c.ball((0, .0, .105), (.085, .075, .100), f(), lump=.003); c.ball((0, -.045, .100), (.055, .042, .068), lumpy(0xDDBB8A, 0xC09A62, .4, 60)); c.ball((0, -.010, .250), (.080, .074, .074), f(), lump=.003); c.ball((0, -.072, .232), (.034, .026, .027), 0xDDBB8A); c.ball((0, -.098, .242), (.011, .008, .008), INK, k=.001)
    for s in (1, -1): c.ball((s * .060, -.005, .315), (.028, .016, .028), f()); c.ball((s * .060, -.017, .315), (.016, .008, .016), 0xDDBB8A); c.ball((s * .030, -.078, .262), .0080, INK, k=.0008); c.rod((s * .080, -.010, .165), (s * .105, -.055, .095), .029, f(), .026, k=.01); c.rod((s * .048, -.040, .045), (s * .075, -.125, .036), .038, f(), .034, k=.01); c.ball((s * .078, -.155, .040), (.026, .010, .028), 0xDDBB8A, k=.002)
    for s in (1, -1): c.ball((s * .024, -.072, .182), (.024, .011, .016), 0x3F6A8A)
    c.ball((0, -.076, .182), .010, 0x2E4A66)

# ---------------------------------------------------------------- Hollis Oil & Gas: Ray's long nights, and Dell's bay next door
@prop('night_shift', .0022, 2900)
def _(c):   # the transistor radio, a crossword, coffee
    c.box((-.12, .02, 0), (.19, .062, .125), 0x3F7A74, .016); c.P(lambda x, y, z: smax(rbox(x, y, z, (-.165, -.012, .062), (.038, .004, .044), .004), np.full(x.shape, -1.0), .001) - .0016 * np.sin(x * 480) * np.sin(z * 480), lambda x, y, z: mix(paint(len(x), 0xE8DCC0), 0x6A6252, .7 * ss(np.sin(x * 480) * np.sin(z * 480), 0, -1)), (-.21, -.12, -.02, -.004, .015, .11), .001)
    c.box((-.070, -.012, .070), (.066, .006, .030), 0xF2E2B0, .002); c.box((-.058, -.016, .071), (.003, .004, .028), 0xC0342A, .0005)
    for x in (-.090, -.050):
        with c.at((x, -.010, .038), ax=90): c.cyl((0, 0, 0), .013, .012, CREAM, .003)
    c.line([(-.20, .02, .122), (-.18, .02, .150), (-.06, .02, .150), (-.04, .02, .122)], .0075, 0x5A3420); c.rod((-.045, .04, .12), (.035, .055, .30), .0028, STEEL); c.ball((.035, .055, .302), .0055, STEEL)
    with c.at((.08, -.055, 0), az=14):
        c.box((0, 0, 0), (.17, .125, .006), 0xEDE6D2, .002)
        c.box((-.030, .004, .0045), (.090, .090, .003), lambda x, y, z: mix(paint(len(x), 0xF8F4E6), INK, 1.0 * ((np.floor((x + .2) / .015) * 7 + np.floor((y + .2) / .015) * 3) % 5 == 0) + .5 * ((np.abs(((x + .2) / .015) % 1 - .5) > .43) | (np.abs(((y + .2) / .015) % 1 - .5) > .43))), .0006, k=.0005); [c.box((.048, .038 - i * .014, .0045), (.040 - .008 * (i % 3), .004, .0022), 0x8A8478, .0006, k=.0005) for i in range(6)]
    pencil(c, (.06, -.10, .010), (.13, -.03, .011)); mug(c, (.135, .075, 0), 0xC0342A, az=-20, txt='RAY', ink=CREAM)
@prop('jerky_jar', .0022, 2200)
def _(c):   # jerky by the piece, and a moose on a spring
    c.lathe([(0, 0), (.058, 0), (.064, .03), (.064, .135), (.052, .155), (0, .155)], lambda x, y, z: mix(paint(len(x), 0xC9D8D2), 0x7A2E1C, ss(z, .125, .115) * (.75 + .25 * np.sin(np.arctan2(y, x) * 14 + z * 40))), (-.06, .0, 0), .004); c.cyl((-.06, 0, .152), .056, .022, 0xC0342A, .006); c.ball((-.06, 0, .180), .013, 0xC0342A)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x + .06, y) - .0675) - .002, smax(np.abs(x + .06) - .048, np.abs(z - .080) - .022, .003), .001), 0xF4E2B0, (-.11, -.01, -.075, 0, .05, .11), .0008); c.text('JERKY', (-.06, -.0695, .080), .0145, 0x5A2012, th=.007)
    c.cyl((.075, -.01, 0), .032, .012, INK, .003); c.ball((.075, -.008, .045), (.032, .036, .034), 0x7A5232); [c.rod((.075 + s * .018, -.010, .03), (.075 + s * .020, -.012, .010), .011, 0x5A3A22) for s in (1, -1)]
    c.rod((.075, -.014, .070), (.075, -.018, .092), .008, STEEL); c.ball((.075, -.022, .115), (.026, .028, .027), 0x7A5232); c.ball((.075, -.050, .104), (.021, .022, .018), 0x9A7048, k=.008)
    for s in (1, -1): c.ball((.075 + s * .012, -.046, .124), .0040, INK, k=.0005); c.line([(.075 + s * .016, -.016, .134), (.075 + s * .042, -.014, .146), (.075 + s * .056, -.016, .172)], .0066, 0xD9C09A, .004); c.line([(.075 + s * .040, -.014, .145), (.075 + s * .036, -.016, .170)], .0055, 0xD9C09A, .0036)
@prop('bait_box', .0028, 3400)
def _(c):   # the tackle box open, lures out, two tubs of worms
    def tub(at, az):
        with c.at(at, az=az): c.lathe([(0, 0), (.040, 0), (.052, .075), (0, .075)], 0xF2ECDC, (0, 0, 0), .003); c.cyl((0, 0, .073), .055, .010, 0x5C9A4A, .003); c.text('WORMS', (0, -.046, .040), .0125, 0x7A3A2A, th=.007)
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .055), (.155, .085, .058), .010), -rbox(x, y, z, (0, 0, .075), (.143, .073, .055), .006), .002), lumpy(0x4F6E3A, 0x33502A, .4, 40), (-.16, .16, -.09, .09, 0, .115)); c.box((0, 0, .05), (.28, .14, .030), 0x3A3A34, .004)
    with c.at((0, .085, .112), ax=-20): c.P(lambda x, y, z: smax(rbox(x, y, z, (0, .022, .080), (.155, .024, .083), .010), -rbox(x, y, z, (0, .006, .080), (.143, .026, .071), .006), .002), lumpy(0x4F6E3A, 0x33502A, .4, 40), (-.16, .16, -.004, .05, 0, .165))
    for y, z in ((.030, .098), (-.035, .080)): c.box((0, y, z), (.275, .058, .006), 0xC8B484, .002); [c.box((-.092 + i * .046, y, z + .004), (.004, .056, .014), 0xC8B484, .001) for i in range(5)]
    cs = ((0xC0342A, CREAM), (0xE2B53A, 0x5C9A4A), (0x5AA0C8, CREAM), (0xE8762E, 0xE2B53A), (0x8A5AA0, 0xF0A8B4), (0x5C9A4A, CREAM))
    for i, (a, b) in enumerate(cs):
        for y, z in ((.030, .112), (-.035, .094)): c.ball((-.115 + i * .046, y, z), (.0095, .021, .0085), lambda x, y_, z_, a=a, b=b, Y=y: mix(paint(len(x), a), b, ss(y_, Y - .002, Y + .002)), k=.0008); c.torus((-.115 + i * .046, y - .024, z), .005, .0013, STEEL, axis=0)
    for x, y, h in ((.20, -.095, 0xC0342A), (.235, -.055, 0xE8762E)): c.ball((x, y, .020), .020, lambda X, Y, Z, h=h: mix(paint(len(X), 0xF8F4EA), h, ss(Z, .019, .021))); c.rod((x, y, .036), (x, y, .052), .003, INK)
    tub((-.225, -.015, 0), 14); tub((-.215, .015, .083), -20)
@prop('donut_box', .0024, 2600)
def _(c):   # half a dozen, less two; the lid up
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .024), (.130, .090, .025), .004), -rbox(x, y, z, (0, 0, .040), (.124, .084, .030), .003), .001), 0xF0A8B4, (-.135, .135, -.095, .095, 0, .05)); c.box((0, 0, .002), (.246, .166, .009), 0xFBF4EA, .002)
    with c.at((0, .092, .046), ax=-14): c.box((0, 0, 0), (.260, .006, .165), 0xF0A8B4, .003); c.text('DONUTS', (0, -.004, .085), .034, 0xC0342A, th=.003)
    r = random.Random(5)
    for i, (x, y, k) in enumerate(((-.082, -.040, 0), (0, -.040, 1), (-.082, .040, 2), (.082, .040, 0))):
        ic = (0xE87A94, 0x5A2E18, 0xFBF4EA)[k]; c.torus((x, y, .028), .023, .0145, lumpy(0xD89A4E, 0xB0702E, .4, 90)); c.P(lambda X, Y, Z, x=x, y=y: smax(np.hypot(np.hypot(X - x, Y - y) - .023, Z - .030) - .0165, .030 + .003 * np.sin(np.arctan2(Y - y, X - x) * 6) - Z, .003), ic, (x - .042, x + .042, y - .042, y + .042, .025, .049), .001)
        for j in range(12): a = j * tau / 12 + r.uniform(-.2, .2); q = .023 + r.uniform(-.007, .007); b = r.uniform(0, pi); p = (x + q * math.cos(a), y + q * math.sin(a)); c.rod((p[0] - .003 * math.cos(b), p[1] - .003 * math.sin(b), .0465), (p[0] + .003 * math.cos(b), p[1] + .003 * math.sin(b), .0465), .0017, r.choice((0xE2B53A, 0x5AA0C8, 0xFFFFFF, 0x7AB05A)), k=.0004)
    for i in range(5): c.ball((.05 + r.random() * .06, -.065 + r.random() * .05, .012), .0035, 0xD89A4E, k=.001)
@prop('firewood', .0046, 3400)
def _(c):   # bundles for the cabins up the road, tied with twine, a price on the top one
    r = random.Random(4)
    def log(p, R, L, a):
        def col(x, y, z): q = np.hypot(x - p[0], z - p[2]); e = np.abs(y - p[1]) > L / 2 - .010; o = lumpy(0x6A4A34, 0x3E2A1C, .7, 80)(x, y, z); w = mix(paint(len(x), 0xE0BC84), 0xB08850, .7 * ss(np.sin(q * 420), .1, 1)); return np.where(e[:, None], w, o)
        c.P(lambda x, y, z: smax(np.hypot(x - p[0], (z - p[2])) - R - .0022 * np.sin(np.arctan2(z - p[2], x - p[0]) * 7 + y * 12 + a) , np.abs(y - p[1]) - L / 2, .006), col, (p[0] - R - .005, p[0] + R + .005, p[1] - L / 2, p[1] + L / 2, p[2] - R - .005, p[2] + R + .005), .002)
    def bundle(x0, z0):
        for i, (x, z) in enumerate(((-.095, 0), (0, 0), (.095, 0), (-.048, .083), (.048, .083), (0, .166))): log((x0 + x, r.uniform(-.01, .01), z0 + .050 + z), .046 + r.uniform(-.003, .002), .34, i)
        for y in (-.085, .085): c.line([(x0 - .150, y, z0 + .030), (x0 - .100, y, z0 + .140), (x0 - .040, y, z0 + .250), (x0 + .040, y, z0 + .250), (x0 + .100, y, z0 + .140), (x0 + .150, y, z0 + .030)], .0060, 0xE2CFA0)
    bundle(-.165, 0); bundle(.165, 0); bundle(0, .222)
    with c.at((.0, -.176, .33), ay=5): c.box((0, 0, -.035), (.13, .006, .070), 0xF4E2B0, .003); c.text('WOOD 3', (0, -.004, 0), .021, 0x7A2E1C, th=.003)
@prop('carburetor', .0024, 3400)
def _(c):   # a carburettor in bits on yesterday's paper, screws in a tin
    with c.at(az=4): c.box((0, 0, 0), (.42, .30, .006), lumpy(0xE6DFCC, 0xD0C6AC, .3, 20), .001); [c.box((-.10 + .2 * (i % 2), .115 - .021 * (i // 2), .0045), (.15 - .02 * (i % 3), .007, .0032), 0x9A9484, .001, k=.0004) for i in range(22)]; c.text('LAKE TROUT', (-.07, .133, .006), .016, 0x3A362E, th=.002, up=True)
    c.box((-.05, .02, .004), (.105, .085, .060), lumpy(STEEL, STEEL_D, .5, 60), .012); c.lathe([(0, 0), (.040, 0), (.040, .045), (.046, .052), (.046, .062), (.032, .062), (.030, .020), (0, .020)], lumpy(STEEL, STEEL_D, .4, 60), (-.05, .02, .060), .003); c.rod((-.115, .02, .035), (-.005 + .04, .02, .035), .014, BRASS)
    with c.at((-.05, .02, .098), ay=24): c.box((0, 0, 0), (.056, .056, .004), BRASS, .002)
    c.box((-.105, -.005, .020), (.022, .040, .030), STEEL_D, .005); c.rod((-.01, -.025, .050), (.035, -.050, .055), .005, STEEL)
    for x, y, R in ((.09, .06, .022), (.145, .055, .016), (.10, -.01, .013)): c.torus((x, y, .008), R, .0052, (BRASS, STEEL, 0x5A3420)[int(R * 1000) % 3])
    c.lathe([(0, 0), (.044, 0), (.044, .022), (.038, .022), (.038, .006), (0, .006)], 0xB33A2E, (.135, -.085, .003), .002); r = random.Random(6); [c.rod((.135 + r.uniform(-.022, .022), -.085 + r.uniform(-.022, .022), .014), (.135 + r.uniform(-.022, .022), -.085 + r.uniform(-.022, .022), .016), .0036, r.choice((STEEL, BRASS))) for i in range(9)]
    with c.at((-.02, -.105, .003), az=-8): c.rod((-.10, 0, .012), (-.03, 0, .012), .0125, 0xE2B53A, .010); c.rod((-.03, 0, .012), (.055, 0, .010), .0038, STEEL)
    cloth(c, (-.17, -.07, .003), .11, .10, lumpy(0xB33A2E, 0x5A2018, .6, 40), 20, .005, .010, 60)
@prop('dell_lunch', .0024, 2900)
def _(c):   # a domed lunch tin, open: sandwich, apple, a note from Ray
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .050), (.120, .070, .052), .010), -rbox(x, y, z, (0, 0, .070), (.111, .061, .050), .007), .002), lumpy(0x3F6A8A, 0x2A4A66, .4, 40), (-.125, .125, -.075, .075, 0, .105)); c.box((0, 0, .012), (.218, .118, .020), 0xF2ECDC, .004)
    with c.at((0, .072, .100), ax=-16): c.P(lambda x, y, z: smax(np.abs(smax(np.hypot(np.maximum(-y + .000, 0), np.maximum(np.abs(z - .068) - .0, 0)) - .066, np.abs(x) - .120, .006)) - .0045, -(-y + .008), .002), lumpy(0x3F6A8A, 0x2A4A66, .4, 40), (-.125, .125, -.075, .010, 0, .14)); c.box((0, .003, .006), (.235, .009, .125), 0x3F6A8A, .004)
    with c.at((-.045, .0, .032), az=8, ay=-4):
        for z, th, col in ((0, .017, 0xD9B07A), (.016, .007, 0x7FA050), (.022, .009, 0xC9685A), (.030, .017, 0xD9B07A)): c.box((0, 0, z), (.088, .080, th), col, .005, k=.001)
    apple(c, (.055, .015, .032), .030, 0x9AB04A, 0xC0342A); c.rod((.03, -.043, .042), (.092, -.035, .042), .010, 0xE07A2C, .004)
    c.lathe([(0, 0), (.036, 0), (.036, .155), (.028, .172), (0, .172)], lambda x, y, z: mix(paint(len(x), 0xC0342A), CREAM, 1.0 * (np.abs(z - .120) < .010)), (.180, .02, 0), .004); c.cyl((.180, .02, .168), .029, .040, STEEL, .005); mug(c, (.172, -.070, 0), STEEL, .032, .050)
@prop('floor_jack', .0044, 3400)
def _(c):   # the trolley jack, a stand and the long-spouted oil can beside it
    for s in (1, -1): c.box((-.02, s * .070, .035), (.50, .018, .062), 0xC0342A, .008)
    for x, R in ((.21, .036), (-.24, .030)):
        for s in (1, -1):
            with c.at((x, s * .100, R), ax=90): c.cyl((0, 0, -.014), R, .028, INK, .007)
        c.rod((x, -.10, R), (x, .10, R), .010, STEEL)
    c.rod((-.10, 0, .060), (.17, 0, .145), .026, 0x9A261C, .022); c.cyl((.18, 0, .145), .045, .022, STEEL_D, .006); c.rod((-.17, 0, .060), (-.03, 0, .066), .034, STEEL); c.box((-.20, 0, .035), (.10, .13, .055), 0xC0342A, .012); c.rod((-.23, 0, .085), (-.42, 0, .62), .014, STEEL); c.rod((-.405, 0, .575), (-.45, 0, .705), .020, INK)
    with c.at((.02, -.30, 0)):
        for sx in (1, -1):
            for sy in (1, -1): c.rod((sx * .090, sy * .090, .012), (sx * .026, sy * .026, .20), .013, 0xE2B53A)
        c.cyl((0, 0, .185), .034, .055, 0xE2B53A, .006); c.rod((0, 0, .20), (0, 0, .30), .016, STEEL); c.box((0, 0, .295), (.075, .034, .022), STEEL_D, .006); [c.rod((-.055, s * .055, .09), (.055, s * .055, .09), .008, 0xE2B53A) for s in (1, -1)]
    with c.at((-.20, -.27, 0)): c.lathe([(0, 0), (.066, 0), (.066, .055), (.020, .120), (.014, .135), (0, .135)], lumpy(0x4F7A5A, 0x33543C, .5, 60), (0, 0, 0), .005); c.line([(0, 0, .13), (.02, 0, .19), (.085, 0, .255)], .0085, BRASS, .0042); c.line([(-.060, 0, .035), (-.095, 0, .070), (-.075, 0, .115), (-.015, 0, .118)], .0065, 0x33543C)
@prop('coveralls', .0042, 3600)
def _(c):   # Dell's spare coveralls and cap on hooks, name on the chest; back on y 0
    c.box((0, -.010, 1.17), (.50, .020, .060), wood(0), .006)
    for x in (-.08, .17): c.line([(x, -.018, 1.205), (x, -.055, 1.195), (x, -.062, 1.218)], .0085, STEEL)
    N, ND = 0x33507A, 0x22365A
    def body(x, y, z):
        u = x + .08; a = np.abs(u); w = np.interp(z, [.10, .50, .62, .85, 1.08, 1.17], [.155, .150, .140, .165, .175, .070]); d = smax(a - w, np.abs(y + .045) - .034 - .006 * np.sin(z * 26 + a * 20), .022)
        d = smax(d, np.where(z < .52, .008 + (.52 - z) * .055 - a, -1), .008); arm = cap(a, y, z, (.150, -.045, 1.06), (.232, -.045, .62), .052, .040)
        return smax(smin(d, arm, .030), np.abs(z - .635) - .535, .012)
    c.P(body, lambda x, y, z: mix(lumpy(N, ND, .55, 30)(x, y, z), 0x1C1814, .55 * ss(noise(x, y, z, 17), .55, .8)), (-.38, .22, -.095, -.004, .10, 1.175), .004)
    c.box((-.08, -.082, .54), (.010, .006, .56), BRASS, .002); c.box((-.08, -.078, .60), (.27, .012, .034), ND, .005); c.box((-.155, -.083, .86), (.080, .010, .085), ND, .005); c.box((.005, -.083, .915), (.088, .008, .036), 0xF4ECD6, .004); c.text('DELL', (.005, -.088, .933), .020, 0xB33A2E, th=.004)
    for s in (1, -1):
        with c.at((-.08 + s * .035, -.066, 1.11), ay=s * 34): c.box((0, 0, 0), (.036, .016, .085), ND, .006)
    c.box((-.155, -.090, .925), (.030, .012, .080), 0xB33A2E, .006)
    c.P(lambda x, y, z: smax(ell(x, y, z, (.17, -.070, 1.130), (.085, .060, .078)), 1.105 - z, .006), lumpy(0xB33A2E, 0x7A241C, .4, 60), (.08, .26, -.135, -.005, 1.10, 1.215), .003); c.P(lambda x, y, z: smax(np.hypot((x - .17) / .080, (y + .115) / .075) * .075 - .075, np.abs(z - 1.106 + .25 * (x - .17) * (x - .17) * 8) - .008, .005), 0x7A241C, (.085, .255, -.195, -.04, 1.08, 1.12), .004)
@prop('race_trophy', .0024, 2200)
def _(c):   # second place, Maplewood soapbox derby
    c.box((0, 0, 0), (.13, .10, .045), wood(0), .006); c.box((0, -.050, .010), (.085, .006, .026), BRASS, .002); c.text('2ND', (0, -.0535, .023), .017, 0x4A3010, th=.003)
    c.lathe([(0, .045), (.034, .045), (.012, .062), (.011, .085), (.036, .100), (.056, .165), (.058, .178), (.050, .178), (.046, .160), (0, .125)], 0xD9A94A, (0, 0, 0), .003)
    for s in (1, -1): c.torus((s * .058, 0, .142), .025, .0055, 0xD9A94A, axis=1, arc=lambda x, z, s=s: -s * x - .008)
    with c.at((.155, -.01, 0), az=-28):   # and the car it was won in, whittled
        c.P(lambda x, y, z: smax(poly2(y, z, [(-.085, .020), (.080, .020), (.080, .050), (.030, .062), (.010, .048), (-.075, .036)]) - .006, np.abs(x) - .027, .008), 0xC0342A, (-.03, .03, -.095, .09, .012, .07)); c.ball((0, .018, .062), (.015, .015, .016), 0xE2B890); c.P(lambda x, y, z: smax(np.hypot(x, z - .044) - .0125, np.abs(y + .042) - .002 - 0 * y, .001) * 0 + smax(np.hypot(x, y + .038) - .014, np.abs(z - .049) - .004, .001), CREAM, (-.016, .016, -.055, -.02, .044, .055), .001)
        for x in (-.034, .034):
            for y in (-.055, .055):
                with c.at((x, y, .020), ay=90): c.cyl((0, 0, -.007), .020, .014, INK, .004); c.cyl((0, 0, -.009), .008, .018, BRASS, .002)

# ---------------------------------------------------------------- where everything stands
# put: (prop, x, z, turn, look down from this height); hang: (prop, wall 'x-' 'x+' 'z-' 'z+', along it, its foot's height)
# floor=True: stands on the floor, so it gets a hull to bump into; bake the town's navmesh again when one moves (README)
def put(name, x, z, yaw=0, top=2.2, floor=False): return dict(name=name, x=x, z=z, yaw=yaw, top=top, floor=floor)
def hang(name, wall, a, y): return dict(name=name, wall=wall, a=a, y=y)
SHOPS = {
    'grocery': [put('leek_basket', -1.32, -3.35, 90, 2.3), put('egg_hen', 1.08, -2.60, -14, 2.3), put('squash_crate', 1.08, -3.30, 90, 2.3), put('radio', -1.32, -1.95, 6, 2.3), put('ivy', 1.08, -1.57, 0, 2.3),
                put('walt_lunch', -1.05, -5.385, 0, 1.9), put('shop_baskets', -2.10, -.52, 8, 1.2, True), put('unpacking', 3.45, -7.05, -12, 1.2, True), put('broom', -3.45, -5.60, 90, 1.0, True), hang('garlic_braids', 'x+', -5.45, 1.55)],
    'hardware': [put('gus_coffee', 1.42, -3.30, 6, 1.6), put('birdhouses', 1.62, -.53, 180, 1.0, True), put('winter_barrel', 2.40, -.62, -20, 1.0, True), put('salt_sack', 2.46, -1.08, -84, 1.0, True), put('paint_cans', .52, -4.60, 0, 1.0, True),
                 put('dog_corner', 2.40, -1.72, -84, 1.0, True), hang('trout', 'x+', -3.75, 1.75)],
    'records': [put('headphones', .50, -3.28, 12, 1.6), put('tapes', 2.32, -3.30, 0, 1.6), put('guitar', 2.44, -2.62, -62, 1.0, True), put('amp', -2.46, -4.55, 14, 1.0, True), put('bongos', 2.38, -2.14, -70, 1.0, True), hang('uke_wall', 'x+', -3.95, 1.45)],
    'post': [put('mail_sled', 1.15, -.62, 180, .9, True), put('pillar_box', -2.62, -.48, 170, 1.3, True), put('lost_mittens', 3.075, -.92, -90, .9), put('stamp_things', -.12, -3.66, 0, 1.45), put('tea_set', -.35, -4.06, 180, 1.45),
             put('geranium', .30, -.27, 180, 1.4), hang('satchel', 'x+', -2.10, 1.42)],
    'diner': [put('tip_jar', -2.38, -4.32, 0, 2.2), put('pancakes', -1.95, -4.42, -6, 2.2), put('order_pad', -.32, -4.72, 8, 2.2), put('shake_fries', 1.36, -4.30, 6, 2.2), put('cherry_pie', 3.52, -4.66, -12, 2.2), put('batter_bowl', -1.14, -6.52, 0, 2.2),
              put('mop_bucket', -5.42, -4.35, 70, 1.6, True), put('left_behind', .755, -.78, 96, 1.6)],
    'cafe': [put('latte', 2.62, -2.52, -30, 1.7), put('latte', -2.42, -3.62, 60, 1.7), put('fig_tree', 2.98, -1.42, 0, 1.0, True), put('chess', 1.62, -3.92, 6, 1.7), put('read_pile', 2.70, -.35, 170, 1.7), put('carrot_cake', 1.98, -5.22, 0, 2.0), put('flower_jug', .80, -5.36, 30, 2.0),
             put('bean_sack', -3.02, -4.98, 20, 1.0, True), hang('mug_board', 'x+', -4.45, 1.62)],
    'bakery': [put('knead_table', -3.18, -5.00, 90, .9, True), put('baguettes', 3.22, -3.10, 0, .9, True), put('ginger_house', .12, -3.28, 8, 1.8), put('starter', 1.43, -3.22, 0, 1.8), put('flower_jug', 2.62, -1.62, 0, 1.7), hang('apron_hooks', 'x+', -2.35, 1.42), hang('crock_shelf', 'x-', -5.00, 1.72)],
    'icecream': [put('big_cone', 4.10, -.72, 205, 1.0, True), put('sundae', -1.12, -5.26, 10, 2.0), put('split_boat', 1.42, -5.26, -14, 2.0), put('topping_tray', 2.72, -5.50, 0, 2.0), put('penguin', -2.95, -5.42, 14, 2.0), put('clown_cone', 2.72, -3.36, 20, 1.7), put('teddy', -3.52, -1.70, 90, 1.7)],
    'gas': [put('night_shift', -2.74, -3.02, 90, 1.8), put('jerky_jar', -2.56, -1.47, 90, 1.8), put('bait_box', 3.26, -4.82, -8, 1.7), put('donut_box', -2.36, -4.95, -4, 1.7), put('firewood', 3.28, -.50, 185, .9, True),
            put('carburetor', -4.66, -4.78, -84, 1.5), put('dell_lunch', -4.62, -5.72, -96, 1.5), put('race_trophy', -5.64, -6.46, 0, 1.8), put('floor_jack', -9.40, -3.30, 92, .8, True), hang('coveralls', 'z-', -6.0, 1.4)],
}


def shop_tree(key):   # the shop itself in Blender's axes, and its door at ten steps of its swing (door_swing.gd: 1.5 rad)
    old = set(bpy.data.objects)
    for f in ('town_%s.glb', 'clay_%s.glb', 'clay_%s_in.glb'):   # the diner's clay: build_diner.py, build_diner_inside.py
        if os.path.exists(p := os.path.join(MODELS, f % key)): bpy.ops.import_scene.gltf(filepath=p)
    if key == 'gas':   # its garage is a room of its own, set at the bay (gas_station.tscn)
        had = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, 'clay_garage_in.glb'))
        for o in set(bpy.data.objects) - had:
            if not o.parent: o.location.x -= 6.95
        bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in old]
    V, F, DV, DF = [], [], [], []; at = None
    for o in new:
        hinge = o if o.name.startswith('ShopDoor') else o.parent if o.parent and o.parent.name.startswith('ShopDoor') else None
        if hinge: at = hinge.matrix_world.translation.copy()
        if o.type != 'MESH': continue
        v, f = (DV, DF) if hinge else (V, F); n = len(v); M = o.matrix_world; v += [M @ q.co for q in o.data.vertices]; f += [tuple(n + i for i in p.vertices) for p in o.data.polygons]
    for o in new: bpy.data.objects.remove(o)
    if not DV: raise SystemExit('no ShopDoor in town_%s.glb' % key)
    doors = [BVHTree.FromPolygons([at + Matrix.Rotation(1.5 * i / 9, 3, 'Z') @ (q - at) for q in DV], DF) for i in range(10)]
    return BVHTree.FromPolygons(V, F), doors
def lift(o, off):   # its triangles where it stands, moved by off
    M = Matrix.Translation(off) @ o.matrix_world; return BVHTree.FromPolygons([M @ v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
def stand(tree, o, w):
    """Set o down where w says. Returns what is wrong with it."""
    why = []; co = np.array([v.co[:] for v in o.data.vertices])
    if 'wall' in w:
        d = {'x-': Vector((-1, 0, 0)), 'x+': Vector((1, 0, 0)), 'z-': Vector((0, 1, 0)), 'z+': Vector((0, -1, 0))}[w['wall']]
        o.rotation_euler = Euler((0, 0, math.atan2(-d.x, d.y))); R = o.rotation_euler.to_matrix(); side = R @ Vector((1, 0, 0))
        c = Vector((0, 0, w['y'])) + (Vector((0, -w['a'], 0)) if d.x else Vector((w['a'], 0, 0))); hits = []
        back = co[co[:, 1] > co[:, 1].max() - .006]
        for p in back[::max(1, len(back) // 60)]:
            s = c + side * float(p[0]) + Vector((0, 0, float(p[2]))) + (d * 2.2 if d.x else Vector((0, 2.2, 0))); h = tree.ray_cast(s, d)
            if h[0]: hits.append((h[0]).dot(d))
        far = min(hits); o.location = c + d * (far - co[:, 1].max() - .0005); push = -d * .004
        if max(hits) - far > .02: why.append('LOOSE: the wall behind it is %.3f m uneven' % (max(hits) - far))
    else:
        o.rotation_euler = Euler((0, 0, math.radians(w['yaw']))); R = o.rotation_euler.to_matrix(); foot = o.get('foot', 0) if o.get('foot', 0) > .02 else 0; base = co[np.abs(co[:, 2] - foot) < .008]; hits = []
        for p in base[::max(1, len(base) // 80)]:
            q = R @ Vector(p); h = tree.ray_cast(Vector((w['x'] + q.x, -w['z'] + q.y, w['top'])), Vector((0, 0, -1))); hits.append(h[0].z if h[0] else -9)
        z = max(hits); o.location = (w['x'], -w['z'], z - foot - .0008); push = Vector((0, 0, .004)); air = sum(h < z - .014 for h in hits) / len(hits)
        if air > (.9 if foot else .12): why.append('LOOSE: %d%% of its foot is over air (top %.3f)' % (100 * air, z))
    bpy.context.view_layer.update()
    hit = lift(o, push).overlap(tree)
    if hit:
        M = o.matrix_world; P = [M @ o.data.polygons[a].center for a, _ in hit]; m = sum(P, Vector()) / len(P); why.append('CLASH: %d faces in the shop near (%.2f, %.2f, %.2f)' % (len(hit), m.x, m.z, -m.y))
    return why


def build(key):
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); word_reset(); want = SHOPS[key]; names = list(dict.fromkeys(w['name'] for w in want)); his, tris = [], []
    for n in names:
        f, vox, tr = MAKE[n]; c = Clay(n, vox, tr); f(c); o = sculpt(c); his.append(o); tris.append(tr); print('sculpted %-14s %6d faces %s  %.0fs' % (n, len(o.data.polygons), tuple(round(v, 2) for v in o.dimensions), time.time() - t0), flush=True)
    los = bake(his, tris, 2048, key.capitalize()); print('baked', round(time.time() - t0), 's', flush=True)
    tree, doors = shop_tree(key); bad = 0; all_, floor = [], []; trees = []
    for i, w in enumerate(want):
        o = los[w['name']].copy(); o.data = o.data.copy(); o.name = w['name']; bpy.context.collection.objects.link(o)
        why = stand(tree, o, w); t = lift(o, Vector((0, 0, .002)))
        for n, u in trees:
            if t.overlap(u): why.append('CLASH with ' + n)
        if any(t.overlap(u) for u in doors): why.append('CLASH with the door as it swings')
        trees.append((w['name'], t)); all_.append(o); floor += [hull(o)] if w.get('floor') else []
        for y in why: bad += 1; print('  %s/%s %s' % (key, w['name'], y), flush=True)
    for o in los.values(): bpy.data.objects.remove(o)
    only(*all_); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join()
    one = bpy.context.view_layer.objects.active; one.name = one.data.name = 'NoColClay'
    only(one, *floor); os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'props_%s.glb' % key), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('PROPS %s %s: %d props, %d triangles, %.0f s' % (key, 'OK' if not bad else 'BAD (%d)' % bad, len(want), len(one.data.polygons), time.time() - t0), flush=True)
    return bad
def hull(o):   # a coarse convex hull round it, in the shop's space
    bm = bmesh.new()
    P = {tuple(round(c / .05) * .05 for c in o.matrix_world @ v.co) for v in o.data.vertices}; z = min(p[2] for p in P) + .45
    P |= {(p[0], p[1], max(z, p[2])) for p in P}   # straight up to there: the navmesh steps onto anything under 0.3 m, and a dog's bed isn't for walking on
    for p in sorted(P): bm.verts.new(p)
    out = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=list({g for g in out['geom_interior'] + out['geom_unused'] if isinstance(g, bmesh.types.BMVert)}), context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=.35, verts=bm.verts, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces)
    me = bpy.data.meshes.new('Block_' + o.name); bm.to_mesh(me); bm.free(); h = bpy.data.objects.new('Block_%s-convcolonly' % o.name, me); bpy.context.collection.objects.link(h); return h
def word_reset():
    import clay_kit; clay_kit._words.clear()


if __name__ == '__main__':
    bad = sum(build(k) for k in A[0].split(','))
    sys.exit(1 if bad else 0)
