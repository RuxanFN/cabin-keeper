"""
The Maple Diner's inside in clay (Christian, 2026-12-21): the room, furniture and everything on it, each thing where
town_map.py's diner had it (same counter, table and seat heights: props_diner.glb stands on them), plus a few new ones: swags
along the counter, a toaster and plates, a high chair, a word over the door.

  blender.exe -b --factory-startup --python build_diner_inside.py -- [--only stool,bench,...] [--preview <path prefix>] [--out <dir>]

Writes godot/assets/models/clay_diner_in.glb: NoColDinerIn (one baked material), NoColDinerInGlow (bulbs and tubes),
NoColDinerInGlass, and DinerInside-colonly (plain boxes to walk into). A thing used more than once is sculpted once.
Metres, Blender's axes, the diner's own space; a piece is built round its own origin, facing -Y.
"""
import bpy, math, os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_kit import *
from build_diner import Big, rr, along, ring, doorway, spot, cull, glowmat, opt, OUT, STEEL, STEEL2, CHROME, CREAM, RED, RED2, TEAL, IRON, SNOW, GREEN, WOOD, W, D, RC, BASE, WIN0, WIN1, DTOP, H, VX, DOOR, F, Q, L

VINYL, FORM, INK, PLATE, BRASS = 0xB8302A, 0xF1E8D8, 0x2A2622, 0xF6F2E8, 0xC99A48
CRUST, CHERRY, COFFEE, CAKE = 0xD9A35E, 0x9A1A24, 0x3A2114, 0xC98A3E
WALL, FRONT, TABLE = D - .10, .10, BASE + .7825     # the clay wall's face at the back and the front, a table's top
CX0, CX1, CY0, CY1, CT = -3.7, 4.1, 4.3, 4.95, BASE + 1.0525
BY, BT = D - .45, BASE + .96     # the back bar's middle and its top
BOOTHS = (-.75, 1.3, 3.35)
PIECES, GLOWS = {}, []
def piece(name, S, tris, *places, vox=.003, hide=None):   # places: (x, y, z, yaw[, scale])
    def reg(f): PIECES[name] = (f, S, tris, places, vox, hide); return f
    return reg
def glows(name, col, power, S, tris, *places):
    def reg(f): GLOWS.append((name, col, power, S, tris, places, f)); return f
    return reg
def shade(a, b, f=5, t=.4): return lambda x, y, z: mix(paint(len(x), a), b, t * ss(noise(x, y, z, f), -.1, 1))

# ---------------------------------------------------------------- the room
ALL = (-6.05, 6.05, -.05, 7.05)
front = lambda x, y, z: np.maximum(y - (D - RC + .3), doorway(x, y, z))     # where the windows are
@piece('wains', 7, 9000, (0, 0, 0, 0), vox=.0021, hide=lambda x, y, z, n: (rr(x, y) > -.06) & (z < WIN0 - .03))
def _(c):   # fat subway tiles to the sill, a red rail, the window ledge
    TW, TH, z0 = .30, .155, BASE + .11
    cell = lambda x, y, z: (along(x, y) / TW + .5 * (np.floor((z - z0) / TH) % 2), np.floor((z - z0) / TH))
    def tiles(x, y, z):
        s, row = cell(x, y, z); q = [np.abs(s % 1 - .5) * TW - (TW / 2 - .032), np.abs(rr(x, y) + .09) - .005, np.abs(((z - z0) / TH) % 1 - .5) * TH - (TH / 2 - .032)]
        e = np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - .024
        return smax(smax(e, np.maximum(z0 - z, z - z0 - 3 * TH), .01), doorway(x, y, z), .02)
    def col(x, y, z):
        s, row = cell(x, y, z); h = np.abs(np.sin(np.floor(s) * 12.9898 + row * 78.233) * 43758.5453) % 1; return mix(paint(len(x), 0xF3EDE0), 0xE2D8C4, h * .8)
    ring(c, [(-.095, BASE), (-.05, BASE), (-.05, WIN0 - .05), (-.095, WIN0 - .05)], 0xB9AE9C, .008, doorway)
    c.P(tiles, col, (*ALL, z0 - .01, z0 + 3 * TH + .01), .008)
    ring(c, [(-.11, BASE), (-.06, BASE), (-.06, BASE + .08), (-.11, BASE + .08)], IRON, .02, doorway)
    ring(c, [(-.12, WIN0 - .115), (-.06, WIN0 - .115), (-.06, WIN0 - .035), (-.12, WIN0 - .035)], VINYL, .025, doorway)
    ring(c, [(-.18, WIN0 - .01), (-.03, WIN0 - .01), (-.03, WIN0 + .005), (-.18, WIN0 + .005)], CREAM, .022, front)
@piece('upper', 7, 9000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: rr(x, y) > -.04)
def _(c):   # cream plaster over the windows and on the back wall, a crown of red and chrome
    plaster = shade(0xF0E6D2, 0xE2D3B8, 3, .5)
    ring(c, [(-.09, WIN1 + .01), (-.03, WIN1 + .01), (-.03, H - .16), (-.09, H - .16)], plaster, .012, doorway)
    ring(c, [(-.09, WIN0 - .05), (-.05, WIN0 - .05), (-.05, WIN1 + .05), (-.09, WIN1 + .05)], plaster, .012, lambda x, y, z: (D - RC + .28) - y)
    ring(c, [(-.13, H - .24), (-.06, H - .24), (-.06, H - .16), (-.13, H - .16)], CREAM, .025); ring(c, [(-.115, H - .31), (-.06, H - .31), (-.06, H - .275), (-.115, H - .275)], VINYL, .028)
@piece('ceiling', 10, 5000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: n[:, 2] > .4)
def _(c):   # pressed tin, painted cream
    def d(x, y, z):
        u, v = (np.abs((t / 1.0 + o) % 1 - .5) for t, o in ((x, 0), (y - .5, .5))); b = np.maximum(ss(u, .44, .48), ss(v, .44, .48)); r = np.hypot(u, v); rose = .6 * bump(r, .17, .035)
        return smax(smax(rr(x, y) + .10, (H - .185 - .03 * np.maximum(b, rose)) - z, .02), z - (H - .13), .01)
    c.P(d, shade(0xEFE4CE, 0xDDCDB0, 2, .5), (-5.95, 5.95, .05, 6.95, H - .24, H - .12), .01)
    for y in (2.2, 4.8): c.rod((-4.4, y, H - .20), (4.4, y, H - .20), .035, CHROME, k=.02)
@piece('valance', 6, 8000, (0, 0, 0, 0), vox=.0024)
def _(c):   # striped cloth over the windows, gathered on a rail
    P = .24
    def d(x, y, z):
        s = along(x, y) / P; lo = WIN1 - .25 + .05 * np.abs(s % 1 - .5) ** 2 * 4
        return smax(smax(np.abs(rr(x, y) + .155 + .014 * np.sin(s * tau * 2) * ss(WIN1 - z, -.02, .12)) - .015, np.maximum(lo - z, z - WIN1 + .01), .015), front(x, y, z), .02)
    c.P(d, lambda x, y, z: np.where((np.floor(along(x, y) / P) % 2 < 1)[:, None], rgb(VINYL), rgb(0xF4ECDC)), (*ALL, WIN1 - .27, WIN1), .006)
    c.P(lambda x, y, z: smax(np.hypot(rr(x, y) + .155, z - WIN1) - .024, front(x, y, z), .01), CHROME, (*ALL, WIN1 - .03, WIN1 + .03), .008)
@piece('casing', 2.4, 1800, (VX, FRONT, BASE, 180))
def _(c):   # round the doorway, and what it says as you leave
    for s in (-1, 1): c.box((s * (DOOR + .055), .03, 0), (.11, .13, DTOP - BASE + .06), VINYL, .035, .01)
    c.box((0, .03, DTOP - BASE), (2 * DOOR + .22, .13, .10), VINYL, .035, .01); c.text('COME AGAIN', (0, -.036, DTOP - BASE + .05), .058, CREAM, th=.012)
TIL = .3
def floor_tiles():   # the checker with its red border, tile by tile, each turned and picked at random
    rng = np.random.default_rng(4); out = {k: [] for k in ('white0', 'white1', 'black0', 'black1', 'red0')}
    for i in range(int(W / TIL) + 1):
        for j in range(int(D / TIL) + 1):
            x, y = -W / 2 + (i + .5) * TIL, (j + .5) * TIL
            def inn(m): return math.hypot(max(abs(x) - F, 0), max(abs(y - D / 2) - (D / 2 - RC), 0)) + TIL * m < RC - .1 and abs(x) < W / 2 - .25 - (m - .75) * .3 and .25 + (m - .75) * .3 < y < D - .25 - (m - .75) * .3
            if inn(.75):
                k = ('black' if (i + j) % 2 == 0 else 'white' if inn(1.75) else 'red'); k += '0' if k == 'red' else str(rng.integers(2)); out[k].append((x, y, BASE + .006, 90 * int(rng.integers(4))))
    return out
for k_, pl_ in floor_tiles().items():
    def tile(c, h={'w': 0xEFE8DA, 'b': 0x2B2829, 'r': 0xA82C26}[k_[0]], e=int(k_[-1])): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (.146, .146, .016), .012) + .0016 * noise(x + e, y, z, 11), lambda x, y, z: mix(paint(len(x), h), 0x8A7E70, .10 + .12 * ss(noise(x + e, y, z, 9), 0, 1)), (-.15, .15, -.15, .15, -.02, .02))
    piece('tile_' + k_, 2, 30, *pl_, hide=lambda x, y, z, n: n[:, 2] < .1)(tile)

# ---------------------------------------------------------------- booths, tables, stools
@piece('bench', 2.4, 2200, *[(b + s * .7, .78, BASE, 0 if s > 0 else 180) for b in BOOTHS for s in (-1, 1)])
def _(c):   # its back on +X
    v = shade(VINYL, RED2, 7, .45)
    c.box((-.01, 0, 0), (.40, 1.16, .08), IRON, .02); c.box((0, 0, .06), (.46, 1.22, .24), RED2, .05); c.box((0, 0, .275), (.51, 1.25, .045), CHROME, .02)
    for y in (-.31, .31): c.box((-.015, y, .31), (.50, .605, .125), v, .058, .004, .004); c.rod((-.262, y - .24, .345), (-.262, y + .24, .345), .013, CREAM)
    c.box((.235, 0, .33), (.10, 1.23, .70), RED2, .045)
    for i in range(8): y = (i - 3.5) * .148; c.rod((.205, y, .50), (.205, y, .97), .076, v, k=.004)
    c.rod((.215, -.585, 1.065), (.215, .585, 1.065), .082, v, k=.006); c.rod((.135, -.58, 1.0), (.135, .58, 1.0), .013, CREAM)
    for y in (-.628, .628): c.ball((.215, y, 1.065), (.045, .018, .045), CHROME); c.rod((.24, y * .985, .36), (.24, y * .985, .98), .016, CHROME)
@piece('table', 2.4, 1100, *[(b, .74, BASE, 0) for b in BOOTHS])
def _(c):
    def top(x, y, z): e = np.maximum(np.abs(x) - .33, np.abs(y) - .53); return mix(mix(paint(len(x), FORM), 0xDCCBB0, .35 * ss(noise(x, y, z, 30), .1, .8)), VINYL, ss(e, -.072, -.064) * (1 - ss(e, -.052, -.044)))
    c.box((0, 0, .735), (.66, 1.06, .0475), top, .02); c.box((0, 0, .70), (.685, 1.085, .055), CHROME, .02)
    c.lathe([(0, .01), (.24, .01), (.20, .045), (.07, .11), (.045, .22), (.045, .40), (.06, .42), (.06, .45), (.045, .47), (.045, .60), (.11, .69), (0, .70)], CHROME, (0, .16, 0), .01)
@piece('stool', 2.2, 900, *[(x, 3.9, BASE, i * 37) for i, x in enumerate(np.linspace(CX0 + .55, CX1 - .35, 10))])
def _(c):
    c.lathe([(0, .01), (.19, .01), (.16, .05), (.06, .13), (.04, .22), (.04, .55), (.10, .61), (.15, .62), (0, .64)], CHROME, (0, 0, 0), .01)
    for k in range(3): c.torus((0, 0, .625 + k * .036), .165 + k * .012, .020, CHROME)
    c.lathe([(0, .705), (.178, .705), (.178, .74), (0, .756)], shade(VINYL, RED2, 9, .4), (0, 0, 0), .03); c.torus((0, 0, .715), .203, .013, CREAM); c.ball((0, 0, .787), (.02, .02, .008), RED2)

# ---------------------------------------------------------------- the counter and what is on it
def foot(x, y, y0=(CY0 + CY1) / 2, h=(CY1 - CY0) / 2): return np.where(x > CX1, np.hypot(np.maximum(x - CX1, 0), y - y0) - h, np.maximum(np.abs(y - y0) - h, CX0 - x))
@piece('counter', 6, 8000, (0, 0, 0, 0), vox=.0024)
def _(c):
    ym = (CY0 + CY1) / 2; bx = (CX0 - .05, CX1 + .5, CY0 - .2, CY1 + .12); s = lambda x, y: np.where(x > CX1, CX1 + .325 * np.arctan2(x - CX1, np.maximum(ym - y, 1e-6)), x)
    band = lambda off, z0, z1, r=.02: (lambda x, y, z: smax(foot(x, y) - off, np.maximum(z0 - z, z - z1), r))
    c.P(band(0, BASE, CT - .04), STEEL, (*bx, BASE, CT - .04), .01)
    def flute(x, y, z): u = np.abs((s(x, y) / .195) % 1 - .5) * .195; return np.where(y < ym + .1, smax(np.hypot(u, foot(x, y)) - .082, np.maximum(BASE + .18 - z, z - (CT - .30)), .03), 1)
    c.P(flute, lambda x, y, z: mix(paint(len(x), CHROME), STEEL, .5 * (np.floor(s(x, y) / .195) % 2)), (*bx, BASE + .17, CT - .29), .01)
    c.P(band(.03, CT - .27, CT - .14, .03), VINYL, (*bx, CT - .28, CT - .13), .008); c.P(band(.045, CT - .30, CT - .27, .015), CHROME, (*bx, CT - .31, CT - .26), .006); c.P(band(.045, CT - .14, CT - .11, .015), CHROME, (*bx, CT - .15, CT - .10), .006)
    c.P(band(.02, BASE, BASE + .13), IRON, (*bx, BASE, BASE + .14), .008)
    e = lambda x, y: foot(x, y, ym - .05, .425)
    c.P(lambda x, y, z: smax(e(x, y), np.abs(z - CT + .0225) - .0225, .02), lambda x, y, z: mix(mix(paint(len(x), FORM), 0xDCCBB0, .3 * ss(noise(x, y, z, 24), .1, .8)), VINYL, ss(e(x, y), -.085, -.075) * (1 - ss(e(x, y), -.055, -.045))), (CX0 - .02, CX1 + .45, CY0 - .16, CY1 + .06, CT - .05, CT), .008)
    for z in (CT - .022, CT - .052): c.P(lambda x, y, z_, z=z: np.hypot(e(x, y) - .004, z_ - z) - .017, CHROME, (CX0 - .03, CX1 + .46, CY0 - .18, CY1 + .08, z - .02, z + .02), .006)
    c.rod((CX0 + .1, CY0 - .10, BASE + .24), (CX1 - .05, CY0 - .10, BASE + .24), .028, CHROME)
    for x in np.linspace(CX0 + .3, CX1 - .3, 6): c.rod((x, CY0 - .10, BASE + .24), (x, CY0 + .03, BASE + .18), .022, CHROME)
    for i in range(9):   # the keeper's side: cupboards
        x = CX0 + .5 + i * .85; c.box((x, CY1 + .005, BASE + .18), (.74, .05, .62), 0xD8CDB8, .03); c.box((x, CY1 + .025, BASE + .24), (.60, .04, .50), 0xE6DCC8, .03); c.ball((x + .27, CY1 + .055, BASE + .72), .026, BRASS)
def tuft(c, at, r, n, seed, w=.014):
    rng = np.random.default_rng(seed)
    for i in range(n): v = rng.normal(size=3); v /= np.linalg.norm(v); c.rod(tuple(np.array(at) + v * r * .5), tuple(np.array(at) + v * r * rng.uniform(.9, 1.25)), w, (GREEN, 0x3E7049, 0x27492F)[i % 3], w * .4, k=.006)
def bow(c, at, s=1.0, col=0xC8342C):
    x, y, z = at
    for t in (-1, 1): c.ball((x + t * .06 * s, y, z + .012 * s), (.062 * s, .028 * s, .042 * s), col, .006); c.rod((x, y, z), (x + t * .045 * s, y - .004, z - .13 * s), .014 * s, RED2, .022 * s, k=.006)
    c.ball((x, y - .008 * s, z), .028 * s, RED2)
SW = 1.24
@piece('swag', 2.4, 2400, *[(CX0 + .16 + i * SW, CY0 - .195, CT - .035, 0) for i in range(6)])
def _(c):   # new: evergreen along the counter's edge, a bow at each hook
    pt = lambda t: (t * SW, 0, -.12 * math.sin(pi * t)); L_ = [pt(t) for t in np.linspace(0, 1, 9)]; c.line(L_, .030, lambda x, y, z: mix(paint(len(x), GREEN), 0x1F4029, ss(noise(x, y, z, 40), -.3, .6)), k=.012, n=2)
    for i, t in enumerate(np.linspace(.03, .97, 17)): p = pt(t); tuft(c, p, .056, 20, i, .017); c.ball((p[0] + .03, -.060, p[2] + (.02 if i % 2 else -.02)), .015, 0xC8342C)
    bow(c, (.0, -.070, .01), 1.0)
@piece('register', 1.7, 2200, (CX0 + .45, CY0 + .3, CT, 180))
def _(c):
    c.box((0, 0, 0), (.46, .44, .10), grain(0x7A4E30, 0x55331E, 0, 50, .5), .02); c.box((0, -.215, .035), (.36, .03, .05), 0x8E5E3A, .012); c.ball((0, -.235, .06), .018, BRASS)
    br = shade(BRASS, 0x9C6E2C, 14, .5); c.box((0, .06, .09), (.42, .30, .21), br, .045); a = 32
    with c.at((0, -.13, .19), ax=a):
        c.box((0, 0, -.06), (.40, .23, .08), 0x9C6E2C, .02)
        for r in range(3):
            for k in range(6): c.cyl((-.15 + k * .06, -.07 + r * .068, .015), .021, .022, 0xF6EEDC if (r + k) % 5 else VINYL, .008)
    c.box((0, .13, .28), (.34, .13, .24), br, .05); c.box((0, .13, .49), (.24, .10, .07), br, .035); c.ball((0, .13, .565), .028, br); c.box((0, .055, .385), (.27, .03, .10), INK, .014); c.box((0, .044, .395), (.22, .02, .08), 0xF6EEDC, .008); c.text('1.75', (0, .034, .435), .048, VINYL, th=.007)
    c.rod((.20, .05, .22), (.25, .05, .22), .034, 0x9C6E2C); c.rod((.25, .05, .22), (.25, .05, .12), .013, BRASS); c.rod((.25, .05, .12), (.30, .05, .12), .021, 0x7A4E30)
def pie(c, r=.15):
    c.lathe([(0, 0), (r * .82, 0), (r * .97, .05), (0, .05)], CRUST, (0, 0, 0), .006); c.cyl((0, 0, .045), r * .86, .022, CHERRY, .008)
    for i in range(22): a = i * tau / 22; c.ball((r * .93 * math.cos(a), r * .93 * math.sin(a), .062), (.022, .022, .016), shade(CRUST, 0xB97A38, 30, .6), .008)
    for k in range(-2, 3):
        o = k * r * .3; w = r * .82 * math.sqrt(1 - (o / (r * .84)) ** 2); c.rod((o, -w, .070), (o, w, .070), .010, 0xE3B36E); c.rod((-w, o, .076), (w, o, .076), .010, 0xE3B36E)
PC = (3.3, BY - .02, BT)
@piece('pie', 1.3, 800, *[(x, CY0 + .3, CT + .115, i * 40) for i, x in enumerate((2.0, 2.9))], *[(PC[0] + x, PC[1], PC[2] + z, 25 * i, .87) for i, (x, z) in enumerate(((-.38, .065), (.02, .065), (.42, .065), (-.25, .40), (.25, .40)))])
def _(c): pie(c)
@piece('stand', 1.5, 500, *[(x, CY0 + .3, CT, 0) for x in (2.0, 2.9)])
def _(c): c.lathe([(0, 0), (.075, 0), (.05, .02), (.022, .05), (.03, .09), (.20, .095), (.20, .108), (0, .108)], PLATE, (0, 0, 0), .007); c.torus((0, 0, .108), .205, .012, 0xE2A9A4); c.ball((0, 0, .352), (.026, .026, .024), CHROME); c.ball((0, 0, .336), (.036, .036, .010), CHROME)
def shaker(c, x, y, col, cap_=CHROME): c.lathe([(0, 0), (.018, 0), (.014, .05), (0, .05)], col, (x, y, 0), .004); c.ball((x, y, .062), (.018, .018, .014), cap_)
def napkins(c, x, y): c.box((x, y, 0), (.115, .08, .125), CHROME, .022); c.box((x, y - .036, .03), (.075, .02, .07), STEEL2, .012); c.box((x, y, .105), (.085, .045, .045), 0xFBF8F0, .012)
@piece('sugar', 1.2, 700, *[(x, CY0 + .1, CT, 0) for x in (-1.6, .4, 3.7)])
def _(c): c.lathe([(0, 0), (.034, 0), (.036, .02), (.030, .095), (0, .095)], 0xF8F4EA, (0, 0, 0), .006, ribs=8, rib=.003); c.lathe([(0, .10), (.032, .10), (.028, .118), (.010, .145), (0, .145)], CHROME, (0, 0, 0), .004); napkins(c, .15, 0)
@piece('tableset', 1.3, 1500, *[(b, .30, TABLE, 0) for b in BOOTHS])
def _(c):   # napkins, salt and pepper, ketchup and mustard, two menus on the table
    napkins(c, 0, 0); shaker(c, .095, .02, 0xF8F4EA); shaker(c, .145, .02, 0x4A4240)
    for x, col, cp in ((-.14, 0xC0281E, 0xD9443A), (-.205, 0xE2AE2C, 0xF0C648)): c.lathe([(0, 0), (.025, 0), (.027, .10), (.018, .125), (0, .125)], col, (x, .03, 0), .005); c.lathe([(0, .125), (.018, .125), (.004, .175), (0, .175)], cp, (x, .03, 0), .003)
    for s in (-1, 1):
        with c.at((s * .16, .68, .0), az=-s * 9): c.box((0, 0, -.004), (.215, .29, .016), VINYL, .006); c.text('MENU', (0, .06, .0125), .040, CREAM, th=.004, up=True); c.box((0, -.05, .009), (.12, .012, .006), CREAM, .003); c.box((0, -.08, .009), (.09, .010, .006), CREAM, .003)
def mug(c, x, y, z, col=PLATE, fill=COFFEE): c.cup((x, y, z), .042, .085, col, .007, .036, fill=fill, level=.86); c.line([(x + .036, y, z + .068), (x + .072, y, z + .060), (x + .070, y, z + .028), (x + .034, y, z + .020)], .008, col)
@piece('mug', 1.1, 350, (-.6, CY0 + .2, CT, 200), (1.2, CY0 + .2, CT, 40), (BOOTHS[1] + .24, .68, TABLE, 80), (BOOTHS[2] + .24, .44, TABLE, 160))
def _(c): mug(c, 0, 0, 0); c.torus((0, 0, .055), .0415, .004, VINYL)
@piece('cup', 1.1, 450, *[(x, CY0 + .2, CT, a) for x, a in ((-2.6, 30), (.1, 150), (2.6, -20))], (BOOTHS[0] - .20, .62, TABLE, 60), (BOOTHS[2] - .20, .66, TABLE, 220))
def _(c): c.lathe([(0, 0), (.045, 0), (.076, .010), (0, .010)], PLATE, (0, 0, 0), .003); c.torus((0, 0, .012), .070, .004, VINYL); mug(c, 0, 0, .010); c.rod((-.055, -.035, .018), (.03, -.066, .018), .005, CHROME)
def plate(c, r=.11): c.lathe([(0, 0), (r * .7, 0), (r, .014), (r * .72, .008), (0, .008)], PLATE, (0, 0, 0), .004); c.torus((0, 0, .016), r * .96, .0045, VINYL)
@piece('slice', 1.1, 800, (-1.0, CY0 + .18, CT, 20))
def _(c):
    plate(c); w = [(-.055, 0), (.06, -.05), (.068, 0), (.06, .05)]; c.flat(w, .012, CRUST, (0, 0, .010), .004); c.flat(w, .026, CHERRY, (0, 0, .022), .003); c.flat(w, .010, 0xE3B36E, (0, 0, .048), .004); c.ball((.064, 0, .045), (.016, .055, .022), CRUST)
    c.ball((.0, .0, .070), (.026, .026, .016), 0xFBF6EA); c.ball((.002, 0, .086), .009, CHERRY)
    c.rod((-.10, -.14, .008), (.05, -.13, .008), .006, CHROME)
    for i in range(3): c.rod((.05, -.13 + (i - 1) * .010, .008), (.085, -.128 + (i - 1) * .010, .008), .0035, CHROME)
@piece('paper', 1.5, 500, (1.55, CY0 + .3, CT, 12))
def _(c):
    c.box((0, 0, 0), (.30, .38, .012), 0xE9E2D2, .005, .002, .002); c.box((.004, -.004, .010), (.29, .36, .010), 0xF1EBDC, .005); c.text('GAZETTE', (0, .145, .021), .034, INK, th=.003, up=True); c.box((-.07, .055, .018), (.115, .09, .005), 0x9A948A, .003)
    for k in range(5): c.box((.075, .095 - k * .022, .018), (.115, .008, .005), 0x8C867A, .002)
    for k in range(7): c.box((0, -.015 - k * .022, .018), (.25 - .06 * (k == 6), .008, .005), 0x8C867A, .002)
@piece('menus', 1.4, 500, (-2.86, CY0 + .33, CT, -6))
def _(c):
    for i, a in enumerate((3, -5, 2)):
        with c.at((0, 0, i * .015), az=a): c.box((0, 0, 0), (.235, .31, .016), VINYL if i != 1 else 0x9A2A24, .006)
    with c.at((0, 0, .045), az=2): c.text('MAPLE', (0, .07, .003), .038, CREAM, th=.004, up=True); c.text('DINER', (0, .015, .003), .038, CREAM, th=.004, up=True)
@piece('poinsettia', 1.3, 1600, (4.1, CY0 + .32, CT, 0))
def _(c):
    c.lathe([(0, 0), (.075, 0), (.10, .12), (0, .12)], 0xC9A24A, (0, 0, 0), .008, ribs=10, rib=.008)
    for ring_, (n, r, z, col, up) in enumerate(((7, .155, .135, GREEN, 5), (7, .135, .165, 0xC4242A, 14), (6, .095, .185, 0xD8383A, 28))):
        for i in range(n):
            with c.at((0, 0, z), az=i * 360 / n + ring_ * 24):
                with c.at((0, 0, 0), ay=-up): c.P(lambda x, y, z_, r=r: smax(np.hypot(np.abs(y) + r * .42, x - r * .52) - r * .66, np.abs(z_ + .15 * (x - r * .3) ** 2 / r) - .006, .005), col, (0, r * 1.1, -r * .4, r * .4, -.05, .03), .004)
    for i in range(5): c.ball((.016 * math.cos(i * 1.257), .016 * math.sin(i * 1.257), .202), .009, 0xF0C648)
# ---- on the tables
@piece('shake', 1.1, 900, (BOOTHS[0] + .12, .49, TABLE, 0))
def _(c):
    c.lathe([(0, 0), (.042, 0), (.036, .012), (.014, .022), (.030, .05), (.048, .19), (0, .19)], 0xF0A9BC, (0, 0, 0), .004, ribs=10, rib=.004); c.lathe([(0, 0), (.044, 0), (.036, .013), (.014, .022), (0, .022)], 0xD6E6EA, (0, 0, 0), .0045)
    for i, (r, z) in enumerate(((.044, .20), (.034, .222), (.022, .240))): c.torus((0, 0, z), r * .55, r * .5, 0xFBF6EA, k=.004)
    c.ball((0, 0, .268), .017, 0xC4242A); c.line([(0, 0, .28), (.006, 0, .30), (.018, 0, .31)], .003, 0x5A3A26); c.rod((.02, .01, .16), (.055, .02, .33), .007, stripes(0xFBF8F0, VINYL, .03, 2))
@piece('cakes', 1.1, 900, (BOOTHS[1] - .14, .66, TABLE, 0))
def _(c):
    plate(c, .12)
    for k in range(4): c.ball((.004 * (-1) ** k, .003 * k, .022 + k * .017), (.076, .074, .012), shade(CAKE, 0xE7BB74, 40, .7), .002, .002, 40)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .052 - .016 * np.sin(np.arctan2(y, x) * 5), np.abs(z - .087) - .005, .004), 0x8A4414, (-.075, .075, -.075, .075, .08, .094), .003); c.box((.004, .004, .089), (.032, .030, .014), 0xF8E48E, .005)
    c.lathe([(0, 0), (.028, 0), (.032, .07), (.012, .11), (.012, .135), (0, .135)], 0x7A3A14, (.22, -.16, 0), .005); c.cyl((.22, -.16, .135), .017, .016, VINYL); c.torus((.255, -.16, .085), .020, .006, 0x7A3A14, axis=1)
@piece('burger', 1.1, 1200, (BOOTHS[2] + .10, .66, TABLE, 0))
def _(c):
    plate(c, .135); x = -.035; c.cyl((x, 0, .010), .054, .018, 0xD9A057, .007); c.cyl((x, 0, .026), .058, .018, 0x5A3320, .007); c.box((x, 0, .043), (.10, .10, .006), 0xF2B53A, .003); c.torus((x, 0, .050), .050, .009, 0x6FA04A, flat=.7); c.cyl((x, 0, .048), .050, .010, 0xC8382C, .004); c.ball((x, 0, .060), (.058, .058, .036), shade(0xD9964A, 0xB97030, 30, .5)); rng = np.random.default_rng(4)
    for i in range(9): a, r = rng.uniform(0, tau), rng.uniform(.0, .036); c.ball((x + r * math.cos(a), r * math.sin(a), .060 + .036 * math.sqrt(1 - (r / .058) ** 2)), (.005, .0035, .003), 0xFBF0D8)
    for i in range(14):
        a = rng.uniform(0, 180); p = np.array([.062 + rng.uniform(-.018, .022), rng.uniform(-.05, .05), .016 + i * .0025]); v = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), rng.uniform(-.1, .25)]) * .03; c.rod(tuple(p - v), tuple(p + v), .0062, 0xEFC157)

# ---------------------------------------------------------------- behind the counter
@piece('backbar', 5, 4500, (0, 0, 0, 0), vox=.0026)
def _(c):
    c.box((.4, BY, BASE), (8.6, .63, .93), shade(STEEL, STEEL2, 3), .03); c.box((.4, BY - .02, BASE), (8.5, .62, .09), IRON, .02); c.box((.4, BY - .005, BT - .045), (8.7, .71, .045), FORM, .02); c.rod((-3.95, BY - .355, BT - .025), (4.75, BY - .355, BT - .025), .022, CHROME)
    for x in [-3.62] + [-1.05 + i * .70 for i in range(9)]:
        w = .44 if x < -3 else .62; c.box((x, BY - .32, BASE + .14), (w, .05, .50), 0xD8CDB8, .035); c.box((x, BY - .34, BASE + .20), (w - .13, .04, .38), 0xE6DCC8, .03); c.box((x, BY - .32, BASE + .68), (w, .05, .19), 0xD8CDB8, .03); c.rod((x - .09, BY - .37, BASE + .775), (x + .09, BY - .37, BASE + .775), .020, CHROME); c.ball((x + w / 2 - .09, BY - .355, BASE + .58), .024, CHROME)
GX = -2.4
@piece('range', 2.8, 3000, (GX, BY - .02, BASE, 0))
def _(c):
    c.box((0, 0, .06), (1.8, .72, .88), shade(STEEL, STEEL2, 4), .04); c.box((0, .02, 0), (1.7, .62, .08), IRON, .02); c.box((0, -.345, .79), (1.78, .06, .14), IRON, .025)
    for k in range(6): x = -.7 + k * .28; c.rod((x, -.37, .86), (x, -.41, .86), .038, VINYL); c.rod((x, -.43, .835), (x, -.43, .885), .010, CREAM)
    c.box((0, -.35, .13), (1.52, .06, .58), CHROME, .04); c.box((0, -.375, .22), (1.02, .04, .28), 0x2A2420, .03); c.box((0, -.392, .28), (.80, .012, .05), 0xE07A2E, .006); c.rod((-.62, -.44, .665), (.62, -.44, .665), .026, CHROME)
    for s in (-1, 1): c.rod((s * .55, -.44, .665), (s * .55, -.36, .665), .020, CHROME)
    c.box((0, -.005, .925), (1.72, .62, .045), 0x37342F, .015); c.box((0, -.33, .925), (1.74, .06, .05), CHROME, .02); c.box((0, .32, .92), (1.8, .06, .34), CHROME, .028)
    for s in (-1, 1): c.box((s * .885, 0, .92), (.05, .66, .15), CHROME, .022)
@piece('breakfast', 1.4, 1800, (GX, BY, BASE + .97, 0))
def _(c):   # on the griddle
    for k in range(3): c.ball((-.55, -.05, .010 + k * .017), (.070, .068, .011), shade(CAKE, 0xE7BB74, 40, .7), .002)
    c.box((-.55, -.05, .050), (.034, .032, .016), 0xF8E48E, .005); c.ball((-.36, .10, .008), (.075, .07, .010), 0xEBC98A)
    for k in range(2): c.cyl((-.12 + k * .17, -.10, 0), .058, .026, shade(0x5A3320, 0x3A1E12, 50, .6), .010)
    for k in range(3): c.line([(.30, -.14 + k * .05, .010), (.35, -.132 + k * .05, .018), (.40, -.145 + k * .05, .008), (.45, -.133 + k * .05, .018), (.50, -.14 + k * .05, .010)], .013, 0xA8442E if k % 2 else 0x8E3A22, n=3)
    for x, y in ((.45, .08), (.62, -.06)): c.P(lambda x_, y_, z, x=x, y=y: smax(np.hypot(x_ - x, y_ - y) - .058 - .010 * np.sin(np.arctan2(y_ - y, x_ - x) * 3 + x * 9), np.abs(z - .005) - .006, .005), 0xFBF8F0, (x - .08, x + .08, y - .08, y + .08, -.002, .014), .004); c.ball((x + .006, y, .012), (.024, .024, .016), 0xF2AE1E)
    with c.at((.12, .12, .004), az=28): c.box((0, 0, 0), (.09, .10, .008), CHROME, .003); c.line([(0, .05, .004), (0, .09, .022), (0, .22, .034)], .010, IRON)
@piece('hood', 3.4, 1500, (GX, BY + .02, H - .56, 0))
def _(c):
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .20), (1.0, .375, .20), .03), (-.60 * (y + .375) + .80 * (z - .17)), .03), shade(CHROME, STEEL, 3), (-1, 1, -.38, .38, 0, .41), .01)
    c.box((0, 0, -.005), (2.05, .80, .07), VINYL, .03); c.box((0, 0, -.025), (1.86, .62, .04), 0x5A5E62, .012)
    for k in range(9): c.rod((-.8 + k * .2, -.27, -.025), (-.8 + k * .2, .27, -.025), .016, 0x8A8E92)
@piece('tickets', 1.7, 1500, (GX, BY - .43, H - .60, 0))
def _(c):   # the rail of orders, on two arms from the hood
    c.box((0, 0, -.012), (1.9, .035, .035), CHROME, .014); rng = np.random.default_rng(8)
    for s in (-1, 1): c.rod((s * .85, 0, .01), (s * .85, .06, .06), .014, CHROME)
    for k in range(6):
        x = -.8 + k * .3 + rng.uniform(-.04, .04)
        with c.at((x, -.012, 0), ay=rng.uniform(-6, 6), ax=-4):
            c.box((0, 0, -.165), (.10, .010, .165), 0xF8F1DC if k % 3 else 0xF3D9A0, .004, .002, .002); c.box((0, -.007, -.045), (.05, .008, .016), VINYL, .003)
            for l in range(4): c.box((-.008 * (l % 2), -.007, -.075 - l * .022), (.066 - .018 * (l % 2), .007, .008), 0x4A5A86, .002)
@piece('urn', 1.7, 1100, (-.6, BY + .05, BT, 0), (.05, BY + .05, BT, 0))
def _(c):
    c.lathe([(0, .0), (.135, .0), (.135, .02), (.15, .05), (.155, .42), (.13, .47), (0, .47)], shade(CHROME, STEEL, 6), (0, 0, 0), .010); c.torus((0, 0, .055), .158, .014, VINYL); c.torus((0, 0, .41), .160, .014, VINYL); c.lathe([(0, .47), (.135, .47), (.12, .52), (.05, .565), (0, .57)], CHROME, (0, 0, 0), .010); c.ball((0, 0, .60), .028, IRON)
    for s in (-1, 1): c.line([(s * .15, 0, .36), (s * .20, 0, .35), (s * .20, 0, .28), (s * .15, 0, .27)], .013, IRON)
    c.rod((0, -.15, .11), (0, -.21, .11), .018, CHROME); c.rod((0, -.205, .11), (0, -.205, .065), .014, CHROME); c.rod((0, -.20, .12), (0, -.215, .175), .014, IRON); c.rod((.07, -.150, .16), (.07, -.150, .36), .013, COFFEE); c.box((-.03, -.158, .25), (.12, .02, .07), CREAM, .010); c.text('HOT', (-.03, -.171, .285), .034, VINYL, th=.005)
@piece('brewer', 1.6, 1900, (2.1, BY + .02, BT, 0))
def _(c):
    c.box((0, 0, 0), (.50, .40, .05), CHROME, .02); c.box((0, .11, .03), (.50, .17, .48), 0x3A3634, .035); c.box((0, -.0, .36), (.50, .36, .16), 0x3A3634, .04); c.box((0, -.17, .40), (.42, .03, .08), CHROME, .014); c.ball((.16, -.19, .44), .013, 0xE0402E); c.ball((.11, -.19, .44), .013, 0x6FA04A)
    for x, h in ((-.13, 0x2E2A28), (.13, 0xE0701E)):
        c.cyl((x, -.09, .045), .078, .012, IRON); c.lathe([(0, .058), (.062, .058), (.082, .10), (.075, .15), (.045, .19), (0, .19)], lambda a, b, z: np.where((z < .148)[:, None], rgb(COFFEE), rgb(0xC9DADF)), (x, -.09, 0), .006); c.cyl((x, -.09, .188), .050, .028, h, .010); c.line([(x, -.14, .20), (x, -.20, .195), (x, -.205, .12), (x, -.165, .095)], .013, h)
        c.lathe([(0, .31), (.03, .31), (.055, .37), (0, .37)], CHROME, (x, -.09, 0), .006)
@piece('mixer', 1.5, 900, (.75, BY + .05, BT, 0))
def _(c):
    c.box((0, 0, 0), (.20, .22, .045), CHROME, .02); c.box((0, .055, .03), (.10, .08, .36), 0x7DB8A6, .035); c.ball((0, -.005, .40), (.085, .125, .065), 0x7DB8A6, .02); c.torus((0, -.005, .40), .088, .008, CHROME); c.rod((0, -.07, .35), (0, -.07, .24), .010, CHROME); c.lathe([(0, .05), (.042, .05), (.055, .235), (.048, .235), (.038, .06), (0, .06)], CHROME, (0, -.07, 0), .004); c.ball((0, -.12, .42), .016, VINYL)
@piece('glasses', 1.2, 900, (1.25, BY, BT, 0))
def _(c):   # sundae glasses, and one made up
    for i, x in enumerate((-.2, 0, .2)):
        c.lathe([(0, 0), (.038, 0), (.012, .018), (.012, .035), (.032, .06), (.046, .14), (.040, .14), (.027, .065), (0, .055)], 0xBFD9DF, (x, .02 * (i % 2), 0), .004, ribs=8, rib=.003)
    for z, r, h in ((.125, .036, 0xF0A9BC), (.155, .034, 0xFBF0D8)): c.ball((0, .02, z), r, h, lump=.003, f=50)
    c.ball((0, .02, .193), .012, 0xC4242A)
@piece('toaster', 1.5, 1300, (4.32, BY + .02, BT, 0))
def _(c):   # new: a toaster with two slices up, a stack of plates and bowls
    c.box((-.10, .04, .012), (.30, .20, .19), CHROME, .06); c.box((-.10, .04, 0), (.32, .22, .035), IRON, .015); c.rod((-.262, .04, .13), (-.285, .04, .13), .016, IRON); c.ball((.055, .0, .06), .016, VINYL)
    for y in (0, .08): c.box((-.10, y, .13), (.20, .030, .13), shade(0xD9A057, 0xA86A2C, 40, .8), .014); c.box((-.10, y, .195), (.23, .044, .012), IRON, .004)
    for k in range(6): c.lathe([(0, 0), (.07, 0), (.108, .014), (0, .014)], PLATE if k % 2 == 0 else 0xEADFCB, (.20, .04, k * .018), .004)
    for k in range(3): c.lathe([(0, 0), (.035, 0), (.072, .045), (.062, .045), (0, .012)], 0xE2A9A4 if k == 1 else PLATE, (.20, .04, .112 + k * .020), .004)
@piece('case', 2.2, 1200, (*PC, 0))
def _(c):   # the pie case's frame (its glass is below)
    c.box((0, 0, 0), (1.32, .60, .06), CHROME, .02); c.box((0, 0, .745), (1.32, .60, .05), VINYL, .022); c.box((0, 0, .375), (1.24, .52, .022), CHROME, .008)
    for s in (-1, 1):
        for t in (-1, 1): c.rod((s * .63, t * .27, .03), (s * .63, t * .27, .77), .020, CHROME)
    c.box((0, -.30, .752), (.62, .03, .085), CREAM, .012); c.text('FRESH PIE', (0, -.320, .795), .052, VINYL, th=.007)
@piece('menu', 2.2, 5500, (1.4, WALL, BASE + 1.8, 0), vox=.0026)
def _(c):
    c.box((0, -.02, -.54), (3.54, .07, 1.08), VINYL, .035); c.box((0, -.05, -.485), (3.40, .03, .97), CHROME, .012); c.box((0, -.058, -.465), (3.34, .035, .93), shade(0x2B3130, 0x3B4442, 4, .7), .012); y = -.078
    c.text('MAPLE DINER', (0, y, .30), .21, 0xE4503E, th=.014)
    for k, (a, b) in enumerate((('PANCAKES', '2.50'), ('CHERRY PIE', '1.75'), ('COFFEE', '.50'))):
        z = .06 - k * .195; c.text(a, (-.32, y, z), .115, 0xF6EEDC, th=.012); c.text(b, (.62, y, z), .115, 0xF0C25A, th=.012)
    c.line([(-1.0, y, .165), (-.4, y, .155), (.3, y, .165), (1.0, y, .155)], .010, 0xF0C25A)   # chalk: a cup steaming, a slice of pie
    with c.at((-1.33, y, -.02)): c.line([(-.13, 0, .06), (-.10, 0, -.12), (.10, 0, -.12), (.13, 0, .06), (-.13, 0, .06)], .012, 0xF6EEDC, n=3); c.line([(.13, 0, .02), (.20, 0, 0), (.12, 0, -.07)], .011, 0xF6EEDC); [c.line([(x, 0, .12), (x + .03, 0, .17), (x, 0, .22), (x + .03, 0, .27)], .009, 0xF6EEDC) for x in (-.07, 0, .07)]
    with c.at((1.32, y, -.05)): c.line([(-.18, 0, .06), (.16, 0, .14), (.16, 0, -.04), (-.18, 0, -.10), (-.18, 0, .06)], .012, 0xE9B873, n=2); c.line([(-.16, 0, -.03), (.0, 0, .02), (.15, 0, .04)], .014, 0xE4503E); c.ball((.06, 0, .17), .026, 0xE4503E)
@piece('clock', 1.8, 1100, (-4.2, WALL, BASE + 2.0, 0))
def _(c):
    c.torus((0, -.03, 0), .235, .040, VINYL, axis=1); c.P(lambda x, y, z: smax(np.hypot(x, z) - .225, np.abs(y + .02) - .025, .01), 0xFBF6EA, (-.23, .23, -.05, .01, -.23, .23), .004)
    for i in range(12): a = i * pi / 6; r = .175; c.ball((r * math.sin(a), -.046, r * math.cos(a)), .015 if i % 3 == 0 else .009, INK)
    c.rod((0, -.054, 0), (.055, -.054, .08), .012, INK); c.rod((0, -.058, 0), (-.13, -.058, .06), .009, INK); c.ball((0, -.06, 0), .018, VINYL)
def frame(c, w, h): c.box((0, -.015, -h / 2), (w, .05, h), grain(0x7A4E30, 0x55331E, 0, 40, .5), .018); c.box((0, -.035, -h / 2 + .035), (w - .07, .02, h - .07), 0xF4ECDC, .006)
@piece('pic_lake', 1.5, 800, (3.8, WALL, BASE + 1.95, 0))
def _(c):   # the canoe on the lake
    frame(c, .55, .45); c.box((0, -.044, -.145), (.40, .014, .29), 0x7FA9CC, .004); c.slab([(-.19, 0), (-.10, .10), (-.03, .03), (.06, .13), (.19, .0)], .012, 0x5F7F96, (0, -.050, -.02)); c.box((0, -.052, -.145), (.40, .014, .125), 0x3E6FA8, .004)
    c.slab([(-.09, .02), (-.06, -.01), (.06, -.01), (.09, .02)], .014, 0xC8382C, (.02, -.062, -.08)); c.ball((.13, -.054, .10), .024, 0xF6D98A)
@piece('pic_truck', 1.5, 800, (-4.4, WALL, BASE + 1.25, 0))
def _(c):   # Dot's first pie truck
    frame(c, .50, .38); c.box((0, -.044, -.115), (.36, .014, .23), 0xE9B26A, .004); c.box((0, -.050, -.115), (.36, .014, .07), 0x6F8F5E, .004); c.box((-.03, -.058, -.055), (.15, .018, .09), CREAM, .010); c.box((.075, -.058, -.055), (.07, .018, .06), 0x2E5A8E, .010); [c.ball((x, -.066, -.056), (.021, .010, .021), INK) for x in (-.06, .075)]
@piece('wreath', 1.8, 2600, (-.9, WALL, BASE + 1.95, 0))
def _(c):
    c.torus((0, -.06, 0), .19, .045, GREEN, axis=1, k=.01)
    for i in range(20): a = i * tau / 20; tuft(c, (.19 * math.cos(a), -.065, .19 * math.sin(a)), .062, 7, i, .015); (c.ball((.19 * math.cos(a + .1), -.125, .19 * math.sin(a + .1)), .018, 0xC8342C) if i % 2 else None)
    bow(c, (0, -.125, -.19), 1.25)
SIGNS = (('HOT COFFEE', -.6, 0xB02E28, CREAM), ('CHERRY PIE', 1.6, 0xF1E7D2, 0xB02E28), ('EAT HERE', 3.8, 0x2F6B66, CREAM))
for t_, x_, bg_, fg_ in SIGNS:   # tin signs over the windows
    def tin(c, t=t_, bg=bg_, fg=fg_): c.box((0, -.02, -.165), (1.06, .055, .33), CHROME, .024); c.box((0, -.035, -.14), (1.0, .04, .28), shade(bg, 0x6A5A4A, 5, .25), .018); c.text(t, (0, -.057, 0), .10 if len(t) > 8 else .125, fg, th=.011); [c.ball((s * .465, -.056, v * .105), .012, CHROME) for s in (-1, 1) for v in (-1, 1)]
    piece('tin_' + t_[:3], 2, 1000, (x_, FRONT, WIN1 + .30, 180))(tin)

# ---------------------------------------------------------------- round the room
JX, JY = -W / 2 + .42, 2.9
def arch(x, z, r, z0=1.08): return np.where(z > z0, np.hypot(x, np.maximum(z - z0, 0)) - r, np.abs(x) - r)
@piece('jukebox', 2.2, 4200, (JX, JY, BASE, 90))
def _(c):
    c.P(lambda x, y, z: smax(smax(arch(x, z, .39), np.abs(y) - .24, .05), .05 - z, .03), shade(VINYL, RED2, 5, .5), (-.4, .4, -.25, .25, .04, 1.48), .008); c.box((0, 0, 0), (.84, .54, .10), CHROME, .035)
    c.P(lambda x, y, z: smax(smax(np.abs(arch(x, z, .245)) - .020, np.abs(y + .245) - .03, .015), .14 - z, .02), CHROME, (-.28, .28, -.28, -.2, .13, 1.36), .006)   # an inner arch of chrome
    c.box((0, -.235, .14), (.46, .04, .50), 0x6E2A20, .015); [c.rod((x, -.262, .18), (x, -.262, .60), .018, BRASS) for x in np.linspace(-.18, .18, 6)]; c.ball((0, -.27, .39), (.10, .028, .10), CHROME); c.text('PLAY', (0, -.300, .39), .05, VINYL, th=.008)
    with c.at((0, -.25, .74), ax=-18):
        c.box((0, 0, -.02), (.50, .07, .20), CHROME, .025)
        for x in (-.115, .115):
            c.box((x, -.034, .01), (.20, .02, .14), 0xFBF3DE, .008)
            for k in range(4): c.box((x, -.045, .03 + k * .028), (.15, .010, .010), VINYL if k % 2 else 0x4A5A86, .003)
    for k in range(7): c.box((-.18 + k * .06, -.29, .665), (.040, .05, .035), CREAM if k % 2 else 0xE4503E, .012)
    c.P(lambda x, y, z: smax(np.hypot(x, z - 1.06) - .165, np.abs(y + .262) - .010, .008), lambda x, y, z: mix(paint(len(x), 0x231F20), 0x4A4446, .5 * (np.sin(np.hypot(x, z - 1.06) * 260) > .3)), (-.17, .17, -.28, -.25, .89, 1.23), .004); c.P(lambda x, y, z: smax(np.hypot(x, z - 1.06) - .055, np.abs(y + .270) - .010, .006), 0xF0C25A, (-.06, .06, -.285, -.255, 1.0, 1.12), .003); c.ball((0, -.284, 1.06), .012, CHROME); c.line([(.20, -.28, 1.18), (.15, -.292, 1.14), (.09, -.29, 1.09)], .013, CHROME)
    c.ball((0, -.18, 1.49), (.075, .05, .045), CHROME, .02)
    for s in (-1, 1): c.box((s * .325, -.235, .10), (.115, .06, .085), CHROME, .02); c.ball((s * .325, -.25, 1.085), (.062, .045, .035), CHROME, .01)
GMX, GMY = VX - 1.15, .55
@piece('gumball', 1.5, 4200, (GMX, GMY, BASE, 180))
def _(c):
    r_ = shade(VINYL, RED2, 9, .4); c.lathe([(0, 0), (.165, 0), (.15, .03), (.08, .09), (.045, .14), (.045, .54), (.09, .59), (0, .60)], r_, (0, 0, 0), .010); c.torus((0, 0, .035), .160, .014, CHROME); [c.torus((0, 0, z), .054, .013, CHROME) for z in (.15, .53)]
    c.lathe([(0, .59), (.095, .59), (.125, .74), (0, .74)], r_, (0, 0, 0), .010); c.torus((0, 0, .755), .128, .016, CHROME); c.box((0, -.115, .61), (.12, .03, .13), CHROME, .014); c.rod((0, -.13, .685), (0, -.155, .685), .030, CHROME); c.box((0, -.163, .674), (.085, .016, .022), CHROME, .008); c.box((0, -.13, .595), (.06, .05, .045), IRON, .012)
    c.lathe([(0, 1.06), (.085, 1.06), (.05, 1.11), (0, 1.115)], r_, (0, 0, 0), .010); c.ball((0, 0, 1.135), .026, CHROME); rng = np.random.default_rng(3); cols = (0xD8382C, 0x3A7FC4, 0xEFBE3A, 0x4FA75E, 0xF4F0E6, 0xE27AA4)
    for k in range(6):
        for i in range(-4, 5):
            for j in range(-4, 5):
                p = np.array((i * .046 + (k % 2) * .023, j * .046 + (k % 2) * .023, k * .037)); q = np.linalg.norm(p - (0, 0, .125))
                if q < .134 and (q > .088 or k == 5): c.ball((p[0], p[1], .795 + p[2]), .0235, cols[rng.integers(6)], k=.0015)
LAMPS = [(x, 4.6, H - .17, 0) for x in np.linspace(-3.0, 3.6, 5)] + [(b, .9, H - .17, 0) for b in BOOTHS]
@piece('lamp', 1.6, 600, *LAMPS)
def _(c):   # hung short: the room is only 2.4 m
    c.lathe([(0, -.03), (.055, -.03), (.055, .0), (0, .0)], CHROME, (0, 0, 0), .008); c.rod((0, 0, 0), (0, 0, -.13), .012, IRON); c.lathe([(0, -.135), (.045, -.135), (.045, -.10), (0, -.09)], CHROME, (0, 0, 0), .008)
    c.lathe([(0, -.125), (.05, -.13), (.105, -.175), (.17, -.255), (.155, -.255), (.09, -.185), (.04, -.150), (0, -.150)], lambda x, y, z: np.where((np.hypot(x, y) < .17 + (z + .255) * -.90)[:, None], rgb(0xF6E7C8), rgb(VINYL)), (0, 0, 0), .009); c.torus((0, 0, -.262), .168, .013, CREAM)
TX, TY = 5.15, 3.3
TIERS = ((.44, .22, .50), (.36, .52, .46), (.27, .80, .42), (.18, 1.06, .38))
@piece('tree', 2.3, 4200, (TX, TY, BASE, 0))
def _(c):
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .43 - .018 * np.sin(np.arctan2(y, x) * 9), np.abs(z - .025) - .022, .02), 0xB5352B, (-.46, .46, -.46, .46, 0, .06), .004); c.torus((0, 0, .03), .44, .030, 0xF4F1EA); c.rod((0, 0, .02), (0, 0, .35), .055, 0x6E4A2C)
    for i, (r, z0, h) in enumerate(TIERS):
        def d(x, y, z, r=r, z0=z0, h=h, i=i): a = np.arctan2(y, x); q = np.hypot(x, y); t = np.clip((z - z0) / h, 0, 1); R = r * (1 - t) ** .85 * (1 + .09 * np.sin(a * 9 + i * 1.7) * (1 - t)); return smax((q - R) * .75, (z0 - .035 * np.abs(np.sin(a * 4.5 + i * .85)) + .10 * (1 - q / r)) - z, .03) - .006 * noise(x, y, z, 26)
        c.P(d, lambda x, y, z, z0=z0: mix(mix(paint(len(x), 0x34694A), 0x1F4430, ss(noise(x, y, z, 22), -.4, .7)), 0xE8EEF2, .35 * ss(z0 + .05 - z, 0, .06)), (-r * 1.12, r * 1.12, -r * 1.12, r * 1.12, z0 - .05, z0 + h), .02)
    for k in range(34): t = k / 34; r, z = .40 * (1 - t) + .06, .34 + t * .92; a = t * tau * 3.2; c.ball((r * math.cos(a), r * math.sin(a), z), .020, 0xFBF3DE if k % 3 else 0xC8342C)
@piece('gifts', 1.6, 1500, (TX, TY, BASE, 0))
def _(c):
    for x, y, s, a, col, rb in ((-.34, -.36, .20, 12, 0xC8382C, 0xF1D9A0), (-.02, -.50, .17, -20, 0x3A6EA5, 0xF4F1EA), (-.50, -.06, .15, 40, 0xEFE4CC, 0x3E7049)):
        with c.at((x, y, .02), az=a): c.box((0, 0, 0), (s, s, s * .8), col, .014); c.box((0, 0, -.001), (s * .2, s + .012, s * .8 + .008), rb, .006); c.box((0, 0, -.001), (s + .012, s * .2, s * .8 + .008), rb, .006); [c.ball((t * s * .17, 0, s * .8 + .024), (s * .17, .022, .028), rb) for t in (-1, 1)]; c.ball((0, 0, s * .8 + .02), .020, rb)
@piece('board', 2, 1900, (5.2, 1.9, BASE, -90))
def _(c):   # pie of the day
    for s in (1, -1):
        with c.at((0, -s * .15, 0), ax=-s * 9, az=0 if s > 0 else 180):
            c.box((0, 0, 0), (.55, .045, .87), grain(WOOD, 0x6E4A2C, 2, 50, .45), .02); c.box((0, -.016, .12), (.44, .03, .69), 0x2B3130, .012, .004)
            if s > 0: [c.text(t, (0, -.034, z), h, col, th=.009, k=.002) for t, z, h, col in (('PIE OF', .72, .062, 0xF3EAD6), ('THE DAY', .625, .062, 0xF3EAD6), ('CHERRY', .49, .080, 0xE4604E), ('1.75', .24, .075, 0xF0C25A))]; c.ball((-.04, -.036, .355), (.028, .010, .028), 0xE4604E); c.ball((.04, -.036, .345), (.028, .010, .028), 0xE4604E); c.line([(-.04, -.040, .38), (.0, -.040, .43), (.04, -.040, .37)], .006, 0x7FB36A)
RX, RY_ = -4.5, .5
@piece('rack', 2.1, 2200, (RX, RY_, BASE, 0))
def _(c):   # a scarf, a hat and somebody's coat
    wd = grain(0x8A5A38, 0x5A3822, 2, 46, .5); c.lathe([(0, 0), (.17, 0), (.15, .03), (.05, .07), (0, .08)], wd, (0, 0, 0), .010); c.rod((0, 0, .05), (0, 0, 1.70), .028, wd); c.ball((0, 0, 1.73), .042, wd)
    for k in range(4): a = k * pi / 2; c.line([(0, 0, 1.52), (.09 * math.cos(a), .09 * math.sin(a), 1.53), (.15 * math.cos(a), .15 * math.sin(a), 1.62)], .015, wd, .020)
    st = lambda x, y, z: np.where((((z - 1.0) / .09) % 1 < .32)[:, None], rgb(CREAM), rgb(0xC4352C)); c.line([(.125, -.05, 1.08), (.13, -.045, 1.35), (.125, 0, 1.60), (.13, .045, 1.40), (.125, .05, 1.20)], .030, st)
    c.P(lambda x, y, z: smax(np.hypot((x + .0) / 1.15, y + .13) - (.075 + .075 * ss(1.55 - z, 0, .75) + .012 * np.sin(np.arctan2(y + .13, x) * 7) * ss(1.5 - z, 0, .4)), np.abs(z - 1.14) - .42, .05), shade(0xD2963A, 0xA86E24, 7, .5), (-.2, .2, -.30, .05, .7, 1.58), .008); [c.ball((.01, -.285 + .02 * i, 1.0 + i * .13), .014, 0x5A3822) for i in range(3)]
    with c.at((-.13, .06, 1.63), ay=-16): c.lathe([(0, 0), (.13, .004), (.13, .012), (.075, .014), (.068, .10), (0, .105)], 0x5A6470, (0, 0, 0), .007); c.torus((0, 0, .028), .076, .011, VINYL, flat=1.4)
@piece('mat', 2.4, 1200, (VX, .47, BASE + .012, 0))
def _(c): c.box((0, 0, 0), (1.0, .60, .022), 0x3A3634, .009); c.box((0, 0, .006), (.90, .50, .020), shade(0xA02E28, RED2, 20, .6), .008); c.text('WELCOME', (0, 0, .0275), .13, CREAM, th=.006, up=True)
@piece('highchair', 2, 1600, (4.95, .84, BASE, -35))
def _(c):   # new: for the smallest regular
    wd = grain(0xB98450, 0x8A5A38, 2, 46, .45)
    for sx in (-1, 1):
        for sy in (-1, 1): c.rod((sx * .19, sy * .19, .02), (sx * .135, sy * .13, .56), .022, wd)
        c.rod((sx * .178, -.17, .16), (sx * .178, .17, .16), .015, wd); c.rod((sx * .135, .13, .55), (sx * .125, .165, .90), .020, wd); c.rod((sx * .16, .13, .72), (sx * .17, -.17, .72), .018, wd)
    c.rod((-.17, -.17, .20), (.17, -.17, .20), .017, wd); c.box((0, 0, .54), (.31, .31, .04), wd, .018); c.box((0, 0, .575), (.26, .26, .03), VINYL, .014); [c.rod((x, .145, .58), (x, .165, .86), .012, wd) for x in (-.06, 0, .06)]; c.box((0, .168, .84), (.30, .04, .09), wd, .018); c.box((0, -.17, .715), (.40, .22, .025), CREAM, .012); c.torus((0, -.17, .742), .085, .008, VINYL); c.ball((.02, -.17, .745), (.035, .035, .016), 0xEFC157)
STR = .98
STRINGS = [(-4.98, .235, WIN1 + .10, 0), (-4.0, .235, WIN1 + .10, 0)] + [(-1.80 + i * STR, .235, WIN1 + .10, 0) for i in range(7)]
SPT = [(t * STR, 0, -.075 * math.sin(pi * t)) for t in (.125, .375, .625, .875)]
@piece('wire', 1.8, 420, *STRINGS)
def _(c):
    c.line([(0, 0, 0)] + SPT + [(STR, 0, 0)], .0085, 0x2F5A3C, n=3); c.rod((0, 0, 0), (0, -.13, .02), .010, CHROME)
    for p in SPT: c.rod((p[0], 0, p[2]), (p[0], 0, p[2] - .028), .013, 0x2F5A3C)

# ---------------------------------------------------------------- what glows
for k_, h_ in enumerate((0xFF3A2A, 0x3AD05A, 0xFFB43A, 0x3A8AFF)):
    def bulbs(c, k=k_): p = SPT[k]; c.ball((p[0], 0, p[2] - .052), (.022, .022, .032), 0)
    def on_tree(c, k=k_):
        rng = np.random.default_rng(9 + k)
        for i in range(7): r, z0, h = TIERS[i % 4]; t = .22 + .1 * (i // 4); a = rng.uniform(0, tau); R = r * (1 - t) ** .85; c.ball((R * math.cos(a), R * math.sin(a), z0 + t * h), .028, 0)
    glows('XmasBulb%d' % k_, h_, 2.0, 1.5, 60, *STRINGS)(bulbs); glows('XmasBulb%d' % k_, h_, 2.0, 2, 500, (TX, TY, BASE, 0))(on_tree)
@glows('DinerBulb', 0xFFE2B0, 2.2, 1.5, 100, *LAMPS)
def _(c): c.ball((0, 0, -.225), (.050, .050, .055), 0)
@glows('ClockNeonRed', 0xFF3A2A, 2.0, 1.8, 500, (-4.2, WALL, BASE + 2.0, 0))
def _(c): c.torus((0, -.055, 0), .280, .014, 0, axis=1)
@glows('HeatLamp', 0xFF7A3A, 1.6, 2, 200, (GX, BY - .27, H - .60, 0))
def _(c): c.rod((-.8, 0, 0), (.8, 0, 0), .022, 0)
@glows('JukeAmber', 0xFF9A2E, .9, 2.2, 1400, (JX, JY, BASE, 90))
def _(c): c.P(lambda x, y, z: smax(np.hypot(arch(x, z, .325), y + .245) - .040, .18 - z, .02), 0, (-.38, .38, -.30, -.2, .17, 1.46))
@glows('JukeWindow', 0xFFD98A, .8, 2.2, 300, (JX, JY, BASE, 90))
def _(c): c.P(lambda x, y, z: smax(smax(arch(x, z, .23), np.abs(y + .235) - .022, .01), .90 - z, .02), 0, (-.24, .24, -.26, -.2, .89, 1.32))
@glows('TreeStar', 0xFFD24A, 2.5, 1.5, 300, (TX, TY, BASE, 0))
def _(c): P_ = [((.10 if i % 2 == 0 else .045) * math.sin(i * pi / 5), (.10 if i % 2 == 0 else .045) * math.cos(i * pi / 5)) for i in range(10)]; c.slab(P_, .03, 0, (0, 0, 1.47), .010)

# ---------------------------------------------------------------- build
def mesh_of(name, V, Fc):
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], Fc); me.update(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def boxes(name, B):   # (centre x, y, bottom z, size x, y, z)
    V, Fc = [], []
    for x, y, z, a, b, h in B: n = len(V); V += [(x + i * a / 2, y + j * b / 2, z + k * h) for i in (-1, 1) for j in (-1, 1) for k in (0, 1)]; Fc += [tuple(n + i for i in f) for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))]
    return mesh_of(name, V, Fc)
def solids():
    B = [((CX0 + CX1) / 2, 4.6, BASE, CX1 - CX0, .85, CT - BASE), (CX1 + .16, 4.6, BASE, .33, .62, CT - BASE), (.4, BY, BASE, 8.7, .71, .96), (GX, BY - .02, BASE, 1.84, .82, .98), (GX, BY + .02, H - .60, 2.05, .85, .45),
         (JX, JY, BASE, .54, .84, 1.45), (GMX, GMY, BASE, .30, .30, 1.13), (TX, TY, BASE, .70, .70, 1.4), (TX - .3, TY - .3, BASE, .45, .45, .45), (5.2, 1.9, BASE, .42, .55, .87), (RX, RY_, BASE, .26, .30, 1.75), (4.95, .84, BASE, .44, .44, .90), (*PC, 1.32, .60, .79), (CX0 + .45, CY0 + .3, CT, .46, .44, .5)]
    for b in BOOTHS:
        B += [(b, .74, BASE + .70, .68, 1.08, .0825), (b, .9, BASE, .30, .30, .70)]
        for s in (-1, 1): B += [(b + s * .7, .78, BASE, .52, 1.25, .43), (b + s * .925, .78, BASE, .14, 1.25, 1.14)]
    B += [(x, 3.9, BASE, .34, .34, .78) for x in np.linspace(CX0 + .55, CX1 - .35, 10)]
    return boxes('DinerInside-colonly', B)
def glass():
    m = bpy.data.materials.new('ClearGlass'); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(0xCFE3EA), 1); b.inputs['Roughness'].default_value = .05; out = [boxes('case_glass', [(PC[0], PC[1], PC[2] + .06, 1.24, .53, .69)])]
    def bell(at, prof, n=28): V = [(at[0] + r * math.cos(i * tau / n), at[1] + r * math.sin(i * tau / n), at[2] + z) for r, z in prof for i in range(n)]; out.append(mesh_of('bell', V, [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(prof) - 1) for i in range(n)]))
    for x in (2.0, 2.9): bell((x, CY0 + .3, CT + .115), [(.185, 0), (.185, .08)] + [(.185 * math.cos(a), .08 + .135 * math.sin(a)) for a in np.linspace(.2, pi / 2 - .02, 8)])
    bell((GMX, GMY, BASE + .92), [(.158 * math.cos(a), .158 * math.sin(a)) for a in np.linspace(-1.05, 1.05, 14)])
    for o in out: only(o); o.data.materials.append(m); bpy.ops.object.shade_smooth() if o.name.startswith('bell') else None
    return out

def main(key='Diner', solids=solids, glass=glass, views=None):   # build_grocery_inside.py fills PIECES and GLOWS with its own and runs this too
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); only_ = opt('--only'); want = only_.split(',') if only_ else None; prev = opt('--preview'); his, tris, info = [], [], {}
    for n, (f, S, tr, places, vox, hide) in PIECES.items():
        if want and not any(n.startswith(w) for w in want): continue
        c = Big(n, S, vox, tr); f(c); o = sculpt(c); low = o['low'] * S
        if hide: cull(o, lambda q, nn: hide(q[:, 0] * S, q[:, 1] * S, q[:, 2] * S + low, nn))
        his.append(o); tris.append(tr); info[n] = (S, low, places); print('sculpted %-12s %7d faces x%d  %.0fs' % (n, len(o.data.polygons), len(places), time.time() - t0), flush=True)
    glow, mats = [], {}
    for i, (n, h, s, S, tr, places, f) in enumerate(GLOWS):
        if want and 'glow' not in want: continue
        c = Big('glow%d' % i, S, .0032, tr); f(c); o = sculpt(c); only(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tr / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        o.data.color_attributes.remove(o.data.color_attributes['Col']); mats.setdefault(n, None) or mats.update({n: glowmat(n, h, s)}); o.data.materials.append(mats[n]); info[o.name] = (S, o['low'] * S, places); glow.append(o)
    def spread(o, key):   # a copy of the piece in each of its places
        S, low, places = info[key]; out = []
        for p in places:
            k = p[4] if len(p) > 4 else 1; q = o.copy(); bpy.context.collection.objects.link(q); q.location = (p[0], p[1], p[2] + low * k); q.rotation_euler = (0, 0, math.radians(p[3])); q.scale = (S * k,) * 3; out.append(q)
        bpy.data.objects.remove(o); return out
    if prev: return preview([q for o in his for q in spread(o, o.name)], [q for o in glow for q in spread(o, o.name)], prev, views)
    area = sum(sum(p.area for p in o.data.polygons) for o in his); print('to bake: %.1f m2 of clay' % area, flush=True)
    los = bake(his, tris, 4096, key + 'In'); print('baked %.0fs' % (time.time() - t0), flush=True)
    def join(obs, name):
        for o in obs: o.data = o.data.copy()
        only(*obs); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
    out = [join([q for n, o in list(los.items()) for q in spread(o, n)], 'NoCol%sIn' % key), join([q for o in list(glow) for q in spread(o, o.name)], 'NoCol%sInGlow' % key), join(glass(), 'NoCol%sInGlass' % key)]
    only(*out, solids())
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_%s_in.glb' % key.lower()), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('%s INSIDE OK: %s triangles, %.0f s' % (key.upper(), ' + '.join(str(sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in out), time.time() - t0), flush=True)

def preview(his, glow, path, views=None):
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_shadows = False; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for o in glow:
        if 'Col' not in o.data.color_attributes: a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); b = next(n for n in o.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); a.data.foreach_set('color', list(b.inputs['Base Color'].default_value) * len(o.data.vertices))
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 22; cam.data.clip_start = .02
    V = views or {'in': ((.8, 1.2, 2.3), (.4, 5.6, 1.4)), 'left': ((.6, 2.4, 2.3), (-5.6, 2.4, 1.2)), 'right': ((.2, 2.4, 2.3), (5.6, 2.4, 1.2)), 'back': ((.5, 4.0, 2.3), (0, 0, 1.3)), 'behind': ((-4.0, 5.4, 2.4), (3, 5.4, 1.4)),
         'grill': ((-2.0, 5.2, 2.3), (-2.4, 6.6, 1.7)), 'bar': ((.4, 5.1, 2.2), (.6, 6.7, 1.8)), 'case': ((3.0, 5.1, 2.2), (3.4, 6.7, 1.8)), 'top1': ((-2.6, 3.6, 2.2), (-2.8, 4.7, 1.6)), 'top2': ((2.2, 3.5, 2.2), (2.4, 4.7, 1.6)),
         'booth': ((.4, 2.2, 1.9), (-.8, .5, 1.2)), 'booth3': ((2.4, 1.9, 1.9), (3.5, .6, 1.2)), 'juke': ((-3.9, 2.5, 1.7), (-5.6, 2.9, 1.35)), 'door': ((-2.6, 3.0, 2.0), (-3.0, .2, 1.6)), 'corner': ((3.6, 3.0, 2.0), (5.3, 2.2, 1.2)), 'chair': ((4.3, 2.3, 1.8), (4.95, .8, 1.1))}
    for k in opt('--views', ','.join(V)).split(','):
        e, l = V[k]; cam.location = e; cam.rotation_euler = (Vector(l) - Vector(e)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = path + '_' + k + '.png'; bpy.ops.render.render(write_still=True)
if __name__ == '__main__': main()
