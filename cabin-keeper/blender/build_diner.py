"""
The Maple Diner in clay (Christian, 2026-12-21): the same streamliner on the same measurements as town_map.py's diner_bld,
modelled the way the townsfolk and the stores' props are (clay_kit.py). Its glass, colliders and room are still
town_diner.glb's; this is what you see round them.

  blender.exe -b --factory-startup --python build_diner.py -- [--only shell,canopy,...] [--preview <png>] [--out <dir>]

Writes godot/assets/models/clay_diner.glb: NoColDinerOut (baked, one material), NoColDinerGlow (the neon and lamps), the
door on its hinge ShopDoor, and Block_ hulls for the things on the ground. --preview renders the dense clay, no bake.

Metres, Blender's axes, the diner's own space: x -6..6, the front wall at y 0 facing -Y, z 0 the ground.
Big things are sculpted small and scaled up (Big), so the hand-pressed lumps, soft edges and creases grow with them.
"""
import bpy, math, os, sys, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
import clay_kit
from build_shop_props import hull
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
def opt(k, d=None): return A[A.index(k) + 1] if k in A else d
OUT = opt('--out', os.path.join(HERE, '..', '..', 'godot', 'assets', 'models'))

STEEL, STEEL2, CHROME = 0x8FA3B5, 0x71879B, 0xB3C6D6   # cooler than bare steel: the lamps here are warm
CREAM, RED, RED2, TEAL, IRON = 0xEFE4CC, 0xB5352B, 0x8E2620, 0x2F8A86, 0x34302E
BRICKS, MORTAR = (0x9A4634, 0x8A3B2D, 0xA85440, 0x7E3529), 0xB9A998
SNOW, ICE, STONE, GREEN, WOOD = 0xEEF2F8, 0xCFE2EE, 0x8E8880, 0x2F5A3C, 0x9A6B42
W, D, RC = 12.0, 7.0, 1.4
BASE, WIN0, WIN1, DTOP, FAS1, H = .6, 1.3, 2.35, 2.7, 2.9, 3.15
VX, VW, VD, DOOR = -2.4, 2.1, 1.25, .5
VT = FAS1 - .1


class Big(Clay):
    """A Clay whose parts are given in real metres and sculpted at 1/S."""
    def __init__(s, name, S, vox, tris): super().__init__(name, vox, tris); s.S = S
    def at(s, t=(0, 0, 0), ax=0, ay=0, az=0): return super().at(tuple(v / s.S for v in t), ax, ay, az)
    def P(s, d, col, box, k=.003):
        S = s.S; c = col if callable(col) else (lambda x, y, z, h=col: paint(len(x), h))
        super().P(lambda x, y, z: d(x * S, y * S, z * S) / S, lambda x, y, z: c(x * S, y * S, z * S), tuple(v / S for v in box), max(k / S, .0022))

# ---------------------------------------------------------------- the rounded footprint
def rr(x, y):   # how far outside the walls' line
    X, Y = np.abs(x) - (W / 2 - RC), np.abs(y - D / 2) - (D / 2 - RC)
    return np.hypot(np.maximum(X, 0), np.maximum(Y, 0)) + np.minimum(np.maximum(X, Y), 0) - RC
Q = RC * pi / 2; F, L = W / 2 - RC, D - 2 * RC   # a corner's length, half the front run, an end's run
HALF = F + Q + L + Q + F
def along(x, y):   # metres round the wall from the middle of the front, minus toward -X
    a = np.abs(x); s = np.where(a < F, np.where(y < D / 2, a, HALF - a),
        np.where(y < RC, F + RC * np.arctan2(a - F, np.maximum(RC - y, 0)), np.where(y < D - RC, F + Q + y - RC, F + Q + L + RC * np.arctan2(y - D + RC, np.maximum(a - F, 1e-6)))))
    return np.where(x < 0, -s, s)
def spot(s, off):   # the point `off` outside the wall, `s` metres round it, and the way out
    a = abs(s); g = -1 if s < 0 else 1
    if a < F: x, y, nx, ny = a, 0, 0, -1
    elif a < F + Q: t = (a - F) / RC; nx, ny = math.sin(t), -math.cos(t); x, y = F + RC * nx, RC + RC * ny
    elif a < F + Q + L: x, y, nx, ny = W / 2, RC + a - F - Q, 1, 0
    elif a < HALF - F: t = (a - F - Q - L) / RC; nx, ny = math.cos(t), math.sin(t); x, y = F + RC * nx, D - RC + RC * ny
    else: x, y, nx, ny = HALF - a, D, 0, 1
    return g * (x + off * nx), y + off * ny, g * nx, ny
def ring(c, prof, col, e=.02, keep=None, k=.02, lump=0.0, f=5.0):
    """A band round the diner: its section `prof` in (out from the wall, height). keep(x, y, z): a distance that cuts it."""
    P = np.asarray(prof, float); m = P[:, 0].max() + e + lump
    def d(x, y, z):
        v = poly2(rr(x, y), z, P) - e
        if lump: v = v - lump * noise(x, y, z, f)
        return v if keep is None else smax(v, keep(x, y, z), .03)
    c.P(d, col, (-W / 2 - m, W / 2 + m, -m, D + m, P[:, 1].min() - e - lump, P[:, 1].max() + e + lump), k)
def doorway(x, y, z): return .06 + np.minimum(np.minimum(DOOR - np.abs(x - VX), .5 - y), np.minimum(z - BASE, DTOP - z))   # + outside: cuts the hole the door needs
def no_vest(x, y, z): return .0 + np.minimum(1.42 - np.abs(x - VX), .6 - y)     # nothing where the vestibule's roof is
def seeded(n, lo, hi, seed): return np.random.default_rng(seed).uniform(lo, hi, n)
def icicles(c, spots, z, seed, lo=.12, hi=.32):
    for (x, y), l in zip(spots, seeded(len(spots), lo, hi, seed)): c.rod((x, y, z), (x + .01, y, z - l), .036, ICE, .012, k=.03)

GROUPS = {}
def group(name, S, vox, tris):
    def reg(f): GROUPS[name] = (f, S, vox, tris); return f
    return reg

@group('shell', 7, .0028, 21000)
def _(c):
    wall = lambda x, y, z: mix(paint(len(x), STEEL), STEEL2, .35 * ss(noise(x, y, z, 2.2), -.2, 1))
    ring(c, [(-.10, -.35), (.0, -.35), (.0, WIN0 - .02), (-.10, WIN0 - .02)], wall, .02, doorway)
    ring(c, [(-.10, WIN1 + .03), (.0, WIN1 + .03), (.0, H), (-.10, H)], wall, .02, doorway)
    back = lambda x, y, z: (D - RC + .3) - y   # the window band runs round the front and both ends; the back is steel
    seam = lambda x, y, z: poly2(rr(x, y), z, np.array([(-.10, WIN0 - .1), (.015, WIN0 - .1), (.015, WIN1 + .1), (-.10, WIN1 + .1)])) - .02
    c.P(lambda x, y, z: smax(seam(x, y, z) + .035 * np.exp(-(((along(x, y) / 1.1) % 1 - .5) * 1.1 / .035) ** 2), back(x, y, z), .03), wall, (-6.1, 6.1, D - RC, D + .1, 1.1, 2.6), .02)
    # brick to the floor: fat, hand-pressed bricks with sunk joints
    BW, BH = .36, .15
    def cell(x, y, z):
        row = np.floor((z + .30) / BH); s = along(x, y) / BW + .5 * (row % 2); return s, row
    def bricks(x, y, z):
        s, row = cell(x, y, z); u, v = np.abs(s % 1 - .5) * BW, np.abs(((z + .30) / BH) % 1 - .5) * BH
        q = [u - (BW / 2 - .042), np.abs(rr(x, y) - .05) - .03, v - (BH / 2 - .036)]
        e = np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - .03
        return smax(e, np.maximum(-.30 - z, z - BASE), .01)
    def bcol(x, y, z):
        s, row = cell(x, y, z); h = np.abs(np.sin(np.floor(s) * 12.9898 + row * 78.233) * 43758.5453) % 1; col = paint(len(x), BRICKS[0])
        for i in (1, 2, 3): m = h > i / 4; col[m] = rgb(BRICKS[i])
        return col
    ring(c, [(-.05, -.35), (.045, -.35), (.045, BASE - .02), (-.05, BASE - .02)], MORTAR, .01)
    c.P(bricks, bcol, (-6.2, 6.2, -.2, 7.2, -.31, BASE), .008)
    ring(c, [(.0, BASE - .01), (.10, BASE - .01), (.10, BASE + .05), (.0, BASE + .05)], CHROME, .03, doorway)
    p = .148; z0 = BASE + .085   # four fat flutes
    c.P(lambda x, y, z: smax(np.hypot(rr(x, y) - .015, (z - z0 - p * np.clip(np.round((z - z0) / p - .5), 0, 3) - p / 2)) - .066, doorway(x, y, z), .02), CHROME, (-6.15, 6.15, -.15, 7.15, z0, z0 + 4 * p), .012)
    ring(c, [(-.02, WIN0 - .06), (.10, WIN0 - .06), (.10, WIN0 - .015), (-.02, WIN0 - .015)], CREAM, .03, doorway)
    ring(c, [(-.02, WIN1 + .035), (.09, WIN1 + .035), (.09, WIN1 + .05), (-.02, WIN1 + .05)], CHROME, .03, doorway)
    # mullions: every metre or so round the window band, and either side of the doorway
    S_ = [s for s in np.arange(-F - Q - L, F + Q + L + .01, 1.02) if not (abs(s - VX) < DOOR + .3)] + [VX - DOOR - .05, VX + DOOR + .05]
    for s in S_: x, y, *_ = spot(s, .03); c.rod((x, y, WIN0 - .02), (x, y, WIN1 + .04), .046, CHROME, k=.03)
    zt = WIN0 + (WIN1 - WIN0) * .62
    c.P(lambda x, y, z: smax(np.hypot(rr(x, y) - .03, z - zt) - .032, np.maximum(y - (D - RC), doorway(x, y, z)), .02), CHROME, (-6.1, 6.1, -.1, D - RC, zt - .04, zt + .04), .02)
    # the fascia: a cream pillow with a proud red stripe
    ring(c, [(-.03, WIN1 + .10), (.05, WIN1 + .10), (.05, FAS1), (-.03, FAS1)], CREAM, .03, doorway)
    ring(c, [(.03, WIN1 + .40), (.085, WIN1 + .40), (.085, WIN1 + .48), (.03, WIN1 + .48)], RED, .025, doorway)

@group('canopy', 7, .0028, 21000)
def _(c):
    ring(c, [(-.12, FAS1 + .06), (.47, FAS1 + .06), (.47, FAS1 + .12), (-.12, FAS1 + .12)], CREAM, .055)
    c.P(lambda x, y, z: np.hypot(rr(x, y) - .54, z - FAS1 - .09) - .05, CHROME, (-6.65, 6.65, -.65, 7.65, FAS1 + .02, FAS1 + .16), .012)
    # a scalloped valance under its edge, red and cream by turns
    sc = 2 * HALF / 100
    def scallop(x, y, z):
        s = (along(x, y) / sc) % 1 - .5; u = np.abs(s) * sc; top = FAS1 + .04; e = np.maximum(np.hypot(u, np.minimum(z - (top - .09), 0)) - sc / 2 * .97, u - sc / 2 * .97)
        return smax(smax(smax(e, z - top, .01), np.abs(rr(x, y) - .47) - .026, .02), no_vest(x, y, z), .02)
    c.P(scallop, lambda x, y, z: np.where((np.floor(along(x, y) / sc) % 2 < 1)[:, None], rgb(RED), rgb(CREAM)), (-6.55, 6.55, -.55, 7.55, FAS1 - .2, FAS1 + .04), .006)
    # snow lying thick on it, slumped over the edge
    ring(c, [(-.10, FAS1 + .20), (.44 , FAS1 + .20), (.40, FAS1 + .25), (-.10, FAS1 + .29)], SNOW, .075, None, .03, .045, 3.1)
    # the parapet and the roof under snow
    ring(c, [(-.16, H - .1), (-.05, H - .1), (-.05, H + .27), (-.16, H + .27)], STEEL, .02)
    ring(c, [(-.14, H + .30), (-.04, H + .30), (-.04, H + .31), (-.14, H + .31)], CHROME, .04)
    c.P(lambda x, y, z: smax(rr(x, y) + .17, np.abs(z - H - .08) - .15 - .05 * noise(x, y, z, 1.7), .12), SNOW, (-6, 6, 0, 7, H - .1, H + .32), .05)
    ring(c, [(-.15, H + .345), (-.04, H + .345), (-.055, H + .37), (-.13, H + .37)], SNOW, .04, None, .03, .028, 2.6)
    S_ = [s for s in np.linspace(-HALF + .3, HALF - .3, 58) + seeded(58, -.12, .12, 5) if not abs(s - VX) < 1.7 or abs(s) > F + Q]
    icicles(c, [spot(s, .56)[:2] for s in S_], FAS1 + .12, 6)
    # the kitchen's vents at the back, a hatch, each under its own snow
    for x, y, r, h in ((-3.6, 5.2, .22, .62), (-2.7, 5.5, .15, .42), (3.9, 5.3, .19, .5)):
        c.cyl((x, y, H), r, h, STEEL2, .04, .03); c.cyl((x, y, H + h), r * 1.45, .11, STEEL, .05, .02); c.ball((x, y, H + h + .13), (r * 1.45, r * 1.45, .12), SNOW, .04)
    c.box((1.0, 5.4, H), (1.1, .8, .42), STEEL2, .06); c.box((1.0, 5.4, H + .4), (1.18, .88, .10), STEEL, .05); c.ball((1.0, 5.4, H + .52), (.62, .46, .15), SNOW, .05)

@group('vest', 4, .0036, 16000)
def _(c):
    X2 = VW / 2; steel = lambda x, y, z: mix(paint(len(x), STEEL), STEEL2, .3 * ss(noise(x, y, z, 3), -.2, 1))
    def box_(x, y, z): return rbox(x, y, z, (VX, -VD / 2 + .03, (VT - .25) / 2), (X2, VD / 2 + .03, (VT + .25) / 2), .06)
    def room(x, y, z): return rbox(x, y, z, (VX, -VD / 2 + .15, (BASE + VT - .06) / 2), (X2 - .07, VD / 2 + .08, (VT - .06 - BASE) / 2), .02)
    def hole(x, y, z): return np.maximum(np.maximum(np.abs(x - VX) - DOOR, np.abs(z - (BASE + DTOP) / 2) - (DTOP - BASE) / 2), y + .5)
    def d(x, y, z): return smax(smax(box_(x, y, z), -room(x, y, z), .02), -hole(x, y, z), .02)
    def tint(x, y, z):   # inside: cream over red wainscot, a doormat-red floor
        col = steel(x, y, z); i = (room(x, y, z) < .03) & (y > -VD + .09); col[i] = rgb(CREAM); col[i & (z < 1.45)] = rgb(RED); col[i & (z < BASE + .03)] = rgb(0x4A4542); return col
    c.P(d, tint, (VX - X2, VX + X2, -VD, .06, -.25, VT), .01)
    for s in (-1, 1):
        for k in range(4):   # the flutes, round the corner and along the sides
            z = BASE + .16 + k * .148; c.line([(VX + s * (DOOR + .17), -VD - .0, z), (VX + s * (X2 - .06), -VD - .0, z)], .05, CHROME, n=1, k=.012); c.line([(VX + s * X2, -VD + .08, z), (VX + s * X2, -.02, z)], .05, CHROME, n=1, k=.012)
        c.rod((VX + s * (X2 - .02), -VD + .02, -.1), (VX + s * (X2 - .02), -VD + .02, VT), .065, CHROME, k=.02)
        c.box((VX + s * X2, -VD / 2, WIN0 + .02), (.09, VD - .28, WIN1 - WIN0 - .04), CHROME, .04, .012)   # a frosted window either side
        c.box((VX + s * (X2 + .025), -VD / 2, WIN0 + .10), (.07, VD - .46, WIN1 - WIN0 - .20), lambda x, y, z: mix(paint(len(x), 0xA9C9D6), 0xE4F0F5, ss(noise(x, y, z, 6) + (WIN0 + .45 - z) * 1.6, 0, .8)), .03, .008)
        c.rod((VX + s * (X2 + .05), -VD / 2, WIN0 + .06), (VX + s * (X2 + .05), -VD / 2, WIN1 - .06), .024, CHROME, k=.01)
        c.box((VX + s * (DOOR + .05), -VD - .01, BASE), (.10, .13, DTOP - BASE + .08), RED, .035, .012)
    c.box((VX, -VD - .01, DTOP), (2 * DOOR + .2, .13, .11), RED, .035, .012)
    # its little roof: a pillow with a chrome lip, scallops, snow and icicles, EAT standing on it
    CX, CY, HX, HY = VX, -VD / 2 - .25, (VW + .8) / 2, (VD + .6) / 2
    c.box((CX, CY, FAS1 + .08), (2 * HX, 2 * HY, .18), CREAM, .08, .02)
    rim = lambda x, y: np.hypot(np.maximum(np.abs(x - CX) - HX + .12, 0), np.maximum(np.abs(y - CY) - HY + .12, 0)) + np.minimum(np.maximum(np.abs(x - CX) - HX, np.abs(y - CY) - HY) + .12, 0) - .12
    c.P(lambda x, y, z: smax(np.hypot(rim(x, y) - .015, z - FAS1 - .16) - .045, y + .15, .02), CHROME, (CX - HX - .08, CX + HX + .08, CY - HY - .08, -.1, FAS1 + .1, FAS1 + .22), .01)
    def side(x, y): return np.where(np.abs(y - CY + HY) < .12, x - CX, y - CY)
    def scal(x, y, z):
        u = np.abs((side(x, y) / .2417) % 1 - .5) * .2417; top = FAS1 + .13; e = np.maximum(np.hypot(u, np.minimum(z - (top - .11), 0)) - .117, u - .117)
        return smax(smax(smax(e, z - top, .01), np.abs(rim(x, y) + .03) - .022, .015), y + .62, .02)
    c.P(scal, lambda x, y, z: np.where((np.floor(side(x, y) / .2417) % 2 < 1)[:, None], rgb(CREAM), rgb(RED)), (CX - HX - .02, CX + HX + .02, CY - HY - .02, -.6, FAS1 - .13, FAS1 + .14), .006)
    c.P(lambda x, y, z: rbox(x, y, z, (CX, CY + .06, FAS1 + .29), (HX + .03, HY - .02, .11), .10) - .04 * noise(x, y, z, 4) - .015 * noise(x, y, z, 11), SNOW, (CX - HX - .1, CX + HX + .1, CY - HY - .1, .1, FAS1 + .12, FAS1 + .46), .03)
    icicles(c, [(x, CY - HY - .01) for x in CX + np.array([-1.32, -1.12, -.86, -.7, .62, .8, 1.05, 1.28])] + [(CX + s * (HX + .01), y) for s in (-1, 1) for y in (-1.45, -1.1, -.8)], FAS1 + .2, 9, .14, .34)
    for x in (-.55, .55): c.rod((VX + x, -VD - .47, FAS1 + .2), (VX + x, -VD - .47, FAS1 + .5), .035, IRON)
    c.box((VX, -VD - .5, FAS1 + .30), (1.56, .13, .50), CREAM, .06, .01); c.box((VX, -VD - .55, FAS1 + .345), (1.44, .09, .41), RED, .04, .008)
    c.text('EAT', (VX, -VD - .60, FAS1 + .55), .27, CREAM, th=.035, k=.01)
    c.ball((VX - .1, -VD - .5, FAS1 + .82), (.66, .10, .07), SNOW, .03)
    # three worn stone steps with snow in their corners
    for k in range(3): c.box((VX, -VD - .2 - k * .32, -.12), (1.5 + k * .1, .34, BASE * (1 - k / 3) + .12), lumpy(STONE, 0x6E6862, .4, 5), .05, .02)
    for s in (-1, 1):
        for k in range(3): c.ball((VX + s * (.68 + k * .05), -VD - .22 - k * .32, BASE * (1 - k / 3) + .0), (.13, .15, .07), SNOW, .03)
    # rails with a garland wound down them, a red bow on each front post
    for s in (-1, 1):
        x = VX + s * .78; p0, p1 = (x, -VD - .1, BASE + .9), (x, -VD - 1.0, BASE * .33 + .9)
        for p in (p0, p1): c.rod((x, p[1], p[2] - .92), p, .034, CHROME, k=.02); c.ball(p, .058, CHROME, .01)
        c.rod(p0, p1, .034, CHROME, k=.02)
        L_ = [tuple(np.array(p0) * (1 - t) + np.array(p1) * t - np.array([0, 0, .055 + .10 * math.sin(t * 3 * pi) ** 2])) for t in np.linspace(.03, .97, 13)]
        c.line(L_, .052, lambda x, y, z: mix(paint(len(x), GREEN), 0x1F4029, ss(noise(x, y, z, 42), -.3, .6)), k=.02, n=2)
        rng = np.random.default_rng(5 + s)
        for i, p in enumerate(L_):
            for _j in range(5): a, b = rng.uniform(0, tau), rng.uniform(-.05, .05); c.ball((p[0] + .05 * math.cos(a), p[1] + b, p[2] + .05 * math.sin(a)), (.024, .036, .024), GREEN if _j % 2 else 0x3E7049, .008)
            if i % 2: c.ball((p[0] + s * .055, p[1], p[2] + .01), .024, 0xC8342C, .004)
        q = (x + 0, p1[1] - .05, p1[2] - .13)
        for t in (-1, 1): c.ball((q[0] + t * .075, q[1], q[2] + .02), (.075, .035, .05), 0xC8342C, .01); c.rod(q, (q[0] + t * .05, q[1] - .005, q[2] - .17), .018, 0xB02A24, .028, k=.01)
        c.ball(q, .034, 0xB02A24, .006)
    # the wall lantern
    x, y, z = VX + VW / 2 + .3, -.03, FAS1 - .55
    c.box((x, .0, z + .02), (.12, .06, .30), IRON, .025); c.line([(x, -.02, z + .24), (x, -.14, z + .31), (x, -.24, z + .22)], .02, IRON, k=.01)
    c.cyl((x, -.24, z - .16), .10, .035, IRON, .012); c.lathe([(0, .10), (.125, .10), (.05, .21), (0, .22)], IRON, (x, -.24, z), .01)
    for a in range(4): t = pi / 4 + a * pi / 2; c.rod((x + .08 * math.cos(t), -.24 + .08 * math.sin(t), z - .14), (x + .085 * math.cos(t), -.24 + .085 * math.sin(t), z + .11), .014, IRON)
    c.ball((x, -.24, z + .205), (.10, .10, .045), SNOW, .02)

LEAF = [(0, .99), (.04, .9), (.07, .91), (.08, .83), (.12, .84), (.11, .75), (.13, .64), (.18, .69), (.2, .74), (.25, .72), (.3, .78), (.34, .76), (.42, .81), (.4, .73), (.44, .71), (.37, .64), (.33, .55),
        (.4, .52), (.43, .47), (.4, .45), (.49, .36), (.4, .34), (.36, .3), (.27, .21), (.22, .14), (.16, .18), (.08, .22), (.03, .27)]
LEAF = LEAF + [(-a, b) for a, b in LEAF[:0:-1]]   # the town's maple leaf (Christian's reference), its right half and back up the left
SX0, RW, RY, RZ = W * .12, 6.3, D * .35, H + .6
TW, TH, GAP = 1.06, 1.22, .1
TILES = [(ch, SX0 + (i - 2) * (TW + GAP), RZ + .47 + TH / 2 + bob, tl) for i, (ch, bob, tl) in enumerate(zip('DINER', (.08, -.02, .1, 0, .06), (2.5, -2, 1.5, -3, 2)))]
LEAF_AT = (SX0 - RW / 2 - .75, RY, RZ + 1.55)

@group('sign', 6, .0030, 16000)
def _(c):
    for x in (SX0 - RW / 2 + .5, SX0 + RW / 2 - .5):
        c.rod((x, RY, H), (x, RY, RZ + .1), .06, IRON); c.rod((x, RY + .55, H), (x, RY + .3, RZ + .05), .05, IRON); c.ball((x, RY + .1, H + .28), (.26, .32, .12), SNOW, .05)
    c.box((SX0, RY + .15, RZ), (RW, .5, .42), TEAL, .10, .02); c.box((SX0, RY + .15, RZ + .40), (RW + .08, .58, .09), CHROME, .04, .012); c.box((SX0, RY - .105, RZ + .07), (RW - .15, .05, .08), CREAM, .024, .01)
    c.P(lambda x, y, z: rbox(x, y, z, (SX0, RY + .27, RZ + .52), (RW / 2, .16, .06), .055) - .035 * noise(x, y, z, 4), SNOW, (SX0 - RW / 2 - .05, SX0 + RW / 2 + .05, RY + .05, RY + .5, RZ + .4, RZ + .65), .03)
    for ch, x, z, tl in TILES:
        with c.at((x, RY, z), ay=-tl): c.box((0, .09, -TH / 2 - .06), (TW + .12, .16, TH + .12), TEAL, .07, .01); c.P(lambda x, y, z: rbox(x, y, z, (-.04, .03, TH / 2 + .07), (TW / 2 - .02, .12, .065), .06) - .03 * noise(x, y, z, 6), SNOW, (-.62, .58, -.14, .2, TH / 2 - .02, TH / 2 + .2), .02)
    c.rod((LEAF_AT[0] + .1, RY + .16, H), (LEAF_AT[0] + .1, RY + .16, LEAF_AT[2] - .3), .06, IRON); c.ball((LEAF_AT[0] + .1, RY + .16, H + .28), (.28, .28, .13), SNOW, .05)
    with c.at(LEAF_AT, ay=-10): c.slab([(a * 2.0 * 1.0, (b - .5) * 2.0) for a, b in LEAF], .06, 0x7A2A18, (0, .10, 0), .012, .01)   # a dark back, so it reads from behind too
    for x in (-W / 2 + 1.0, W / 2 - 1.0):   # the floodlights on the front corners
        c.rod((x, .4, H + .2), (x, .4, H + .78), .035, IRON)
        with c.at((x, .38, H + .85), ax=-25): c.box((0, 0, -.12), (.30, .24, .24), IRON, .06); c.box((0, -.10, -.14), (.34, .07, .28), IRON, .03); c.ball((0, .02, .13), (.16, .13, .05), SNOW, .02)

# ---------------------------------------------------------------- the things standing by the walls (each its own hull)
def tuft(c, at, r, n, seed, cols=(GREEN, 0x3E7049, 0x27492F)):
    rng = np.random.default_rng(seed)
    for i in range(n): v = rng.normal(size=3); v /= np.linalg.norm(v); v[2] = abs(v[2]); p = np.array(at) + v * r * rng.uniform(.55, .95); c.rod(tuple(p), tuple(p + v * r * .45), r * .16, cols[i % len(cols)], r * .05, k=.01)
def news(c, col, dark, name):
    c.box((0, 0, 0), (.36, .31, .12), IRON, .02); c.box((0, 0, .09), (.48, .42, .70), col, .06, .01); c.box((0, -.205, .42), (.38, .04, .30), dark, .03, .006); c.box((0, -.216, .45), (.31, .03, .23), 0xF1E7CF, .012, .004)
    c.text(name, (0, -.232, .635), .042, INKY, th=.005, k=.001)
    for k in range(3): c.box((.0, -.232, .48 + k * .036), (.25 - .05 * (k == 0), .006, .012), 0x8C8576, .003)
    c.rod((-.10, -.235, .355), (.10, -.235, .355), .014, CHROME); c.box((.12, -.20, .24), (.09, .05, .09), CHROME, .015); c.ball((-.12, -.205, .28), .022, CHROME)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .82), (.245, .215, .055), .05) - .018 * noise(x, y, z, 12), SNOW, (-.28, .28, -.25, .25, .74, .91), .02)
INKY = 0x2A2622
PROPS = {}   # name: (x, y, turn, triangles, parts)
def prop(name, x, y, yaw, tris):
    def reg(f): PROPS[name] = (x, y, yaw, tris, f); return f
    return reg
@prop('news_red', VX - 1.45, -.58, 3, 1500)
def _(c): news(c, RED, RED2, 'THE FALLS')
@prop('news_blue', VX - 2.05, -.58, -4, 1500)
def _(c): news(c, 0x2E5A8E, 0x234670, 'GAZETTE')
@prop('bin', W / 2 - 1.2, -.62, 12, 1400)
def _(c):
    c.lathe([(0, 0), (.20, 0), (.235, .66), (.215, .66), (.18, .05), (0, .05)], 0x35584A, (0, 0, 0), .012, ribs=14, rib=.018); c.torus((0, 0, .68), .235, .026, 0x2A463B); c.torus((0, 0, .10), .222, .018, 0x2A463B)
    c.lathe([(0, .70), (.24, .70), (.17, .83), (0, .86)], 0x35584A, (0, 0, 0), .012); c.box((0, -.17, .725), (.20, .12, .075), 0x1D2E27, .02); c.P(lambda x, y, z: ell(x, y, z, (.02, .04, .85), (.20, .17, .065)) - .014 * noise(x, y, z, 14), SNOW, (-.2, .25, -.15, .23, .77, .94), .02)
    c.rod((.10, -.21, .74), (.17, -.27, .80), .03, 0xE8DCC2, .036); c.ball((-.21, -.26, .035), (.07, .06, .04), 0xF1E7CF, lump=.01)
@prop('planter', VX + 1.42, -.62, 0, 2600)
def _(c):   # by the lantern: a half barrel of winter greens, red berries and birch twigs
    c.lathe([(0, 0), (.20, 0), (.255, .18), (.25, .34), (.215, .34), (.21, .29), (0, .29)], grain(WOOD, 0x6E4A2C, 2, 60, .5), (0, 0, 0), .012, ribs=16, rib=.012)
    for z, r in ((.07, .232), (.27, .262)): c.torus((0, 0, z), r, .016, IRON, flat=1.4)
    c.ball((0, 0, .30), (.21, .21, .07), 0x3A2A1E); tuft(c, (0, 0, .30), .23, 46, 2)
    rng = np.random.default_rng(8)
    for i in range(6): a = i * 1.05; c.line([(.05 * math.cos(a), .05 * math.sin(a), .35), (.09 * math.cos(a), .09 * math.sin(a), .62), (.16 * math.cos(a + .2), .16 * math.sin(a + .2), .80 + .05 * (i % 3))], .013, 0xD8CDBB, .008)
    for i in range(16): v = rng.normal(size=3); v /= np.linalg.norm(v); c.ball((v[0] * .22, v[1] * .22, .40 + abs(v[2]) * .16), .025, 0xC8342C, .004)
    c.ball((.06, .05, .48), (.12, .11, .05), SNOW, .03)
@prop('pie_board', .42, -.92, 14, 1900)
def _(c):   # a sandwich board: today's pie, in chalk
    for s in (1, -1):
        with c.at((0, -s * .17, 0), ax=-s * 11, az=0 if s > 0 else 180):
            c.box((0, 0 if s > 0 else 0, .02), (.62, .045, .92), grain(WOOD, 0x6E4A2C, 2, 50, .45), .02); c.box((0, -.016, .13), (.50, .03, .74), 0x2B3130, .012, .004)
            if s > 0:
                c.text('PIE', (0, -.034, .74), .13, 0xF3EAD6, th=.010, k=.002); c.text('TODAY', (0, -.034, .60), .062, 0xF0C25A, th=.009, k=.002)
                c.P(lambda x, y, z: smax(np.hypot(x, (z - .34) * 1.0) - .15, np.abs(y + .03) - .014, .008) + 0 * z + np.where(z < .34, .34 - z, 0), 0xD99A4E, (-.16, .16, -.05, -.01, .33, .50), .004); c.line([(-.14, -.04, .345), (0, -.044, .33), (.14, -.04, .345)], .017, 0xE9B873); c.line([(-.09, -.044, .38), (-.02, -.046, .47)], .009, 0xB3352B); c.line([(.02, -.046, .37), (.07, -.044, .45)], .009, 0xB3352B)
                for x in (-.16, 0, .16): c.line([(x, -.034, .54), (x + .02, -.034, .515), (x, -.034, .49)], .006, 0xF3EAD6)
                c.text('HOT COFFEE', (0, -.034, .23), .044, 0xF3EAD6, th=.009, k=.002)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .945), (.31, .07, .035), .034) - .012 * noise(x, y, z, 16), SNOW, (-.34, .34, -.09, .09, .89, 1.0), .02)
@prop('milk', 1.95, -.40, -8, 1900)
def _(c):   # this morning's milk, not brought in yet
    def crate(z, s=1.0):
        for k in range(3):
            for a in (0, 1):
                for t in (-1, 1): c.box((0, t * .17, z + .02 + k * .085) if a == 0 else (t * .21, 0, z + .02 + k * .085), (.46, .03, .06) if a == 0 else (.03, .36, .06), grain(WOOD, 0x6E4A2C, a, 60, .5), .012, .003)
        for x in (-.19, .19):
            for y in (-.15, .15): c.box((x, y, z), (.04, .04, .27), 0x7E5836, .01)
        c.box((0, 0, z + .01), (.42, .34, .03), 0x7E5836, .008)
    crate(0); crate(.28)
    for i, x in enumerate((-.13, 0, .13)):
        for j, y in enumerate((-.085, .085)):
            if (i, j) == (2, 0): continue
            c.lathe([(0, 0), (.052, 0), (.055, .15), (.028, .22), (.03, .26), (0, .26)], 0xF6F2E8, (x, y, .32), .006); c.cyl((x, y, .575), .034, .02, RED if (i + j) % 2 else 0x2E5A8E, .006)
    c.box((.0, -.193, .115), (.24, .02, .07), CREAM, .01, .003); c.text('DAIRY', (0, -.206, .15), .040, 0x2E5A8E, th=.006, k=.002)
@prop('snowman', 3.35, -.85, -10, 3600)
def _(c):   # Dot's snowman, on the grill shift
    sn = lambda x, y, z: mix(paint(len(x), SNOW), 0xD5DFEC, .5 * ss(noise(x, y, z, 14), 0, 1))
    c.ball((0, 0, .27), (.36, .34, .31), sn, .03, .012, 9); c.ball((0, 0, .72), (.26, .245, .24), sn, .03, .010, 11); c.ball((0, -.01, 1.09), (.19, .185, .18), sn, .02, .006, 13)
    for s in (-1, 1): c.ball((s * .068, -.175, 1.13), .021, INKY); c.ball((s * .115, -.150, 1.055), (.034, .018, .022), 0xF0A9A0, .012)
    c.rod((0, -.17, 1.085), (.012, -.34, 1.07), .030, 0xE07B2E, .008)
    for i in range(5): t = -.55 + i * .275; c.ball((.085 * math.sin(t) * 1.25, -.178 + .012 * abs(t), 1.035 - .035 * math.cos(t)), .0115, INKY)
    # a paper cap, an apron, a scarf; a spatula in one twig hand
    c.P(lambda x, y, z: smax(np.hypot(x / .19, (y + .0) / .13) * .13 - .125 + .05 * (z - 1.22), np.abs(z - 1.285) - .075, .02), lambda x, y, z: np.where((z < 1.255)[:, None], rgb(RED), rgb(0xFBF8F0)), (-.2, .2, -.14, .14, 1.2, 1.37), .012)
    c.torus((0, 0, .925), .175, .048, RED, flat=1.0); c.line([(.10, -.15, .92), (.13, -.255, .82), (.12, -.29, .66)], .042, RED, .05)
    for i in range(3): c.box((.12 - .03 + i * .03, -.293, .595), (.018, .03, .05), CREAM, .006)
    c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (0, 0, .5), (.385, .365, .52))) - .014, np.maximum(np.maximum(np.abs(x) - .20 + .06 * ss(z, .55, .8), y + .1), np.abs(z - .47) - .29), .02), 0xFBF8F0, (-.24, .24, -.42, -.08, .15, .8), .006)
    c.box((0, -.392, .30), (.17, .03, .12), CREAM, .02); c.text('DOT', (0, -.392, .56), .095, RED, th=.022, k=.002)
    twig = 0x6E4A2C
    c.line([(.22, -.02, .78), (.40, -.08, .86), (.52, -.14, 1.02)], .020, twig, .014); c.line([(.44, -.10, .91), (.50, -.05, .95)], .012, twig); c.line([(-.22, -.02, .76), (-.42, -.07, .72), (-.54, -.12, .60)], .020, twig, .013); c.line([(-.45, -.08, .69), (-.55, -.05, .70)], .011, twig)
    with c.at((.52, -.15, 1.02), ax=8, ay=8): c.rod((0, 0, -.12), (0, 0, .14), .014, RED); c.rod((0, 0, .14), (0, 0, .24), .010, CHROME); c.box((0, 0, .23), (.13, .026, .16), CHROME, .010)

@group('door', 2, .0034, 2600)
def _(c):   # shut, in the diner's space; build() hangs it on its hinge
    x0, LW, y = VX - DOOR + .02, 2 * DOOR - .04, -VD + .03
    def d(x, y_, z):
        a = rbox(x, y_, z, (x0 + LW / 2, y, BASE + 1.045), (LW / 2, .034, 1.035), .022); p = rbox(x, y_, z, (x0 + LW / 2, y, BASE + (1.93 + .34) / 2), (LW / 2 - .115, .3, (1.93 - .34) / 2), .05); return smax(a, -p, .025)
    c.P(d, lambda x, y, z: mix(paint(len(x), RED), RED2, .4 * ss(noise(x, y, z, 5), 0, 1)), (x0, x0 + LW, y - .04, y + .04, BASE, BASE + 2.09), .006)
    for s in (-1, 1):
        c.rod((x0 + .10, y + s * .075, BASE + 1.05), (x0 + LW - .10, y + s * .075, BASE + 1.05), .026, CHROME)
        for x in (x0 + .07, x0 + LW - .07): c.ball((x, y + s * .05, BASE + 1.05), (.04, .045, .05), CHROME, .01)
        c.box((x0 + LW / 2, y + s * .034, BASE + .07), (LW - .16, .02, .19), CHROME, .009)
        for x in (x0 + .12, x0 + LW - .12):
            for z in (.10, .23): c.ball((x, y + s * .046, BASE + z), .010, STEEL2)
    c.box((x0 + LW / 2, y - .034, BASE + 1.55), (.36, .03, .14), CREAM, .02); c.text('PUSH', (x0 + LW / 2, y - .050, BASE + 1.62), .072, RED, th=.010, k=.003)
    c.rod((x0 + LW / 2 - .40, y, BASE + 1.62), (x0 + LW / 2 + .40, y, BASE + 1.62), .012, CHROME)

# ---------------------------------------------------------------- what glows: neon as thick soft tubes, lit tiles, bulbs
def glows():
    """name, colour, strength, roughness, voxel, triangles, scale, parts"""
    def wrap(z, off, r, keep): return lambda c: c.P(lambda x, y, zz: smax(np.hypot(rr(x, y) - off, zz - z) - r, keep(x, y, zz), .02), 0, (-6.7, 6.7, -.7, 7.7, z - r, z + r))
    front = lambda x, y, z: np.maximum(y - (D - RC + .3), no_vest(x, y, z) + .36)
    def tiles(c):
        for ch, x, z, tl in TILES:
            with c.at((x, RY, z), ay=-tl): c.box((0, 0, -TH / 2), (TW, .14, TH), 0, .06)
    def neon_letters(c):
        for ch, x, z, tl in TILES:
            with c.at((x, RY, z), ay=-tl): c.P(lambda x, y, z, f=word(ch, .84, FONT): smax(f(x, z), np.abs(y + .07) - .075, .055), 0, (-.5, .5, -.16, .02, -.5, .5))
        c.P(lambda x, y, z, f=word('OPEN', .25, FONT): smax(f(x - .125, z - WIN0 - .38), np.abs(y + .115) - .035, .03), 0, (-.36, .6, -.16, -.07, 1.5, 1.86))
    def bulbs(c):
        for x in np.linspace(SX0 - RW / 2 + .2, SX0 + RW / 2 - .2, 22): c.ball((x, RY - .12, RZ + .29), .046, 0)
    def leaf(s, y0, y1, r): return lambda c: _leaf(c, s, y0, y1, r)
    def _leaf(c, s, y0, y1, r):
        P_ = np.array([(a * 2 * s, (b - .5) * 2 * s) for a, b in LEAF])
        with c.at(LEAF_AT, ay=-10): c.P(lambda x, y, z: smax(poly2(x, z, P_), np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2, r), 0, (-1.1 * s, 1.1 * s, y0 - .02, y1 + .02, -1.1 * s, 1.1 * s))
    def veins(c):
        lp = lambda a, b: (a * 2, -.115, (b - .5) * 2)
        with c.at(LEAF_AT, ay=-10):
            for tip, r in (((0, .9), .030), ((.36, .75), .026), ((-.36, .75), .026), ((.42, .37), .024), ((-.42, .37), .024), ((.20, .19), .018), ((-.20, .19), .018), ((-.03, -.04), .036)): c.rod(lp(0, .28), lp(*tip), r, 0, r * .55)
            for a, b in (((0, .6), (.09, .77)), ((0, .6), (-.09, .77)), ((.18, .53), (.29, .60)), ((-.18, .53), (-.29, .60))): c.rod(lp(*a), lp(*b), .017, 0, .011)
    def blue(c):
        c.rod((VX + 1.62, -.64, FAS1 - .02), (F - .2, -.64, FAS1 - .02), .024, 0); c.rod((-F + .2, -.64, FAS1 - .02), (VX - 1.62, -.64, FAS1 - .02), .024, 0)
        c.P(lambda x, y, z: np.hypot(np.abs(rbox(x, y * 0, z, (.125, 0, WIN0 + .38), (.49, 1, .235), .09)), y + .095) - .020, 0, (-.42, .67, -.13, -.07, 1.4, 1.95))
    def warm(c):
        c.ball((VX + VW / 2 + .3, -.27, FAS1 - .57), (.055, .055, .095), 0)
        for x in (-W / 2 + 1.0, W / 2 - 1.0):
            with c.at((x, .38, H + .85), ax=-25): c.box((0, -.135, -.10), (.26, .04, .20), 0, .02)
    return [('NeonRed', 0xFF4A3A, 3.0, wrap(WIN1 + .20, .10, .030, front), 3000, 7), ('CanopyLight', 0xFFE2B0, 2.4, lambda c: ring(c, [(.28, FAS1 - .005), (.36, FAS1 - .005), (.36, FAS1 + .01), (.28, FAS1 + .01)], 0, .012, front), 2200, 7),
            ('DinerTile', 0xF0E2C4, .22, tiles, 1200, 5), ('DinerLetter', 0xC2170F, .75, neon_letters, 3200, 4), ('ChaserBulb', 0xFFD48A, 3.0, bulbs, 1300, 3),
            ('MapleLeafRed', 0xCF3D16, .45, leaf(1.0, -.12, .02, .05), 1500, 5), ('NeonAmber', 0xFFB84A, 3.0, leaf(1.08, -.03, .07, .04), 1200, 5), ('MapleVein', 0xFFE2A8, 2.2, veins, 1400, 4),
            ('NeonBlue', 0x7FD8FF, 2.2, blue, 1500, 4), ('LanternGlow', 0xFFD9A0, 2.6, warm, 500, 3)]
FONT = os.path.join(HERE, 'fonts', FONTS['round'])

@group('open', 3, .0036, 700)
def _(c):   # the dark board behind the neon OPEN, hung in the window
    c.box((.125, -.055, WIN0 + .38 - .27), (1.10, .05, .54), 0x23262C, .06)
    for x in (-.3, .55): c.rod((x, -.05, WIN0 + .62), (x, -.05, WIN1 + .05), .012, IRON)


# ---------------------------------------------------------------- build
def cull(o, bad):   # drop the faces nobody can see: bad(centres, normals) -> mask, in real metres
    import bmesh
    me = o.data; n = len(me.polygons); c, nn = np.empty(n * 3), np.empty(n * 3); me.polygons.foreach_get('center', c); me.polygons.foreach_get('normal', nn)
    m = bad(c.reshape(-1, 3), nn.reshape(-1, 3)); bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(m)[0]], context='FACES'); bm.to_mesh(me); bm.free()
def hidden(name, S, low):
    def f(c, n):
        x, y, z = (c * S).T; z = z + low; r = rr(x, y)
        if name == 'shell': return (r < -.055) & (n[:, 2] < .9) | (z < -.30)
        if name == 'canopy': return (r < -.06) & (z < H - .02) | (r < -.05) & (n[:, 2] < -.5)
        if name == 'vest': return (z < -.06) & (y > -2.2) | (y > .03)
        if name == 'sign': return z < H + .02
        return np.zeros(len(x), bool)
    return f
def glowmat(name, h, s):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); c = (*rgb(h), 1)
    b.inputs['Base Color'].default_value = c; b.inputs['Emission Color'].default_value = c; b.inputs['Emission Strength'].default_value = s; b.inputs['Roughness'].default_value = .4; return m

def main():
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_kit._words.clear(); only_ = opt('--only'); want = only_.split(',') if only_ else None; prev = opt('--preview')
    todo = [(n, f, S, v, t, (0, 0, 0)) for n, (f, S, v, t) in GROUPS.items()] + [(n, f, 2.5, .0030, t, (x, y, yaw)) for n, (x, y, yaw, t, f) in PROPS.items()]
    his, S_, at_, tris = [], {}, {}, []
    for n, f, S, vox, tr, at in todo:
        if want and n not in want and not (n in PROPS and 'props' in want): continue
        c = Big(n, S, vox, tr); f(c); o = sculpt(c)
        zs = o['low'] * S; cull(o, hidden(n, S, zs)); S_[n], at_[n] = S, (at[0], at[1], zs, at[2])
        his.append(o); tris.append(tr); print('sculpted %-10s %7d faces %s  %.0fs' % (n, len(o.data.polygons), tuple(round(v * S, 2) for v in o.dimensions), time.time() - t0), flush=True)
    glow = []
    for n, h, s, f, tr, S in glows():
        if want and 'glow' not in want: continue
        c = Big(n, S, .0036, tr); f(c); o = sculpt(c); o.location.z = o['low'] * S; o.scale = (S,) * 3; only(o)
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tr / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        o.data.color_attributes.remove(o.data.color_attributes['Col']); o.data.materials.append(glowmat(n, h, s)); glow.append(o); print('glow %-14s %5d' % (n, len(o.data.polygons)), flush=True)
    def place(o, n): x, y, z, yaw = at_[n]; o.location = (x, y, z); o.rotation_euler = (0, 0, math.radians(yaw)); o.scale = (S_[n],) * 3
    if prev:
        for o in his: place(o, o.name)
        return preview(his, glow, prev)
    los = bake(his, tris, 4096, 'Diner'); print('baked %.0fs' % (time.time() - t0), flush=True)
    for n, o in los.items(): place(o, n)
    only(*los.values(), *glow); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    blocks = [hull(los[n]) for n in PROPS]
    for o in blocks: o.name = o.name.replace('_lo', '')
    door = los.pop('door'); hinge = bpy.data.objects.new('ShopDoor', None); bpy.context.collection.objects.link(hinge); hinge.location = (VX - DOOR, -VD + .03, BASE)
    import bmesh
    def slab(name, a, b):   # a box from corner a to corner b
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        for v in me.vertices: v.co = [(a[i] + b[i]) / 2 + v.co[i] * (b[i] - a[i]) for i in range(3)]
        return o
    x0, x1, y = VX - DOOR + .02, VX + DOOR - .02, -VD + .03
    pane = slab('NoColDoorGlass', (x0 + .1, y - .008, BASE + .30), (x1 - .1, y + .008, BASE + 1.96)); g = bpy.data.materials.new('ClearGlass'); g.use_nodes = True; b = next(n for n in g.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(0xCFE3EA), 1); b.inputs['Roughness'].default_value = .05; pane.data.materials.append(g)
    leafb = slab('Block_door-convcolonly', (x0, y - .04, BASE), (x1, y + .04, BASE + 2.08))
    door.name = door.data.name = 'NoColDoor'; bpy.context.view_layer.update()
    for o in (door, pane, leafb): o.parent = hinge; o.matrix_parent_inverse = hinge.matrix_world.inverted()
    def join(obs, name): only(*obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
    out = join(list(los.values()), 'NoColDinerOut'); lit = join(glow, 'NoColDinerGlow')
    only(out, lit, hinge, door, pane, leafb, *blocks)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_diner.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('DINER OK: %d + %d + %d triangles, %.0f s' % (len(out.data.polygons), len(lit.data.polygons), len(door.data.polygons), time.time() - t0), flush=True)

def preview(his, glow, path):
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_cavity = False; sh.show_shadows = True; sc.render.resolution_x, sc.render.resolution_y = 1500, 850
    for o in glow: a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); c = o.data.materials[0].node_tree.nodes; c = next(n for n in c if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value; a.data.foreach_set('color', list(c) * len(o.data.vertices))
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 30
    V = {'front': ((-7, -11, 3.2), (-.3, 0, 2.2)), 'door': ((-.6, -5.2, 2.0), (-2.3, 0, 1.7)), 'right': ((3.2, -5.0, 1.8), (2.4, 0, 1.0)), 'sign': ((0, -5.5, 4.4), (.2, 2, 4.8)), 'back': ((9, 16, 5), (0, 4, 2)), 'left': ((-6.2, -3.2, 1.6), (-3.9, 0, 1.2))}
    for k in opt('--views', ','.join(V)).split(','):
        e, l = V[k]; cam.location = e; cam.rotation_euler = (Vector(l) - Vector(e)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = path + '_' + k + '.png'; bpy.ops.render.render(write_still=True)
if __name__ == "__main__": main()
