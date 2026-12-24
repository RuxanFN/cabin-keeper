"""
The grocery in clay (Christian, 2026-12-21): the same false-front corner store on the same measurements as town_map.py's
grocery_bld, modelled the way the Maple Diner is (build_diner.py, clay_kit.py). Its glass, walls to walk into and bare room
are still town_grocery.glb's; this is what you see round them.

  blender.exe -b --factory-startup --python build_grocery.py -- [--only front,head,...] [--preview <path prefix>] [--views front,...] [--out <dir>]

Writes godot/assets/models/clay_grocery.glb: NoColGroceryOut (baked, one material), NoColGroceryGlow (bulbs and lanterns),
the door on its hinge ShopDoor, and Block_ hulls for the things on the ground. --preview renders the dense clay, no bake.

Metres, Blender's axes, the store's own space: x -4..4, the front wall at y 0 facing -Y, z 0 the ground.
"""
import bmesh, bpy, math, os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_kit import *
import clay_kit
from build_diner import Big, cull, glowmat, opt, OUT, IRON, SNOW, ICE
from build_shop_props import hull

X2, D, T, FL = 4.0, 8.0, .16, .35
RF, FH = FL + 3.4, FL + 4.5                             # the flat roof, the false front's top
LW, RW = (-3.55, -.95, FL + .55, FL + 2.4), (.95, 3.55, FL + .55, FL + 2.4)   # openings (x0, x1, z0, z1)
DOOR, DTOP, TR0, TR1 = .5, FL + 2.15, FL + 2.22, FL + 2.45
HOLES = [LW, RW, (-DOOR, DOOR, FL - 1, TR1)]
MUSTARD, MUSTARD2, GREEN, GREEN2, CREAM = 0xDDAE50, 0xB98634, 0x3E6E4A, 0x294D35, 0xF2E9D3
FIR, FIR2, FIR3 = 0x2F5A3C, 0x3E7049, 0x27492F
WOOD, WOOD2, STRAW, STRAW2, BRASS, INK = 0xA8754A, 0x6E4A2C, 0xCB9C5A, 0x8E6434, 0xC99A48, 0x2A2622
APPLE, ORANGE, CABB, RED, RED2 = 0xC2302A, 0xE58A2C, 0x86AD5C, 0xC8342C, 0x8E2620
STONES, MORTAR = (0x8C857C, 0x7A736B, 0x9C948A, 0x857668), 0x5E5850


def shade(a, b, f=5, t=.4): return lambda x, y, z: mix(paint(len(x), a), b, t * ss(noise(x, y, z, f), -.1, 1))
def snowy(x, y, z): return mix(paint(len(x), SNOW), 0xD5DFEC, .4 * ss(noise(x, y, z, 7), 0, 1))
def chance(a, b): return np.abs(np.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1
def holed(x, z, grow=0.0): return np.maximum.reduce([np.minimum(np.minimum(x - h[0], h[1] - x), np.minimum(z - h[2], h[3] - z)) + grow for h in HOLES])   # + inside an opening
def soft(q, r): return np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum.reduce(q), 0) - r

LAP, RUN = .18, 2.9
def board_cell(s, z): row = np.floor((z - FL) / LAP); return row, s / RUN + chance(row, 3.1)
def boards(n, s, z):   # fat lapped clapboards: n out from the wall, s along it
    row, u = board_cell(s, z); t = (z - FL) / LAP - row
    return soft([np.abs(n - .016 - .014 * (.5 - t)) - .008, np.abs(t - .5) * LAP - .058, np.abs(u % 1 - .5) * RUN - (RUN / 2 - .031)], .022)
def board_tone(s, z, n=0):
    row, u = board_cell(s, z); h = chance(row, np.floor(u)); c = mix(paint(len(s), MUSTARD), MUSTARD2, .30 * h)
    return woody(c, s + 3.1 * row, z + .83 * row, row * .37)
def stone_cell(s, z):
    row = np.floor((z + .15) / .25); u = s / .44 + .5 * (row % 2); i = np.floor(u); return row, u, i
def stones(n, s, z):
    row, u, i = stone_cell(s, z); w = .44
    return soft([np.abs(n - .035) - .022, np.abs(u % 1 - .5) * w - (w / 2 - .062 - .02 * chance(i, row)), np.abs(((z + .15) / .25) % 1 - .5) * .25 - (.125 - .058)], .046) - .006 * noise(s, n, z, 13)
def stone_tone(s, z):
    row, u, i = stone_cell(s, z); h = chance(i, row + 5); c = paint(len(s), STONES[0])
    for k in (1, 2, 3): m = h > k / 4; c[m] = rgb(STONES[k])
    return c * stone_tone_(s, z * 0, z)[:, None]
def drift(c, at, r, lump=.03, f=5, k=.03): c.P(lambda x, y, z: ell(x, y, z, at, r) - lump * noise(x, y, z, f), snowy, sum(((at[i] - r[i] - lump, at[i] + r[i] + lump) for i in range(3)), ()), k)
def ledge_snow(c, at, half, lump=.02, f=7, k=.02):   # snow lying along something: a soft slab, its middle at `at`
    c.P(lambda x, y, z: rbox(x, y, z, at, half, min(half) * .95) - lump * noise(x, y, z, f) - lump * .4 * noise(x, y, z, f * 2.6), snowy, sum(((at[i] - half[i] - lump * 1.5, at[i] + half[i] + lump * 1.5) for i in range(3)), ()), k)
def icicles(c, spots, seed, lo=.10, hi=.30, r=.030):
    for (x, y, z), l in zip(spots, np.random.default_rng(seed).uniform(lo, hi, len(spots))): c.rod((x, y, z), (x + .008, y, z - l), r, ICE, r * .3, k=.03)
def tuft(c, at, r, n, seed, w=.016, up=False):
    rng = np.random.default_rng(seed)
    for i in range(n):
        v = rng.normal(size=3); v /= np.linalg.norm(v); v[2] = abs(v[2]) if up else v[2]
        c.rod(tuple(np.array(at) + v * r * .45), tuple(np.array(at) + v * r * rng.uniform(.9, 1.25)), w, (FIR, FIR2, FIR3)[i % 3], w * .4, k=.006)
def bow(c, at, s=1.0):
    x, y, z = at
    for t in (-1, 1): c.ball((x + t * .06 * s, y, z + .012 * s), (.062 * s, .030 * s, .042 * s), RED, .006); c.rod((x, y, z), (x + t * .045 * s, y - .004, z - .13 * s), .014 * s, RED2, .022 * s, k=.006)
    c.ball((x, y - .008 * s, z), .028 * s, RED2)
def apple(c, at, r, col=APPLE, seed=0):
    x, y, z = at; g = lambda X, Y, Z: mix(mix(paint(len(X), col), 0xE8A23C, .45 * ss(noise(X + seed, Y, Z, 1.6 / r), .2, 1)), 0x7E1A18, .4 * ss(z - Z, 0, r))
    c.P(lambda X, Y, Z: ell(X, Y, Z, at, (r, r, r * .92)) + r * .34 * np.exp(-((np.hypot(X - x, Y - y) / (r * .30)) ** 2)) * (Z > z), g, (x - r, x + r, y - r, y + r, z - r, z + r), r * .06)
    c.rod((x, y, z + r * .5), (x + r * .16, y, z + r * 1.18), r * .085, WOOD2, k=r * .04)
def cabbage(c, at, r, seed=0):
    x, y, z = at; tone = lambda X, Y, Z: mix(mix(paint(len(X), CABB), 0xCFE0A0, .7 * ss(np.sin(9 * np.arctan2(Y - y, X - x) + 5 * (Z - z) / r + seed), .55, 1)), 0x55823E, .5 * ss(noise(X + seed, Y, Z, 2.2 / r), 0, 1))
    c.ball(at, (r, r, r * .88), tone, k=r * .03, lump=r * .05, f=3 / r)
    for i in range(5):   # its outer leaves, curling away
        a = seed + i * tau / 5; q = (x + r * .42 * math.cos(a), y + r * .42 * math.sin(a), z - r * .12)
        c.P(lambda X, Y, Z, q=q: smax(np.abs(ell(X, Y, Z, q, (r * .82, r * .82, r * .85))) - r * .035, -(ell(X, Y, Z, at, (r * .97,) * 3)), r * .04), tone, (q[0] - r, q[0] + r, q[1] - r, q[1] + r, z - r, z + r * .45), r * .03)
def plank_box(c, w, d, h, slats=2, col=None, t=.022):   # an open slatted box round the origin
    col = col or grain(WOOD, WOOD2, 0, 60, .5); g = h / slats
    c.box((0, 0, 0), (w, d, t), WOOD2, .008)
    for i in range(slats):
        for s in (-1, 1): c.box((0, s * (d / 2 - t / 2), i * g + .006), (w, t, g - .014), col, .009); c.box((s * (w / 2 - t / 2), 0, i * g + .006), (t, d - t, g - .014), grain(WOOD, WOOD2, 1, 60, .5), .009)
    for sx in (-1, 1):
        for sy in (-1, 1): c.box((sx * (w / 2 - t * 1.2), sy * (d / 2 - t * 1.2), 0), (.034, .034, h + .012), WOOD2, .009)

GROUPS, PROPS = {}, {}
def group(name, S, vox, tris):
    def reg(f): GROUPS[name] = (f, S, vox, tris); return f
    return reg
def prop(name, x, y, yaw, tris, S=2.4, vox=.0030):   # what stands on the ground: each its own hull
    def reg(f): PROPS[name] = (x, y, yaw, tris, f, S, vox); return f
    return reg

# ---------------------------------------------------------------- the building
@group('front', 4.6, .0028, 19000)
def _(c):
    c.P(lambda x, y, z: smax(np.abs(y + .004) - .012, holed(x, z, .03), .01), MUSTARD2, (-4.03, 4.03, -.02, .02, FL - .02, FH - .1), .004)
    c.P(lambda x, y, z: smax(boards(-y, x, z), np.maximum(holed(x, z, .06), np.abs(x) - 4.03), .012), lambda x, y, z: board_tone(x, z), (-4.04, 4.04, -.07, .01, FL, FH - .15), .004)
    tr = shade(GREEN, GREEN2, 4, .45)
    for i, x in enumerate((-X2 + .13, -.735, .735, X2 - .13)):   # pilasters on plinths, a fluted face
        w = .30 if i in (0, 3) else .25
        c.box((x, -.045, FL), (w, .15, 2.80), tr, .035, .008); c.box((x, -.065, FL - .02), (w + .09, .19, .34), tr, .04, .01); c.box((x, -.065, FL + 2.62), (w + .09, .19, .13), tr, .04, .01)
        for s in (-1, 1): c.rod((x + s * .055, -.122, FL + .48), (x + s * .055, -.122, FL + 2.46), .020, GREEN2, k=.01)
    c.box((0, -.055, FL + 2.78), (2 * X2 + .10, .17, .24), tr, .045, .01); c.rod((-X2 - .06, -.135, FL + 3.03), (X2 + .06, -.135, FL + 3.03), .036, CREAM, k=.01)
    for x0, x1, z0, z1 in (LW, RW):   # a fat frame, a ledge, the kick panels under each window
        m = (x0 + x1) / 2; w = x1 - x0
        for x in (x0 - .035, x1 + .035): c.box((x, -.035, z0 - .04), (.10, .12, z1 - z0 + .10), tr, .035, .01)
        c.box((m, -.035, z1 - .005), (w + .16, .12, .12), tr, .035, .01); c.box((m, -.075, z0 - .085), (w + .26, .22, .09), tr, .038, .01)
        c.box((m, -.035, FL - .015), (w + .20, .10, z0 - FL - .025), tr, .02, .008)
        for k in (-1, 1): c.box((m + k * w / 4, -.075, FL + .10), (w / 2 - .18, .05, z0 - FL - .24), shade(0x4C8059, GREEN, 5, .5), .022, .008)
        ledge_snow(c, (m, -.10, z0 + .020), (w / 2 + .07, .075, .030), .012, 9)
        for s, r in ((-1, .20), (1, .15)): drift(c, (m + s * (w / 2 - .10), -.045, z0 + .03), (r, .06, r * .55), .008, 12, .02)
    for s in (-1, 1): c.box((s * (DOOR + .055), -.03, FL), (.09, .13, TR1 - FL + .04), tr, .032, .01); c.box((s * (DOOR - .001), .07, FL), (.024, .18, TR1 - FL), tr, .010, .004)
    c.box((0, -.03, TR1 + .005), (2 * DOOR + .20, .13, .11), tr, .035, .01); c.box((0, .07, DTOP + .008), (2 * DOOR + .02, .13, .054), tr, .02, .008)

@group('sash', 3.0, .0029, 9000)
def _(c):   # cream window bars, deep enough to see from inside too
    col = shade(CREAM, 0xD9CDB2, 6, .4)
    for x0, x1, z0, z1 in (LW, RW):
        m = (x0 + x1) / 2; zb = z0 + (z1 - z0) * .78
        for x in (x0 + .035, x1 - .035): c.box((x, T / 2, z0), (.075, T - .015, z1 - z0), col, .026, .008)
        for z in (z0, z1 - .075): c.box((m, T / 2, z), (x1 - x0, T - .015, .08), col, .026, .008)
        c.box((m, T / 2, zb - .032), (x1 - x0 - .05, .11, .064), col, .026, .01); c.box((m, T / 2, z0 + .03), (.066, .11, z1 - z0 - .06), col, .026, .01)
    for x in (-DOOR + .022, DOOR - .022): c.box((x, T / 2, TR0 - .005), (.05, .12, TR1 - TR0 + .01), col, .02, .008)
    for z in (TR0 - .01, TR1 - .042): c.box((0, T / 2, z), (2 * DOOR, .12, .048), col, .02, .008)

@group('gold', 1.9, .0030, 5000)
def _(c):   # what the windows say, one word to a pane
    f = shade(0xE0AE3E, 0xB57F22, 14, .4)
    for x, z, t, s in ((-2.87, 1.93, 'FRESH', .165), (-1.63, 1.93, 'PRODUCE', .130), (1.63, 1.93, 'DRY GOODS', .108), (2.87, 1.93, '& DAIRY', .138)): c.text(t, (x, .060, z), s, f, th=.014, font='slab', k=.003)
    for x in (-2.87, -1.63, 1.63, 2.87): c.line([(x - .40, .060, 1.735), (x - .15, .060, 1.710), (x + .15, .060, 1.710), (x + .40, .060, 1.735)], .010, f)

@group('head', 4.0, .0028, 17000)
def _(c):   # the name board, the cornice, all that lies on it
    tr = shade(GREEN, GREEN2, 4, .45); z = FL + 3.45
    c.box((0, -.045, z - .42), (4.86, .12, .84), CREAM, .055, .01); c.box((0, -.085, z - .345), (4.66, .12, .69), tr, .045, .008)
    c.text('GROCERY', (0, -.145, z), .43, shade(CREAM, 0xDCCDAA, 5, .4), th=.045, font='slab', k=.01)
    for s in (-1, 1):
        for v in (-1, 1): c.ball((s * 2.20, -.147, z + v * .25), (.028, .018, .028), BRASS)
        x = s * 3.05   # an apple on a round board
        c.P(lambda X, Y, Z, x=x: smax(np.hypot(X - x, Z - z) - .30, np.abs(Y + .05) - .045, .02), tr, (x - .31, x + .31, -.10, .0, z - .31, z + .31), .01); c.torus((x, -.075, z), .315, .042, CREAM, axis=1, k=.01)
        for dx, r in ((-.055, .125), (.055, .125)): c.ball((x + dx, -.11, z - .035), (r, .085, .150), shade(APPLE, 0x8E1E1C, 8, .5), .05)
        c.ball((x - .075, -.185, z + .025), (.030, .014, .042), 0xF0A79C, .01); c.rod((x, -.12, z + .09), (x + .02, -.125, z + .20), .019, WOOD2, k=.006)
        with c.at((x + .085, -.13, z + .175), ay=-32): c.ball((0, 0, 0), (.082, .024, .040), 0x7FB04E, .006)
    c.box((0, -.13, FH - .22), (2 * X2 + .32, .34, .20), tr, .05, .012); c.box((0, -.16, FH - .04), (2 * X2 + .44, .42, .10), tr, .045, .012); c.rod((-X2 - .13, -.31, FH - .215), (X2 + .13, -.31, FH - .215), .030, CREAM, k=.01)
    for x in np.linspace(-X2 + .14, X2 - .14, 13):   # fat scroll brackets
        c.box((x, -.12, FH - .42), (.11, .20, .24), tr, .04, .012); c.ball((x, -.215, FH - .27), (.057, .075, .075), GREEN, .02); c.ball((x, -.105, FH - .43), (.055, .075, .06), GREEN, .02)
    ledge_snow(c, (0, -.105, FH + .105), (X2 + .20, .275, .085), .045, 3.4, .03)
    for x, r in ((-3.3, .55), (-1.9, .42), (1.75, .5), (3.1, .62)): drift(c, (x, -.14, FH + .13), (r, .19, .105), .02, 6, .06)
    rng = np.random.default_rng(6); icicles(c, [(x + rng.uniform(-.11, .11), -.315, FH - .215) for x in np.arange(-X2 - .06, X2 + .1, .27) if rng.random() < .72], 7, .07, .30, .026)

AY0, AY1, AZ, SLOPE = .02, -.90, FL + 2.98, .56   # the awning: where it meets the wall, its front edge, its height at the wall
ST = 7.64 / 20                                     # one stripe, one scallop
def az_(x, y): return AZ + (y - AY0) * SLOPE + .016 * np.cos((x / ST) * tau) * ss(-y, .05, .5)   # billowing a little at each stripe
def stripe(x): return np.where((np.floor(x / ST + 10) % 2 < 1)[:, None], rgb(0x3F7A50), rgb(CREAM))
@group('awning', 4.6, .0028, 15000)
def _(c):
    c.P(lambda x, y, z: smax(np.abs(z - az_(x, y)) * .87 - .024, np.maximum(np.abs(x) - 3.82, np.maximum(y - AY0, AY1 - y)), .02), lambda x, y, z: stripe(x), (-3.84, 3.84, AY1 - .03, AY0 + .02, AZ - .62, AZ + .06), .006)
    top = AZ + (AY1 - AY0) * SLOPE + .012
    def scallop(x, y, z):
        u = np.abs((x / ST + 10) % 1 - .5) * ST; e = np.where(z > top - .13, u - ST / 2 * .955, np.hypot(u, z - top + .13) - ST / 2 * .955)
        return smax(smax(smax(e, z - top, .012), np.abs(y - AY1 - .012 * np.cos(x * 5)) - .022, .016), np.abs(x) - 3.82, .01)
    c.P(scallop, lambda x, y, z: stripe(x), (-3.84, 3.84, AY1 - .04, AY1 + .04, top - .33, top), .006)
    c.rod((-3.85, AY1, top), (3.85, AY1, top), .034, CREAM, k=.012)
    for s in (-1, 1): c.rod((s * 3.78, AY1 + .02, top - .02), (s * 3.78, -.02, FL + 2.42), .022, IRON); c.rod((s * 3.78, AY1 + .02, top - .02), (s * 3.78, .0, AZ - .02), .022, IRON); c.ball((s * 3.78, -.04, FL + 2.42), (.045, .04, .06), IRON)
    edge = lambda x: -.50 + .10 * np.sin(x * 1.7 + 1) + .055 * np.sin(x * 4.3) + .03 * np.sin(x * 9.1 + 2)   # snow, slipping down it
    c.P(lambda x, y, z: smax(np.abs(z - az_(x, y) - .06) - .058 - .020 * noise(x, y, z, 5), np.maximum(np.maximum(edge(x) - y, y + .035), np.abs(x) - 3.76), .07), snowy, (-3.8, 3.8, -.75, 0, AZ - .45, AZ + .14), .02)
    for x, w in ((-2.65, .22), (-.35, .16), (1.35, .26), (3.0, .18)): drift(c, (x, AY1 + .03, top + .035), (w, .09, .055), .012, 9, .03)
    icicles(c, [(x, AY1 - .006, top - .30) for x in ST * (np.array([-9, -8, -5, -1, 2, 5, 6, 9]) + .5)], 12, .07, .17, .020)

@group('steps', 3.2, .0030, 3600)
def _(c):
    st = shade(0x9A9288, 0x716A62, 5, .5)
    c.box((0, -.20, -.14), (1.72, .42, FL + .14), st, .045, .02, .006); c.box((0, -.55, -.14), (2.02, .34, FL / 2 + .14), st, .045, .02, .006); c.box((0, .05, FL - .06), (1.02, .24, .062), st, .02)
    for x, y, z, r in ((-.72, -.15, FL, .13), (.73, -.13, FL, .12), (-.86, -.46, FL / 2, .13), (.87, -.45, FL / 2, .12)):   # swept into the corners
        for k, q in ((0, 1.0), (1, .6)): drift(c, (x - math.copysign(k * r * .75, x), y - k * .03, z), (r * q, r * q * .85, r * q * .42), .012, 12, .05)

@group('sides', 7.4, .0025, 17000)
def _(c):   # boards down both sides and across the back, the stone footing all round
    out = lambda x, y: np.maximum(np.abs(x) - X2, y - D)
    top = lambda y: np.where(y < .9, FH - .12, RF - .04)
    def wall(x, y, z):
        a = np.maximum(boards(np.abs(x) - X2, y + 20 * (x > 0), z), y - D - .03); b = np.maximum(boards(y - D, x + 7, z), np.abs(x) - X2 - .03)
        return smax(np.minimum(a, b), np.maximum(z - top(y), -.02 - y), .012)
    c.P(wall, lambda x, y, z: board_tone(np.where(y > D - .02, x + 7, y + 20 * (x > 0)), z), (-4.08, 4.08, -.04, 8.08, FL, FH - .1), .006)
    c.P(lambda x, y, z: smax(np.abs(out(x, y) - .003) - .012, np.maximum(np.maximum(z - top(y), FL - .02 - z), -y), .01), MUSTARD2, (-4.03, 4.03, 0, 8.03, FL - .03, FH - .1), .004)
    def foot(x, y, z): return np.maximum(np.minimum.reduce([np.maximum(stones(np.abs(x) - X2, y + 9 * (x > 0), z), np.abs(y - D / 2) - D / 2 - .06), np.maximum(stones(y - D, x + 5, z), np.abs(x) - X2 - .06), np.maximum(stones(-y, x + 7, z), np.maximum(np.abs(x) - X2 - .06, .84 - np.abs(x)))]), z - FL - .02)
    def fs(x, y): return np.where(y > D - .02, x + 5, np.where(y < .02, x + 7, y + 9 * (x > 0)))
    c.P(foot, lambda x, y, z: stone_tone(fs(x, y), z), (-4.12, 4.12, -.12, 8.12, -.20, FL + .03), .01)
    c.P(lambda x, y, z: smax(np.abs(np.maximum(out(x, y), -y) - .012) - .016, np.abs(z - .08) - .27, .01), MORTAR, (-4.05, 4.05, -.05, 8.05, -.20, FL), .006)
    gr = shade(GREEN, GREEN2, 3, .45)
    for s in (-1, 1):
        c.box((s * (X2 + .02), .10, FL), (.11, .24, FH - FL - .15), gr, .04, .01); c.box((s * (X2 + .015), D - .06, FL), (.11, .22, RF - FL), gr, .04, .01); c.rod((s * (X2 + .035), .2, FL + 1.72), (s * (X2 + .035), D - .1, FL + 1.72), .038, gr, k=.01)
        c.box((s * (X2 - .1), D + .015, FL), (.22, .11, RF - FL), gr, .04, .01)
    def bank(at, half): c.P(lambda x, y, z: np.maximum(ell(x, y, z, (at[0], at[1], 0), half), -.12 - z) - .05 * noise(x, y, 0 * z, 1.9) - .02 * noise(x, y, z, 5), snowy, (at[0] - half[0] - .1, at[0] + half[0] + .1, at[1] - half[1] - .1, at[1] + half[1] + .1, -.13, half[2] + .1), .08)
    bank((-4.05, 5.6), (.62, 3.1, .20)); bank((4.05, 6.3), (.60, 2.5, .24)); bank((0, 8.05), (4.9, .62, .24))   # snow banked against the footing

@group('roof', 7.4, .0026, 9000)
def _(c):
    gr = shade(GREEN, GREEN2, 3, .45); back = grain(0x8A6A42, 0x5E4428, 2, 16, .5)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 4.45, RF + .13), (X2 + .03, 3.62, .19), .13) - .05 * noise(x, y, z, 1.8) - .015 * noise(x, y, z, 5), snowy, (-4.1, 4.1, .75, 8.15, RF - .06, RF + .40), .03)
    for s in (-1, 1): c.box((s * (X2 + .03), 4.45, RF - .10), (.13, 7.25, .17), gr, .05, .012)
    c.box((0, D + .03, RF - .10), (2 * X2 + .19, .13, .17), gr, .05, .012)
    c.box((0, .19, RF - .02), (2 * X2 - .3, .09, FH - RF - .04), back, .03, .01)   # behind the false front: bare planks, its two struts
    for s in (-1, 1):
        c.box((s * (X2 - .19), .50, RF - .02), (.09, .80, FH - RF - .10), back, .03, .01); c.box((s * (X2 - .06), .50, FH - .12), (.30, .92, .09), gr, .035, .01); ledge_snow(c, (s * (X2 - .06), .55, FH + .015), (.13, .42, .055), .02, 6)
        c.rod((s * 1.6, .22, FH - .3), (s * 1.6, 1.5, RF + .1), .05, WOOD2)
    cx, cy, w = 2.8, 7.2, .29   # the brick flue
    def cell(x, y, z): row = np.floor((z - RF) / .15); s = np.where(np.abs(x - cx) > np.abs(y - cy), y - cy, x - cx); return s / .30 + .5 * (row % 2) + .25, row
    def bricks(x, y, z): u, row = cell(x, y, z); return soft([np.maximum(np.abs(x - cx), np.abs(y - cy)) - w + .03, np.abs(u % 1 - .5) * .30 - .105, np.abs(((z - RF) / .15) % 1 - .5) * .15 - .038], .034)
    def tone(x, y, z):
        u, row = cell(x, y, z); h = chance(np.floor(u), row); q = paint(len(x), 0x9A4634); q[h > .4] = rgb(0x8A3B2D); q[h > .75] = rgb(0xA85440); return q
    c.box((cx, cy, RF), (2 * w - .03, 2 * w - .03, 1.24), 0x8C7E70, .02); c.P(bricks, tone, (cx - w - .02, cx + w + .02, cy - w - .02, cy + w + .02, RF, RF + 1.2), .008)
    c.box((cx, cy, RF + 1.18), (.76, .76, .14), 0x8C857C, .05, .02); c.cyl((cx, cy, RF + 1.3), .15, .22, 0x9C5238, .03)
    for a in range(4): drift(c, (cx + .27 * math.cos(a * pi / 2 + .8), cy + .27 * math.sin(a * pi / 2 + .8), RF + 1.34), (.17, .17, .085), .015, 9)
    for x, y, r, h in ((-2.4, 5.4, .20, .58), (-1.6, 5.9, .14, .44)): c.cyl((x, y, RF + .1), r, h, 0x71879B, .04, .03); c.cyl((x, y, RF + .1 + h), r * 1.45, .11, 0x8FA3B5, .05, .02); drift(c, (x, y, RF + .23 + h), (r * 1.4, r * 1.4, .12), .015, 9)

@group('crown', 2.6, .0030, 7000)
def _(c):   # new: a crate of the store's best, the size of a bathtub, up on the parapet
    with c.at((0, -.09, FH + .10), ay=-2):
        plank_box(c, 1.62, .50, .44, 2, grain(0xB98450, 0x7E5836, 0, 34, .5), .05)
        c.box((0, -.262, .10), (.92, .035, .24), CREAM, .03, .006); c.text('FRESH', (0, -.285, .22), .150, RED, th=.022, font='slab', k=.004)
        c.box((0, 0, .2), (1.5, .38, .18), STRAW2, .05)
        apple(c, (-.50, -.03, .52), .225); apple(c, (-.13, .04, .47), .19, 0xD9742C, 3); cabbage(c, (.27, -.01, .53), .235, 1)
        with c.at((-.13, -.02, .60), ay=24): c.ball((.02, -.05, .20), (.080, .075, .26), 0xE9BE78, .02); [c.box((.02, -.120, .06 + k * .11), (.075, .02, .025), 0xB97A38, .008) for k in range(3)]   # a loaf
        for k, (x, a) in enumerate(((.56, 6), (.68, 24))):   # carrots, tops up
            with c.at((x, -.02 + .06 * k, .28), ay=a):
                c.rod((0, 0, .0), (0, 0, .34), .045, shade(0xE9772A, 0xB9541A, 16, .5), .085, k=.01)
                for i in range(7): b = i * .9; c.line([(0, 0, .36), (.05 * math.cos(b), .05 * math.sin(b), .50), (.13 * math.cos(b), .12 * math.sin(b), .62)], .017, (0x5E9444, 0x4A7C38)[i % 2], .026, k=.01)
        for x, r in ((-.72, .11), (.05, .12), (.74, .12)): drift(c, (x, -.10, .455), (r, .10, .045), .01, 12)
        drift(c, (-.53, .0, .735), (.13, .12, .05), .01, 12); drift(c, (.27, .02, .74), (.16, .15, .06), .01, 12)

@group('mural', 3.4, .0030, 7000)
def _(c):   # new: a painted sign on the long wall the diner looks at (facing -X), with its own lamp
    with c.at((-X2 - .055, 4.25, FL + 1.80), az=-90):
        c.box((0, -.02, -.84), (3.30, .09, 1.68), shade(GREEN, GREEN2, 4, .45), .04, .01); c.box((0, -.045, -.77), (3.14, .08, 1.54), shade(CREAM, 0xDCC9A0, 3, .6), .03, .008)
        c.text("PRUITT'S", (.0, -.088, .47), .32, RED, th=.026, font='slab', k=.005); c.line([(-1.30, -.09, .19), (-.4, -.09, .215), (.4, -.09, .19), (1.30, -.09, .215)], .020, 0xE0AE3E)
        c.text('GOOD FOOD', (.40, -.088, -.09), .230, GREEN2, th=.022, k=.005); c.text('GOOD COMPANY', (.40, -.088, -.46), .168, GREEN2, th=.022, k=.005)
        with c.at((-1.08, -.10, -.26)):   # a shopping bag with things poking out
            c.slab([(-.23, -.36), (.23, -.36), (.26, .06), (-.26, .06)], .05, shade(0xC9A06A, 0x9C7442, 9, .5), (0, 0, 0), .02, .006); c.ball((-.12, 0, .13), (.10, .035, .10), APPLE, .01); c.ball((.03, 0, .16), (.12, .035, .12), CABB, .01)
            c.rod((.14, 0, .05), (.22, 0, .33), .045, 0xE0B06A, .038); c.rod((-.20, 0, .06), (-.24, 0, .24), .030, 0xE9772A, .018)
        c.line([(0, .02, .98), (0, -.22, 1.10), (0, -.42, 1.00)], .024, IRON); c.lathe([(0, .0), (.17, -.13), (.15, -.13), (0, -.03)], GREEN2, (0, -.42, 1.00), .014); drift(c, (0, -.42, 1.0), (.12, .12, .045), .01, 12)
        ledge_snow(c, (0, -.05, .855), (1.62, .06, .035), .014, 8)

@group('lamps', 1.8, .0032, 5000)
def _(c):   # a lantern on each pilaster by the door, a wreath over it, the bulbs' wire along the awning
    for s in (-1, 1):
        x, z = s * .735, FL + 2.0
        c.box((x, -.125, z + .02), (.11, .04, .30), IRON, .02); c.line([(x, -.14, z + .24), (x, -.24, z + .31), (x, -.32, z + .22)], .018, IRON, k=.01)
        c.cyl((x, -.32, z - .16), .095, .035, IRON, .012); c.lathe([(0, .10), (.118, .10), (.05, .20), (0, .21)], IRON, (x, -.32, z), .01); c.ball((x, -.32, z + .200), (.095, .095, .042), SNOW, .02)
        for a in range(4): t = pi / 4 + a * pi / 2; c.rod((x + .076 * math.cos(t), -.32 + .076 * math.sin(t), z - .14), (x + .08 * math.cos(t), -.32 + .08 * math.sin(t), z + .11), .013, IRON)
    x, y, z = 0, -.14, TR1 + .16
    c.torus((x, y, z), .15, .036, FIR, axis=1, k=.01)
    for i in range(16): a = i * tau / 16; tuft(c, (x + .15 * math.cos(a), y - .01, z + .15 * math.sin(a)), .052, 7, i, .013); (c.ball((x + .15 * math.cos(a + .1), y - .055, z + .15 * math.sin(a + .1)), .016, RED) if i % 2 else None)
    bow(c, (x, y - .06, z - .15), .95)
WIRE_Y, WIRE_Z = AY1 - .045, AZ + (AY1 - AY0) * SLOPE + .02
HOOKS = np.linspace(-3.8, 3.8, 9)
def strand(i, t): a, b = HOOKS[i], HOOKS[i + 1]; return (a + (b - a) * t, WIRE_Y, WIRE_Z - .10 * math.sin(pi * t))
@group('wire', 1.8, .0036, 3000)
def _(c):
    for i in range(8):
        c.line([strand(i, t) for t in np.linspace(0, 1, 5)], .0095, FIR3, n=3)
        for t in (.1, .3, .5, .7, .9): x, y, z = strand(i, t); c.rod((x, y, z), (x, y, z - .035), .015, FIR3)

# ---------------------------------------------------------------- the things standing outside
def paddle(c, at, a, b, az=0):   # a price on a stick
    with c.at(at, az=az, ax=-6): c.rod((0, 0, -.02), (0, 0, .16), .011, WOOD2); c.box((0, -.012, .12), (.42, .026, .20), CREAM, .02, .003); c.text(a, (0, -.026, .265), .050, GREEN2, th=.007, k=.002); c.text(b, (0, -.026, .180), .066, RED, th=.007, k=.002)
def stand(c, kinds, seed):
    rng = np.random.default_rng(seed); wd = grain(WOOD, WOOD2, 2, 50, .45)
    for x in (-.70, 0, .70):
        for y, h in ((-.24, .33), (.20, .47)): c.box((x, y, -.06), (.062, .062, h + .06), wd, .018)
    c.rod((-.72, -.24, .14), (.72, -.24, .14), .022, WOOD2); c.rod((-.72, .20, .14), (.72, .20, .14), .022, WOOD2)
    with c.at((0, -.02, .40), ax=15):
        c.box((0, 0, -.03), (1.62, .62, .045), grain(WOOD, WOOD2, 0, 50, .45), .016)
        for j, (kind, name, price) in enumerate(kinds):
            with c.at(((j - .5) * .79, 0, .018)):
                plank_box(c, .73, .54, .17, 2); c.box((0, 0, .02), (.67, .48, .07), shade(STRAW, STRAW2, 26, .8), .01)
                r = {'apple': .060, 'orange': .062, 'cabbage': .105}[kind]; nx, ny = (3, 2) if kind == 'cabbage' else (5, 4)
                for lay in range(2 if kind != 'cabbage' else 1):
                    for ix in range(nx - lay):
                        for iy in range(ny - lay):
                            p = ((ix - (nx - lay - 1) / 2) * .64 / nx + rng.uniform(-.008, .008), (iy - (ny - lay - 1) / 2) * .46 / ny + rng.uniform(-.008, .008), .095 + r * .6 + lay * r * 1.25)
                            if kind == 'apple': apple(c, p, r, APPLE if rng.random() < .8 else 0xA9B843, ix * 3 + iy)
                            elif kind == 'orange': c.ball(p, r, shade(ORANGE, 0xC96A18, 34, .5), .002, .0012, 120); c.ball((p[0], p[1], p[2] + r * .97), .010, 0x5E7A34)
                            else: cabbage(c, p, r, ix + iy * 2.3)
                paddle(c, (.0, .23, .16), name, price)
    ledge_snow(c, (-.05, -.325, .335), (.55, .03, .018), .008, 14)
@prop('stand_left', -2.55, -.56, 0, 7600, 2.2)
def _(c): stand(c, (('apple', 'APPLES', '5c'), ('orange', 'ORANGES', '8c')), 3)
@prop('stand_right', 2.55, -.56, 0, 7600, 2.2)
def _(c): stand(c, (('cabbage', 'CABBAGE', '10c'), ('apple', 'APPLES', '5c')), 4)
@prop('bushel', 3.66, -1.30, 10, 2400, 1.7)
def _(c):   # a bushel of apples, one that got away
    n = 22
    def shell(x, y, z): t = np.arctan2(y, x); R = .20 + .065 * z / .33; q = np.hypot(x, y) - R; return smax(np.abs(q + .012) - .013 - .004 * np.abs(np.cos(t * n / 2)), np.abs(z - .165) - .165, .008)
    c.P(shell, lambda x, y, z: mix(paint(len(x), STRAW), STRAW2, .6 * ss(np.abs(np.cos(np.arctan2(y, x) * n / 2)), .35, .05)), (-.3, .3, -.3, .3, 0, .335), .004); c.cyl((0, 0, 0), .19, .24, STRAW2, .01)
    for z, r in ((.05, .218), (.175, .243), (.315, .272)): c.torus((0, 0, z), r, .017, shade(WOOD, WOOD2, 20, .5), flat=1.5)
    for s in (-1, 1): c.line([(s * .272, -.06, .30), (s * .305, -.05, .37), (s * .305, .05, .37), (s * .272, .06, .30)], .012, IRON)
    rng = np.random.default_rng(2)
    for k, (r, z, m) in enumerate(((.165, .315, 8), (.085, .375, 5), (.0, .42, 1))):
        for i in range(m): a = i * tau / m + k; apple(c, (r * math.cos(a), r * math.sin(a), z + rng.uniform(-.01, .01)), .064, APPLE if rng.random() < .85 else 0xD9742C, i + 5 * k)
    apple(c, (-.36, -.13, .050), .056, APPLE, 4); drift(c, (.17, .15, .36), (.10, .09, .04), .01, 14)
@prop('chalk_board', -3.60, -1.40, -10, 3200, 1.8)
def _(c):   # hot cider today
    for s in (1, -1):
        with c.at((0, -s * .17, 0), ax=-s * 11, az=0 if s > 0 else 180):
            c.box((0, 0, 0), (.64, .045, .94), grain(WOOD, WOOD2, 2, 50, .45), .02); c.box((0, -.016, .11), (.52, .03, .76), 0x2B3130, .012, .004)
            if s > 0:
                c.text('HOT', (-.115, -.034, .775), .085, 0xF3EAD6, th=.010, k=.002); c.text('CIDER', (0, -.034, .655), .115, 0xF0C25A, th=.010, k=.002)
                c.box((-.02, -.034, .29), (.21, .016, .23), 0xC9803A, .02, .003); c.torus((.10, -.034, .41), .055, .013, 0xC9803A, axis=1); c.box((-.02, -.036, .485), (.23, .018, .035), 0xF6EEDC, .015); c.rod((-.09, -.04, .50), (-.13, -.04, .585), .010, 0x8A4A24)
                for x in (.0, .06): c.line([(x, -.036, .54), (x + .018, -.036, .565), (x, -.036, .59)], .006, 0xF3EAD6)
                c.text('FREE CUP INSIDE', (0, -.034, .205), .040, 0xF3EAD6, th=.009, k=.002); apple(c, (.17, -.035, .80), .040)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .945), (.32, .07, .035), .034) - .012 * noise(x, y, z, 16), snowy, (-.35, .35, -.09, .09, .89, 1.0), .02)
def potted(c, seed):   # new: a little fir in a tub, a bow on it
    c.lathe([(0, 0), (.15, 0), (.195, .15), (.19, .27), (.165, .27), (.16, .23), (0, .23)], grain(WOOD, WOOD2, 2, 60, .5), (0, 0, 0), .012, ribs=14, rib=.010)
    for z, r in ((.055, .176), (.215, .205)): c.torus((0, 0, z), r, .014, IRON, flat=1.4)
    c.ball((0, 0, .235), (.155, .155, .05), 0x3A2A1E); c.rod((0, 0, .22), (0, 0, .42), .032, WOOD2)
    for i, (r, z0, h) in enumerate(((.235, .34, .36), (.190, .56, .32), (.135, .76, .30))):
        def d(x, y, z, r=r, z0=z0, h=h, i=i): a = np.arctan2(y, x); q = np.hypot(x, y); t = np.clip((z - z0) / h, 0, 1); R = r * (1 - t) ** .85 * (1 + .10 * np.sin(a * 8 + i * 1.7 + seed) * (1 - t)); return smax((q - R) * .75, (z0 - .03 * np.abs(np.sin(a * 4 + i * .85 + seed)) + .06 * (1 - q / r)) - z, .02) - .005 * noise(x, y, z, 32)
        c.P(d, lambda x, y, z, z0=z0, h=h: mix(mix(paint(len(x), FIR), 0x1F4430, ss(noise(x, y, z, 26), -.4, .7)), SNOW, .80 * ss(z0 + .045 + .03 * noise(x + seed, y, z, 17) - z, 0, .035)), (-r * 1.15, r * 1.15, -r * 1.15, r * 1.15, z0 - .04, z0 + h), .015)
    for k in range(9): t = k / 9; r, z = .21 * (1 - t) + .02, .42 + t * .52; a = t * tau * 2.6 + seed; c.ball((r * math.cos(a), r * math.sin(a), z), .020, RED if k % 2 else 0xE0AE3E)
    bow(c, (0, -.205, .20), 1.0)
@prop('fir_left', -1.40, -.36, 0, 2600, 1.9)
def _(c): potted(c, 0)
@prop('fir_right', 1.40, -.36, 25, 2600, 1.9)
def _(c): potted(c, 2)
@prop('sled', -4.95, -.34, 8, 4600, 2.4)
def _(c):   # new: the delivery sled, loaded for somebody up the hill
    rd = shade(RED, RED2, 8, .4)
    for y in (-.19, .19):
        c.line([(-.52, y, .025), (.30, y, .025), (.50, y, .06), (.60, y, .17), (.54, y, .27), (.45, y, .24)], .024, rd, n=5)
        for x in (-.38, .0, .32): c.rod((x, y, .03), (x, y * .88, .20), .021, WOOD2)
    for y in (-.17, -.06, .06, .17): c.box((-.03, y, .20), (1.02, .092, .03), grain(WOOD, WOOD2, 0, 50, .45), .012)
    for x in (-.38, .0, .32): c.box((x, 0, .175), (.05, .42, .03), WOOD2, .01)
    c.line([(.56, -.15, .22), (.78, -.10, .08), (.86, .05, .03), (.74, .18, .03)], .013, 0xD9C7A0, n=5)
    with c.at((-.16, 0, .228), az=4):
        plank_box(c, .56, .36, .24, 2); c.box((0, 0, .02), (.50, .30, .14), STRAW2, .02); c.box((0, -.186, .055), (.36, .02, .12), CREAM, .012, .003); c.text('TO THE INN', (0, -.199, .115), .040, GREEN2, th=.007, k=.002)
        c.lathe([(0, 0), (.048, 0), (.052, .15), (.026, .21), (.028, .25), (0, .25)], 0xF6F2E8, (-.19, .07, .15), .006); c.cyl((-.19, .07, .395), .032, .02, 0x2E5A8E, .006)
        c.box((.16, .04, .13), (.17, .13, .24), shade(0xC9A06A, 0x9C7442, 12, .5), .02, .004, .003); c.ball((.16, .04, .385), (.075, .055, .04), 0xE9BE78)
        apple(c, (-.03, -.06, .205), .060); apple(c, (.05, .06, .205), .058, 0xA9B843, 2); cabbage(c, (-.07, .08, .215), .080, 1)
        with c.at((.02, -.10, .19), ay=72): c.ball((0, 0, .0), (.036, .038, .17), 0xE0B06A, .01)
    drift(c, (.33, .06, .245), (.12, .11, .035), .01, 14)
@prop('trees', -4.42, 1.55, -90, 7000, 3.0)
def _(c):   # new: cut firs against the wall, a sign on a stake (its back is the wall)
    for i, (x, h, r, ln) in enumerate(((-.62, 1.75, .30, 5), (.02, 2.05, .34, -2), (.66, 1.55, .29, -6))):
        with c.at((x, -.10, 0), ax=-9, ay=ln):
            c.rod((0, 0, -.02), (0, 0, h * .4), .042, WOOD2)
            for j in range(4):
                z0, hh, rr = .24 + j * (h - .5) / 4, (h - .3) / 2.7, r * (1 - j * .19)
                def d(x, y, z, r=rr, z0=z0, h=hh, i=i * 3 + j): a = np.arctan2(y, x); q = np.hypot(x, y); t = np.clip((z - z0) / h, 0, 1); R = r * (1 - t) ** .8 * (1 + .10 * np.sin(a * 8 + i * 1.7) * (1 - t)); return smax((q - R) * .75, (z0 - .04 * np.abs(np.sin(a * 4 + i)) + .08 * (1 - q / r)) - z, .03) - .008 * noise(x, y, z, 22)
                c.P(d, lambda x, y, z, z0=z0, h=hh, i=i: mix(mix(paint(len(x), FIR), 0x1F4430, ss(noise(x, y, z, 20), -.4, .7)), SNOW, .80 * ss(z0 + .06 + .05 * noise(x + i, y, z, 11) - z, 0, .05)), (-rr * 1.15, rr * 1.15, -rr * 1.15, rr * 1.15, z0 - .06, z0 + hh), .02)
    c.rod((.34, -.42, -.03), (.34, -.42, .72), .026, WOOD2); c.box((.34, -.445, .50), (.56, .035, .30), CREAM, .03, .005); c.text('TREES', (.34, -.466, .69), .105, GREEN2, th=.012, k=.003); c.text('1 COIN', (.34, -.466, .565), .075, RED, th=.012, k=.003); ledge_snow(c, (.34, -.44, .815), (.27, .035, .022), .008, 14)
@prop('firewood', 4.36, 2.60, 90, 5600, 2.8)
def _(c):   # new: split logs, stacked and snowed on
    rng = np.random.default_rng(11)
    for x in (-.86, .86): c.box((x, .02, -.03), (.07, .34, .98), grain(WOOD, WOOD2, 2, 40, .5), .02)
    for y in (-.10, .13): c.box((0, y, .02), (1.75, .06, .06), WOOD2, .015)
    for row in range(5):
        for i in range(9 - row % 2):
            x, z, r = -.70 + (i + .5 * (row % 2)) * .175, .165 + row * .150, rng.uniform(.074, .086); y0 = rng.uniform(-.015, .025)
            def tone(X, Y, Z, x=x, z=z, y0=y0): q = np.hypot(X - x, Z - z); e = mix(paint(len(X), 0xDDB27A), 0xB07C48, .6 * ss(np.sin(q * 210), .1, .9)); m = (np.abs(Y - y0) > .150) & (q < .066); b = grain(0x7A5638, 0x4A3220, 1, 80, .7)(X, Y, Z); b[m] = e[m]; return b
            c.P(lambda X, Y, Z, x=x, z=z, r=r, y0=y0: smax(np.hypot(X - x, Z - z) - r - .004 * np.sin(np.arctan2(Z - z, X - x) * 5 + x * 9), np.abs(Y - y0) - .165, .012), tone, (x - r - .01, x + r + .01, y0 - .17, y0 + .17, z - r - .01, z + r + .01), .003)
    ledge_snow(c, (0, .0, .925), (.90, .20, .055), .035, 6, .03); c.box((-.02, -.185, .42), (.62, .03, .20), CREAM, .02, .004); c.text('FIREWOOD', (-.02, -.202, .52), .072, RED2, th=.010, k=.003)
@prop('churns', 4.42, .62, 80, 2600, 2.0)
def _(c):   # new: two milk churns waiting for the dairy truck
    st = shade(0x9FB0BE, 0x71879B, 10, .5)
    for x, y, s in ((-.19, .02, 1.0), (.20, -.03, .88)):
        c.lathe([(0, 0), (.150 * s, 0), (.155 * s, .40 * s), (.085 * s, .53 * s), (.090 * s, .60 * s), (0, .60 * s)], st, (x, y, 0), .012)
        for z, r in ((.03, .160), (.40, .162), (.565, .096)): c.torus((x, y, z * s), r * s, .014, 0x71879B)
        c.lathe([(0, .60 * s), (.100 * s, .60 * s), (.085 * s, .66 * s), (0, .67 * s)], st, (x, y, 0), .010); drift(c, (x + .01, y, .685 * s), (.085, .085, .035), .008, 16)
        for a in (-1, 1): c.line([(x + a * .11 * s, y, .50 * s), (x + a * .185 * s, y, .49 * s), (x + a * .160 * s, y, .39 * s)], .012, 0x71879B)
    c.text('DAIRY', (-.19, -.133, .24), .040, 0x2E5A8E, th=.022, k=.003)

@group('door', 1.9, .0032, 3200)
def _(c):   # shut, in the store's space; main() hangs it on its hinge
    x0, w, y, h = -.48, .96, T / 2, 2.11; dg = shade(0x2F6440, 0x21482F, 6, .5)
    def d(x, y_, z):
        a = rbox(x, y_, z, (x0 + w / 2, y, FL + .012 + h / 2), (w / 2, .034, h / 2 - .006), .022); p = rbox(x, y_, z, (x0 + w / 2, y, FL + (.92 + h - .13) / 2), (w / 2 - .125, .3, (h - .13 - .92) / 2), .05); return smax(a, -p, .025)
    c.P(d, dg, (x0, x0 + w, y - .04, y + .04, FL, FL + h + .02), .006)
    for s in (-1, 1):
        c.box((x0 + w / 2, y + s * .034, FL + .30), (w - .30, .030, .50), shade(0x4C8059, 0x2F6440, 6, .5), .014, .005); c.box((x0 + w / 2, y + s * .034, FL + .04), (w - .12, .018, .17), BRASS, .008)
        c.box((x0 + w - .075, y + s * .036, FL + .93), (.07, .018, .23), BRASS, .008); c.ball((x0 + w - .075, y + s * .078, FL + 1.04), (.036, .036, .036), BRASS, .008); c.rod((x0 + w - .075, y + s * .03, FL + 1.04), (x0 + w - .075, y + s * .07, FL + 1.04), .016, BRASS)
    c.text('PUSH', (x0 + w / 2, y - .036, FL + .848), .050, 0xE0AE3E, th=.012, k=.003)

def glows():
    """name, colour, strength, triangles, scale, parts"""
    BULBS = [strand(i, t) for i in range(8) for t in (.1, .3, .5, .7, .9)]
    def bulbs(k): return lambda c: [c.ball((x, y, z - .070), (.030, .030, .044), 0) for x, y, z in BULBS[k::4]]
    def warm(c):
        for s in (-1, 1): c.ball((s * .735, -.32, FL + 1.99), (.052, .052, .090), 0)
        with c.at((-X2 - .055, 4.25, FL + 1.80), az=-90): c.ball((0, -.42, .905), (.055, .055, .055), 0)
    return [('GroXmas%d' % k, h, 2.0, 900, 2, bulbs(k)) for k, h in enumerate((0xFF3A2A, 0xFFB43A, 0x3AD05A, 0x3A8AFF))] + [('GroLantern', 0xFFD9A0, 2.6, 600, 2, warm)]

# ---------------------------------------------------------------- build
def hidden(name, S, low):   # the faces nobody can see: they'd only take up map and triangles
    def f(c, n):
        x, y, z = (c * S).T; z = z + low
        if name in ('front', 'head'): return (y > -.004) & (np.abs(x) < X2 - .02) & (z < FH - .1) & ~((np.abs(x) < .56) & (z > DTOP) & (z < TR0))
        if name == 'sides': return (np.abs(x) < X2 - .004) & (y > -.004) & (y < D - .004) | (z < -.15)
        if name == 'roof': return (z < RF + .02) & (np.abs(x) < X2 - .03) & (y < D - .03)
        if name == 'steps': return z < -.08
        if name == 'mural': return x > -X2 - .03
        return np.zeros(len(x), bool)
    return f

def main():
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_kit._words.clear(); only_ = opt('--only'); want = only_.split(',') if only_ else None; prev = opt('--preview')
    todo = [(n, f, S, v, t, (0, 0, 0)) for n, (f, S, v, t) in GROUPS.items()] + [(n, f, S, v, t, (x, y, yaw)) for n, (x, y, yaw, t, f, S, v) in PROPS.items()]
    his, S_, at_, tris = [], {}, {}, []
    for n, f, S, vox, tr, at in todo:
        if want and n not in want and not (n in PROPS and 'props' in want): continue
        c = Big(n, S, vox, tr); f(c); o = sculpt(c); zs = o['low'] * S; cull(o, hidden(n, S, zs)); S_[n], at_[n] = S, (at[0], at[1], zs, at[2])
        his.append(o); tris.append(tr); print('sculpted %-12s %7d faces %s  %.0fs' % (n, len(o.data.polygons), tuple(round(v * S, 2) for v in o.dimensions), time.time() - t0), flush=True)
    glow = []
    for n, h, s, tr, S, f in glows():
        if want and 'glow' not in want: continue
        c = Big(n, S, .0036, tr); f(c); o = sculpt(c); o.location.z = o['low'] * S; o.scale = (S,) * 3; only(o)
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tr / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        o.data.color_attributes.remove(o.data.color_attributes['Col']); o.data.materials.append(glowmat(n, h, s)); glow.append(o)
    def place(o, n): x, y, z, yaw = at_[n]; o.location = (x, y, z); o.rotation_euler = (0, 0, math.radians(yaw)); o.scale = (S_[n],) * 3
    if prev:
        for o in his: place(o, o.name)
        return preview(his, glow, prev)
    los = bake(his, tris, 4096, 'Grocery'); print('baked %.0fs' % (time.time() - t0), flush=True)
    for n, o in los.items(): place(o, n)
    only(*los.values(), *glow); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    blocks = [hull(los[n]) for n in PROPS]
    for o in blocks: o.name = o.name.replace('_lo', '')
    door = los.pop('door'); hinge = bpy.data.objects.new('ShopDoor', None); bpy.context.collection.objects.link(hinge); hinge.location = (-.48, T / 2, FL)
    def slab(name, a, b):   # a box from corner a to corner b
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        for v in me.vertices: v.co = [(a[i] + b[i]) / 2 + v.co[i] * (b[i] - a[i]) for i in range(3)]
        return o
    pane = slab('NoColDoorGlass', (-.38, T / 2 - .008, FL + .90), (.38, T / 2 + .008, FL + 2.0)); g = bpy.data.materials.new('ClearGlass'); g.use_nodes = True; b = next(n for n in g.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(0xCFE3EA), 1); b.inputs['Roughness'].default_value = .05; pane.data.materials.append(g)
    leaf = slab('Block_door-convcolonly', (-.48, T / 2 - .035, FL), (.48, T / 2 + .035, FL + 2.11))
    door.name = door.data.name = 'NoColDoor'; bpy.context.view_layer.update()
    for o in (door, pane, leaf): o.parent = hinge; o.matrix_parent_inverse = hinge.matrix_world.inverted()
    def join(obs, name): only(*obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
    out = join(list(los.values()), 'NoColGroceryOut'); lit = join(glow, 'NoColGroceryGlow')
    only(out, lit, hinge, door, pane, leaf, *blocks)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_grocery.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('GROCERY OK: %d + %d + %d triangles, %.0f s' % (len(out.data.polygons), len(lit.data.polygons), len(door.data.polygons), time.time() - t0), flush=True)

def preview(his, glow, path):
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_shadows = True; sc.render.resolution_x, sc.render.resolution_y = 1400, 800
    for o in glow: a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); m = next(n for n in o.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); a.data.foreach_set('color', list(m.inputs['Base Color'].default_value) * len(o.data.vertices))
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 30
    V = {'front': ((0, -10, 2.2), (0, 0, 2.5)), 'left': ((-8.5, -5.5, 2.4), (-2.6, 1.5, 1.9)), 'right': ((8.0, -4.5, 2.0), (3.0, 1.5, 1.6)), 'door': ((.9, -3.6, 1.7), (0, 0, 1.6)), 'stand': ((-3.4, -3.2, 1.6), (-2.5, 0, .9)),
         'top': ((1.4, -4.6, 4.6), (0, 0, 4.6)), 'back': ((8, 14, 6), (0, 4, 2)), 'wall': ((-9.0, 4.0, 2.0), (-4, 3.6, 1.8)), 'stand2': ((3.0, -3.0, 1.5), (2.8, 0, .8))}
    for k in opt('--views', ','.join(V)).split(','):
        e, l = V[k]; cam.location = e; cam.rotation_euler = (Vector(l) - Vector(e)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = path + '_' + k + '.png'; bpy.ops.render.render(write_still=True)
if __name__ == '__main__': main()
