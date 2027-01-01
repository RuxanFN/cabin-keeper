"""
The coffee house's inside in clay: the room, the counter and all on it, tables, chairs and what hangs on the walls. The same
layout the plain one had (town_map.py's cafe_bld keeps the glass, the ceiling's collider and the walls); see clay_shop.py.
    blender -b --factory-startup --python blender/build_cafe_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_cafe import *
from build_diner_inside import ROOM as DINER

OAK, OAK2, WALNUT, WALNUT2, PLASTER, TIN = 0x7A4E30, 0x55331E, 0x8A5A38, 0x5E3A22, 0xEFDDAA, 0xF1E6CC
COPPER, COPPER2, CRUST, CRUST2, PAPER, INK = 0xA8542C, 0x7E3A1C, 0xDDA458, 0xB4763A, 0xF0E9D8, 0x3A3632
IX, Y0, Y1, CH = X2 - T, T, D - T, FL + 3.0
CX0, CX1, CY0, CY1, CT = -2.7, 2.3, 4.9, 5.5, FL + 1.07      # the counter and its top's surface
BY, BT = Y1 - .17, FL + .94                                  # the back bar's middle and its top
SH1, SH2 = FL + 1.4175, FL + 1.8175                          # the two shelves' tops
TABLES = ((-2.55, 1.9), (-2.55, 3.6), (.85, 2.6), (2.55, 2.6), (1.65, 3.95))
CHAIRS = ((-2.55, 1.3, 180), (-2.55, 2.5, 0), (-2.55, 3.0, 180), (-2.55, 4.2, 0), (.25, 2.6, 90), (1.45, 2.6, -90), (1.95, 2.6, 90), (1.05, 3.95, 90), (2.25, 3.95, -90))
STOOLS, PENDANTS = (.45, 1.45, 2.45), ((-2.55, 1.9), (-2.55, 3.6), (1.2, 2.5), (-1.0, 4.55), (1.2, 4.55))
JARS = [x for x in np.arange(-IX + .4, IX - .3, .3)]
ROOM = Shop('CafeIn'); piece, glows = ROOM.piece, ROOM.glows

# ---------------------------------------------------------------- the room
def inn(x, y): return np.minimum(IX - np.abs(x), np.minimum(y - Y0, Y1 - y))         # how far in from the walls
def side(x, y): return np.where(IX - np.abs(x) < np.minimum(y - Y0, Y1 - y), y, x)   # metres along the nearest wall
def openings(x, y, z, m=0):   # + inside a door or window
    return np.minimum(np.maximum.reduce([np.minimum(np.minimum(x - a + m, b + m - x), np.minimum(z - z0 + m, z1 + m - z)) for a, b, z0, z1 in (LW, RW, (DR[0], DR[1], FL - .3, TRAN[3]))]), 1 - y)
ALL = (-IX - .05, IX + .05, Y0 - .05, Y1 + .05)
unseen = lambda x, y, z, n: inn(x, y) < .004
@piece('wains', 6, 8000, (0, 0, 0, 0), vox=.0025, hide=unseen)
def _(c):   # oak panels to the chair rail
    PW = .62; ends = lambda x, y: np.where(IX - np.abs(x) < np.minimum(y - Y0, Y1 - y), (y - Y0) / (Y1 - Y0) * 12, (x + IX) / (2 * IX) * 11)
    o = grain(OAK, OAK2, 2, 34, .35)
    c.P(lambda x, y, z: smax(smax(np.abs(inn(x, y) - .01) - .016, np.maximum(FL - z, z - FL - .9), .01), openings(x, y, z), .01), OAK2, (*ALL, FL, FL + .9), .006)
    def panel(x, y, z): u = np.abs(ends(x, y) % 1 - .5) * PW - (PW / 2 - .085); v = np.abs(z - FL - .50) - .24; return smax(smax(np.hypot(np.maximum(u, 0), np.maximum(v, 0)) + np.minimum(np.maximum(u, v), 0) - .03, np.abs(inn(x, y) - .02) - .035, .03), openings(x, y, z, .06), .02)
    c.P(panel, o, (*ALL, FL + .2, FL + .8), .008)
    for z, h, t in ((FL + .07, .075, .035), (FL + .905, .035, .055)): c.P(lambda x, y, zz, z=z, h=h, t=t: smax(smax(inn(x, y) - t, np.abs(zz - z) - h, .025), openings(x, y, zz, .02), .02), o, (*ALL, z - h - .03, z + h + .03), .008)
@piece('plaster', 7, 7000, (0, 0, 0, 0), vox=.0026, hide=unseen)
def _(c):
    c.P(lambda x, y, z: smax(smax(np.abs(inn(x, y) - .0) - .018 - .006 * noise(x, y, z, 5), np.maximum(FL + .88 - z, z - CH), .01), openings(x, y, z), .01), shade(PLASTER, 0xDEC68A, 2.4, .55), (*ALL, FL + .88, CH), .006)
    for z, h, t, col in ((CH - .10, .06, .11, TIN), (CH - .20, .035, .06, TIN), (CH - .50, .034, .045, SLATE)): c.P(lambda x, y, zz, z=z, h=h, t=t: smax(inn(x, y) - t, np.abs(zz - z) - h, .03), col, (*ALL, z - h - .03, z + h + .03), .01)
@piece('ceiling', 9, 4600, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: n[:, 2] > .4)
def _(c):   # pressed tin
    def d(x, y, z):
        u, v = np.abs((x / .74 + .5) % 1 - .5), np.abs(((y - .5) / .74) % 1 - .5); b = np.maximum(ss(u, .43, .48), ss(v, .43, .48)); r = np.hypot(u, v); rose = .7 * bump(r, .20, .04) + .8 * bump(r, 0, .07)
        return smax(smax(.04 - inn(x, y), (CH - .05 - .03 * np.maximum(b, rose)) - z, .02), z - (CH - .012), .01)
    c.P(d, shade(TIN, 0xDDCBA2, 2, .5), (*ALL, CH - .10, CH), .01)
@piece('casings', 5, 2200, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y < Y0 - .005)
def _(c):   # cream boards round the windows and the door
    y = Y0 + .025
    for a, b, z0, z1 in (LW, RW, (DR[0], DR[1], FL, TRAN[3])):
        m, w = (a + b) / 2, b - a
        for x in (a - .045, b + .045): c.box((x, y, z0 + (.0 if z0 == FL else -.02)), (.105, .09, z1 - z0 + .04), CREAM, .03)
        c.box((m, y, z1 - .01), (w + .22, .11, .13), CREAM, .035)
    c.box(((LW[0] + LW[1]) / 2, Y0 + .06, LW[2] - .055), (LW[1] - LW[0] + .24, .18, .06), CREAM, .025)
PLANK = (Y1 - Y0) / 4; ROWS = 34; PW_ = 2 * IX / ROWS
def planks():
    rng = np.random.default_rng(6); out = {(k, i): [] for k in 'fh' for i in range(3)}
    for r in range(ROWS):
        x, y = -IX + (r + .5) * PW_, Y0
        for k in ('ffff', 'hfffh', 'fhffh')[r % 3]: L_ = PLANK if k == 'f' else PLANK / 2; out[k, int(rng.integers(3))].append((x, y + L_ / 2, FL - .012, 180 * int(rng.integers(2)))); y += L_
    return out
for (k_, i_), pl_ in planks().items():
    def _(c, L_=PLANK if k_ == 'f' else PLANK / 2, h=(0x7C5334, 0x6E472B, 0x875C3B)[i_], e=i_ * 3.7):
        g = grain(h, 0x4A2E1B, 1, 60, .30); c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (PW_ / 2 - .003, L_ / 2 - .003, .014), .010) + .0014 * noise(x + e, y, z, 13), lambda x, y, z: g(x + e, y + e, z), (-PW_ / 2, PW_ / 2, -L_ / 2, L_ / 2, -.017, .017))
    piece('plank_%s%d' % (k_, i_), 2.6, 60, *pl_, hide=lambda x, y, z, n: n[:, 2] < .1)(_)
@piece('under', 9, 40, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < .5)
def _(c): c.box((0, D / 2, FL - .075), (2 * IX + .06, Y1 - Y0 + .06, .053), 0x2E1C12, .01)     # what shows between the planks
@piece('rug', 2.4, 1300, (DX, 1.02, FL, 0))
def _(c):   # new: a braided rug inside the door
    def col(x, y, z): r = np.hypot(x / 1.3, y); i = np.floor(r / .058).astype(int) % 4; return mix(np.array([rgb(q) for q in (SLATE, CREAM, RUST, 0xC9A052)])[i], INK, .25 * ss(np.sin(np.arctan2(y, x / 1.3) * 46 * (.3 + r)), .2, .9))
    c.P(lambda x, y, z: smax(np.hypot(x / 1.3, y) - .50, np.abs(z - .008) - .012 - .006 * np.abs(np.sin(np.hypot(x / 1.3, y) / .058 * pi)), .01), col, (-.68, .68, -.52, .52, -.01, .03))

# ---------------------------------------------------------------- the counter and the back bar
def cupboards(c, x0, x1, n, y, z0, h, face, t=.05):   # raised doors in a row
    w = (x1 - x0) / n; g = grain(WALNUT, OAK, 2, 40, .4)
    for i in range(n):
        x = x0 + (i + .5) * w; c.box((x, y, z0), (w - .05, t, h), g, .02, .008); c.box((x, y + face * .018, z0 + .075), (w - .20, t, h - .15), g, .022, .006); yield x, w
@piece('counter', 5, 7000, (0, 0, 0, 0), vox=.0025)
def _(c):
    m, w, ym = (CX0 + CX1) / 2, CX1 - CX0, (CY0 + CY1) / 2; o = grain(OAK, OAK2, 0, 34, .35)
    c.box((m, ym, FL), (w, CY1 - CY0, CT - FL - .04), o, .04); c.box((m, ym, FL), (w + .05, CY1 - CY0 + .05, .13), OAK2, .03)
    c.box((m, ym, CT - .14), (w + .06, CY1 - CY0 + .06, .06), o, .028); c.box((m, ym, CT - .065), (w + .14, CY1 - CY0 + .14, .065), grain(0xA06A40, WALNUT2, 0, 40, .32), .03)
    for x, _w in cupboards(c, CX0 + .06, CX1 - .06, 8, CY0 - .002, FL + .18, .72, -1): c.ball((x, CY0 - .055, FL + .54), (.028, .012, .028), BRASS, .008)
    for x, _w in cupboards(c, CX0 + .06, CX1 - .06, 7, CY1 + .002, FL + .18, .72, 1): c.ball((x + .24, CY1 + .055, FL + .72), .024, BRASS)
    c.rod((CX0 + .1, CY0 - .18, FL + .22), (CX1 - .1, CY0 - .18, FL + .22), .030, BRASS)
    for x in np.linspace(CX0 + .2, CX1 - .2, 5): c.rod((x, CY0 - .18, FL + .22), (x, CY0 + .02, FL + .22), .022, BRASS); c.ball((x, CY0 - .18, FL + .22), .043, BRASS)
@piece('backbar', 5.5, 6500, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: (y > Y1 - .02) | (n[:, 2] < -.6) & (z < FL + .1))
def _(c):
    w = 2 * IX - .2; o = grain(OAK, OAK2, 0, 34, .35); c.box((0, BY, FL), (w, .33, .88), o, .03); c.box((0, BY - .01, FL + .875), (w + .06, .39, .065), grain(0xA06A40, WALNUT2, 0, 40, .32), .03)
    for i, (x, _w) in enumerate(cupboards(c, -w / 2 + .04, w / 2 - .04, 10, BY - .165, FL + .14, .68, -1)): c.ball((x + (.2 if i % 2 else -.2), BY - .215, FL + .56), .024, BRASS)
    for z in (SH1, SH2):
        c.box((0, Y1 - .125, z - .042), (2 * IX - .3, .25, .042), o, .018)
        for x in np.linspace(-IX + .3, IX - .3, 6): c.line([(x, Y1 - .02, z - .17), (x, Y1 - .07, z - .10), (x, Y1 - .20, z - .05)], .017, IRON); c.rod((x, Y1 - .02, z - .19), (x, Y1 - .02, z - .05), .017, IRON)
@piece('menu', 1.9, 6500, (0, Y1 - .035, FL + 2.45, 0), hide=lambda x, y, z, n: y > .02)
def _(c):
    w = grain(WALNUT, OAK2, 0, 30, .5); c.box((0, 0, -.43), (2.62, .035, .86), lambda x, y, z: mix(paint(len(x), 0x303634), 0x47504C, .5 * ss(noise(x, y, z, 8), -.1, 1)), .01)
    for z in (-.42, .42): c.box((0, -.01, z - .035), (2.74, .065, .07), w, .02)
    for x in (-1.33, 1.33): c.box((x, -.01, -.45), (.07, .065, .90), w, .02)
    c.text('TODAY', (0, -.018, .29), .105, 0xF0C66E, .008)
    for g in (-1, 1): c.line([(g * .30, -.018, .285), (g * .42, -.018, .31), (g * .54, -.018, .28), (g * .66, -.018, .30)], .008, CREAM)
    for k, (a, b) in enumerate((('COFFEE', '1.50'), ('CAPPUCCINO', '2.75'), ('LATTE', '2.75'), ('MOCHA', '3.00'))):
        z = .135 - k * .135; f = word(a, .070 / 1.9, os.path.join(HERE, 'fonts', FONTS['round'])); c.text(a, (-.82 + f.w * 1.9 / 2, -.018, z), .070, CREAM, .007); c.text(b, (.70, -.018, z), .070, CREAM, .007)
        for x in np.arange(-.82 + f.w * 1.9 + .06, .56, .055): c.ball((x, -.018, z - .025), .0075, 0xC9C2B0, .001)
    c.cup((-1.08, -.012, -.16), .085, .12, CREAM, .012, .06); c.line([(-1.005, -.018, -.06), (-.95, -.018, -.07), (-.96, -.018, -.12), (-1.02, -.018, -.13)], .010, CREAM)
    for x in (-1.12, -1.07): c.line([(x, -.018, .0), (x + .02, -.018, .04), (x - .01, -.018, .08), (x + .01, -.018, .12)], .008, 0xF0C66E)
    for x, z, a in ((1.05, .10, 30), (1.14, -.05, -40), (1.02, -.20, 10)):
        with c.at((x, -.015, z), ay=a): c.ball((0, 0, 0), (.060, .014, .042), 0xA8744A); c.rod((-.05, -.013, 0), (.05, -.013, 0), .005, 0x303634)
def mug(c, col, band=None, fill=None, h=.10, r=.043):
    c.cup((0, 0, 0), r, h, col, .009, r * .86, fill=fill, level=.86); c.torus((r + .014, 0, h * .52), .026, .0085, col, axis=1)
    if band: c.torus((0, 0, h * .66), r - .001, .0045, band, flat=1.6)
SHELF = [(x, Y1 - .13, SH1, -90 + 7 * math.sin(i * 5.1)) for i, x in enumerate(np.arange(-IX + .35, IX - .3, .16)) if abs(x) >= .15]
for i_, (a_, b_) in enumerate(((CREAM, None), (SLATE, CREAM), (RUST, CREAM), (0xD9B45C, None))):
    piece('mug%d' % i_, 1, 190, *SHELF[i_::4])(lambda c, a=a_, b=b_: mug(c, a, b))
@piece('jar', 1, 150, *[(x, Y1 - .14, SH2, 0) for x in JARS])
def _(c):
    c.lathe([(0, .004), (.054, .004), (.054, .15), (0, .16)], lambda x, y, z: mix(paint(len(x), COCOA), 0x2E1A10, ss(noise(x, y, z, 190), -.1, .3)), r=.006); c.lathe([(0, .215), (.052, .215), (.055, .25), (0, .25)], 0xC09A68, r=.006); c.ball((0, 0, .262), .014, 0xC09A68)

# ---------------------------------------------------------------- on the counter
@piece('espresso', 1.5, 5200, (1.25, 5.22, CT, 0))
def _(c):   # copper and brass, an eagle on top
    cu, br = shade(COPPER, COPPER2, 12, .5), shade(0xBE8A38, 0x8E6226, 14, .4)
    c.box((0, 0, .02), (.62, .46, .13), cu, .04); c.box((0, 0, .125), (.56, .42, .03), br, .012); c.box((0, -.27, .07), (.50, .20, .045), br, .018)
    for i in range(8): c.rod((-.21 + i * .06, -.345, .118), (-.21 + i * .06, -.20, .118), .008, IRON)
    for x in (-.26, .26):
        for y in (-.18, .18): c.ball((x, y, .015), .030, BRASS)
    c.lathe([(0, .14), (.205, .14), (.212, .45), (.205, .77), (0, .77)], cu, r=.008)
    for z in (.18, .46, .76): c.torus((0, 0, z), .212, .020, BRASS)
    c.lathe([(0, .77), (.20, .77), (.185, .85), (.12, .93), (.06, .96), (0, .96)], br, r=.012, ribs=12, rib=.008); c.ball((0, 0, 1.0), .055, BRASS); c.rod((0, 0, 1.04), (0, 0, 1.10), .014, BRASS)
    c.ball((0, 0, 1.15), (.034, .032, .058), BRASS); c.ball((0, -.008, 1.218), .024, BRASS, .01); c.rod((0, -.028, 1.216), (0, -.044, 1.206), .009, RUST, .004)
    for g in (-1, 1): c.slab([(g * x, z) for x, z in ((.0, .0), (.05, .055), (.125, .095), (.150, .080), (.122, .058), (.138, .036), (.102, .030), (.108, .006), (.066, .004), (.02, -.03))], .026, BRASS, (0, .008, 1.145), .006, .01)
    for x in (-.13, .13):   # two groups, their portafilters and levers
        c.rod((x, -.17, .37), (x, -.25, .37), .038, BRASS); c.cyl((x, -.25, .275), .058, .10, br, .012); c.cyl((x, -.25, .235), .050, .045, BRASS, .010); c.rod((x, -.29, .255), (x, -.45, .235), .019, OAK2, .023); c.rod((x, -.25, .235), (x, -.25, .205), .014, BRASS)
        c.rod((x, -.25, .37), (x, -.20, .60), .013, BRASS); c.ball((x, -.195, .62), .030, OAK2)
    c.torus((0, -.215, .62), .060, .014, BRASS, axis=1); c.P(lambda x, y, z: smax(np.hypot(x, z - .62) - .056, np.abs(y + .212) - .012, .004), PAPER, (-.06, .06, -.226, -.198, .56, .68)); c.rod((0, -.228, .62), (.028, -.228, .648), .005, RUST)
    c.line([(.21, -.08, .45), (.29, -.14, .44), (.30, -.19, .32), (.28, -.21, .19)], .011, BRASS); c.ball((.225, -.08, .47), .025, OAK2)
@piece('grinder', 1.2, 900, (.55, 5.22, CT, 0))
def _(c):
    c.box((0, 0, 0), (.17, .22, .035), IRON, .014); c.box((0, .02, .03), (.15, .17, .26), shade(0xA5402C, 0x7E2E20, 14, .5), .035); c.box((0, -.075, .155), (.07, .09, .06), IRON, .016); c.rod((0, -.09, .155), (0, -.09, .12), .020, IRON, .014)
    c.cup((0, -.085, .035), .040, .05, BRASS, .007); c.cyl((0, .01, .285), .055, .03, BRASS, .008); c.lathe([(0, .315), (.05, .315), (.085, .42), (0, .44)], lambda x, y, z: mix(paint(len(x), COCOA), 0x2E1A10, ss(noise(x, y, z, 170), -.1, .3)), (0, .01, 0), .003)
    c.cyl((0, .01, .515), .098, .022, IRON, .008); c.ball((0, .01, .545), .016, BRASS); c.box((0, -.062, .235), (.115, .014, .044), CREAM, .006); c.text('MILL', (0, -.071, .257), .027, RUST2, .006)
PC = (-1.15, 5.22, CT)
@piece('case', 2, 2400, (*PC, 0))
def _(c):   # the pastry case: its glass is in glass()
    o = grain(WALNUT, OAK2, 0, 30, .5); c.box((0, 0, 0), (1.22, .48, .10), o, .025); c.box((0, 0, .09), (1.10, .38, .015), CREAM, .006); c.box((0, 0, .475), (1.20, .46, .04), o, .018)
    for x in (-.575, .575):
        for y in (-.205, .205): c.rod((x, y, .09), (x, y, .49), .014, BRASS)
    c.box((0, .05, .275), (1.14, .24, .018), CREAM, .007)
    for x in (-.55, .55): c.rod((x, -.06, .28), (x, .16, .28), .010, BRASS)
    for x in np.linspace(-.52, .52, 14): c.ball((x, -.075, .272), (.042, .010, .022), CREAM, .004)
    c.box((0, -.245, .012), (.56, .024, .082), CREAM, .010); c.text('FRESH TODAY', (0, -.259, .053), .040, RUST2, .008)
@piece('croissant', 1, 420, *[(PC[0] - .45 + i * .225, PC[1] - .07, CT + .104, (-14, 9, -5, 16, -10)[i]) for i in range(5)])
def _(c):
    for i in range(7):
        t = (i - 3) / 3; a = t * 1.05; r = .044 - .024 * abs(t) ** 1.3; c.ball((.085 * math.sin(a) * 1.15, .055 * (1 - math.cos(a)) * 1.4 - .02, r * .85), (r * .62, r * 1.05, r), shade(CRUST, CRUST2, 60, .8), .006)
@piece('muffin', 1, 260, *[(PC[0] - .45 + i * .225, PC[1] + .06, CT + .293, i * 70) for i in range(5)])
def _(c):
    c.lathe([(0, 0), (.030, 0), (.042, .045), (0, .045)], 0xE9DDC4, r=.003, ribs=14, rib=.004); c.ball((0, 0, .056), (.050, .050, .032), shade(0xC98A4A, 0x9A5E2C, 60, .7), .004)
    for a in range(5): c.ball((.026 * math.cos(a * 1.9 + .3), .030 * math.sin(a * 1.9 + .3), .080), .0085, 0x3A3F72)
piece('register', 1.7, 2200, (-2.35, 5.22, CT, 180))(DINER.pieces['register'][0])
@piece('countermug', 1, 200, *[(-.2 + k * .14, 5.12, CT, -60 + 40 * k) for k in range(3)])
def _(c): mug(c, CREAM, RUST, h=.09, r=.044)
@piece('tips', .9, 420, (-2.0, 5.10, CT, 10))
def _(c):
    for i in range(14): a = i * 2.4; r = .036 * math.sqrt((i % 7) / 7); c.cyl((r * math.cos(a), r * math.sin(a), .006 + .0065 * (i % 5)), .015, .006, (BRASS, 0xB9BEC4, COPPER)[i % 3], .002)
    with c.at((.005, 0, .04), ay=24): c.box((0, 0, 0), (.055, .006, .10), 0x7F9C78, .002)
    c.box((0, -.069, .030), (.105, .010, .056), CREAM, .004); c.text('TIPS', (0, -.075, .058), .024, RUST2, .005)

# ---------------------------------------------------------------- on the back bar (new, but for the shelves)
@piece('brewer', 1.4, 1500, (-1.55, BY, BT, 0))
def _(c):   # the drip machine and its pot
    c.box((0, 0, 0), (.30, .30, .045), IRON, .018); c.box((0, .09, .03), (.28, .11, .42), 0xA9B4BC, .03); c.box((0, -.01, .33), (.30, .29, .13), 0xA9B4BC, .03); c.cyl((0, -.04, .28), .07, .06, IRON, .01, r1=.085)
    c.lathe([(0, .045), (.085, .045), (.10, .10), (.075, .19), (.055, .21), (0, .21)], shade(0x4A2A18, 0x2E1A10, 20, .5), (0, -.05, 0), .008); c.torus((0, -.05, .205), .060, .011, IRON); c.line([(.06, -.09, .20), (.13, -.15, .18), (.12, -.14, .08), (.08, -.10, .07)], .014, IRON)
    c.ball((.09, -.150, .40), .016, 0xE0402E); c.box((-.05, -.150, .385), (.10, .015, .03), CREAM, .005)
@piece('syrups', 1.2, 1700, (-.72, BY + .02, BT, 0))
def _(c):
    for i, h in enumerate((0xC98A3E, 0x8E2F2A, 0x6B8E5A, 0x5A3822, 0xE0B45C)):
        x = (i - 2) * .115; c.lathe([(0, 0), (.040, 0), (.042, .15), (.018, .20), (.018, .235), (0, .235)], h, (x, 0, 0), .005); c.cyl((x, 0, .235), .020, .025, IRON, .004); c.rod((x, 0, .26), (x, 0, .30), .007, 0xB9BEC4); c.line([(x, 0, .30), (x, -.03, .305), (x, -.055, .29)], .008, 0xB9BEC4); c.box((x, -.038, .055), (.056, .014, .065), CREAM, .005)
@piece('canisters', 1.15, 2000, (.62, BY + .01, BT, 0))
def _(c):
    for x, r, h, t in ((-.27, .105, .27, 'TEA'), (0, .115, .32, 'COCOA'), (.28, .10, .23, 'SUGAR')):
        c.cyl((x, 0, 0), r, h, stony(SLATE, SLATE2, 12), .016); c.cyl((x, 0, h - .01), r + .008, .045, CREAM, .014); c.ball((x, 0, h + .05), .022, BRASS); c.P(lambda X, y, z, x=x, r=r, h=h: np.maximum(np.abs(np.hypot(X - x, y) - r) - .005, np.maximum(np.abs(X - x) - .066, np.maximum(np.abs(z - h * .45) - .028, y))), CREAM, (x - .07, x + .07, -r - .008, 0, h * .45 - .03, h * .45 + .03)); c.text(t, (x, -r - .001, h * .45), .021, SLATE2, .009)
@piece('plates', 1.2, 900, (-2.35, BY, BT, 0))
def _(c):
    for i in range(7): c.lathe([(0, 0), (.055, 0), (.10, .016), (.10, .019), (.05, .008), (0, .008)], (CREAM, SLATE)[i % 3 == 1], (.004 * math.sin(i * 2), .004 * math.cos(i * 3), .013 * i), .004)
    for x, n in ((.24, 3), (-.23, 2)):
        for i in range(n): c.cup((x, 0, i * .042), .058, .06, (CREAM, RUST, CREAM)[i], .008, .036)
@piece('radio', 1.3, 1100, (1.62, BY + .01, BT, 0))
def _(c):
    o = grain(WALNUT, OAK2, 0, 50, .5); c.box((0, 0, .015), (.40, .19, .25), o, .055); c.box((-.075, -.092, .055), (.20, .02, .17), CREAM, .02)
    for i in range(5): c.rod((-.155, -.104, .08 + i * .03), (.005, -.104, .08 + i * .03), .007, RUST2)
    c.cyl((0, 0, 0), .05, .02, IRON); c.torus((.115, -.094, .18), .038, .008, BRASS, axis=1); c.ball((.115, -.094, .18), (.034, .010, .034), 0xF6DFA0); c.rod((.115, -.104, .18), (.133, -.104, .20), .003, RUST)
    for x in (.09, .145): c.ball((x, -.098, .085), .018, BRASS)
    c.rod((.15, .05, .26), (.22, .06, .46), .005, 0xB9BEC4)
@piece('cloths', 1.4, 700, (2.55, BY - .02, BT, 0))
def _(c):   # folded tea towels, and one hung over the edge
    for i, (a, b) in enumerate(((SLATE, CREAM), (CREAM, RUST), (0xD9B45C, CREAM))): c.box((-.05, .02, i * .035), (.26 - .01 * i, .19, .038), stripes(a, b, .06, 0, .72), .016)
    c.box((.27, -.185, -.27), (.17, .018, .30), check(CREAM, SLATE, .05, (0, 2)), .008, sag=.004); c.box((.27, -.10, -.002), (.17, .19, .018), check(CREAM, SLATE, .05), .008)

# ---------------------------------------------------------------- tables, chairs, the window bar
@piece('table', 2.2, 1300, *[(x, y, FL, 0) for x, y in TABLES])
def _(c):
    c.box((0, 0, .715), (.68, .68, .045), grain(0x9A6640, WALNUT2, 0, 60, .32), .02); c.box((0, 0, .685), (.60, .60, .04), OAK2, .015)
    c.lathe([(0, .05), (.055, .05), (.032, .13), (.030, .32), (.050, .36), (.030, .40), (.030, .60), (.075, .68), (0, .70)], IRON, r=.008)
    for a in range(4): t = a * pi / 2 + pi / 4; p = lambda r, z: (r * math.cos(t), r * math.sin(t), z); c.line([p(.03, .16), p(.12, .11), p(.22, .035)], .026, IRON, .020); c.ball(p(.235, .022), (.034, .034, .022), IRON)
@piece('chair', 2, 1500, *[(x, y, FL, a) for x, y, a in CHAIRS])
def _(c):   # bentwood: the sitter looks to -Y
    b = shade(0x8E5A34, OAK2, 16, .5); r = .017
    c.cyl((0, 0, .415), .205, .045, b, .016); c.cyl((0, -.005, .450), .172, .032, check(SLATE, CREAM, .075), .015)
    for x, y in ((-.13, -.13), (.13, -.13)): c.line([(x, y, .43), (x * 1.08, y * 1.1, .22), (x * 1.25, y * 1.25, .0)], .019, b, .015)
    c.torus((0, 0, .20), .150, .012, b)
    L = [(-.17, .20, 0), (-.145, .155, .25), (-.150, .155, .47), (-.165, .195, .70), (-.10, .225, .86), (0, .232, .90), (.10, .225, .86), (.165, .195, .70), (.150, .155, .47), (.145, .155, .25), (.17, .20, 0)]; c.line(L, r, b)
    c.line([(-.085, .150, .45), (-.095, .180, .62), (-.05, .210, .74), (0, .216, .765), (.05, .210, .74), (.095, .180, .62), (.085, .150, .45)], .013, b)
@piece('stool', 1.8, 900, *[(x, .72, FL, 20 * i) for i, x in enumerate(STOOLS)])
def _(c):
    c.lathe([(0, 0), (.18, 0), (.165, .02), (.05, .055), (.028, .12), (.026, .68), (.09, .715), (0, .73)], IRON, r=.008); c.torus((0, 0, .30), .135, .014, IRON)
    for a in range(3): t = a * tau / 3; c.rod((0, 0, .30), (.135 * math.cos(t), .135 * math.sin(t), .30), .010, IRON)
    c.lathe([(0, .725), (.165, .725), (.17, .762), (.12, .770), (0, .764)], grain(0x9A6640, WALNUT2, 0, 40, .5), r=.014)
@piece('windowbar', 3.4, 1500, ((RW[0] + RW[1]) / 2, Y0, FL + 1.025, 0))
def _(c):
    w = RW[1] - RW[0] + .1; c.box((0, .185, -.055), (w, .35, .055), grain(0x9A6640, WALNUT2, 0, 50, .32), .024)
    for x in (-w / 2 + .2, 0, w / 2 - .2): c.rod((x, .04, -.07), (x, .30, -.07), .018, IRON); c.rod((x, .05, -.05), (x, .05, -.30), .018, IRON); c.line([(x, .05, -.28), (x, .13, -.20), (x, .27, -.08)], .015, IRON)
@piece('coffee', 1, 330, (-2.4, 1.7, FL + .76, 30), (-2.7, 3.8, FL + .76, 200), (.7, 2.45, FL + .76, 150), (1.0, 2.75, FL + .76, 10), (1.8, 4.1, FL + .76, 60), (1.45, Y0 + .2, FL + 1.025, 100))
def _(c):
    c.lathe([(0, 0), (.040, 0), (.070, .010), (.070, .014), (.035, .007), (0, .007)], RUST, r=.003)
    with c.at((0, 0, .008)): mug(c, CREAM, None, COCOA, .080, .042)
    c.rod((-.02, -.060, .015), (.045, -.045, .016), .0035, 0xB9BEC4); c.ball((-.030, -.062, .016), (.011, .008, .004), 0xB9BEC4)
@piece('news', 1.2, 700, (-2.6, 2.05, FL + .761, 17), (2.5, 2.5, FL + .761, -11), (.95, Y0 + .2, FL + 1.026, 6))
def _(c):
    for i, (dx, a) in enumerate(((0, 0), (.004, 1.5))):
        with c.at((dx, 0, i * .007), az=a): c.box((0, 0, 0), (.37, .27, .009), PAPER, .0035)
    c.text('THE FALLS', (0, .098, .015), .026, INK, .0025, 'slab', up=True); c.box((0, .072, .0135), (.33, .004, .004), INK, .001); c.box((-.085, -.02, .0135), (.15, .11, .003), 0x8FA6B4, .001)
    for i in range(6): c.box((.09, .045 - i * .027, .0135), (.14 - .03 * (i % 3 == 2), .007, .003), 0x8C867C, .001)
    for i in range(2): c.box((-.085, -.09 - i * .02, .0135), (.15, .006, .003), 0x8C867C, .001)
@piece('sugar', 1, 420, (-2.77, 1.74, FL + .76, 0), (-2.76, 3.40, FL + .76, 60), (.62, 2.82, FL + .76, 200), (2.78, 2.80, FL + .76, 120))
def _(c):   # new: sugar lumps and a sprig
    c.cup((0, 0, 0), .040, .045, SLATE, .007, .030)
    for x, y, z, a in ((-.010, .008, .026, 20), (.014, -.006, .028, 50), (-.004, -.016, .036, 5), (.004, .012, .046, 35)):
        with c.at((x, y, z), az=a, ax=a / 3): c.box((0, 0, 0), (.019, .019, .019), 0xFBF7EE, .004)
    c.lathe([(0, 0), (.018, 0), (.022, .03), (.010, .055), (.012, .07), (0, .06)], CREAM, (.075, .02, 0), .003); c.line([(.075, .02, .05), (.078, .02, .10), (.085, .015, .14)], .0035, GREEN)
    for i in range(5): a = i * 2.2; c.ball((.082 + .016 * math.cos(a), .017 + .016 * math.sin(a), .115 + .012 * (i % 3)), (.012, .012, .008), (GREEN, 0x5E8A5E)[i % 2], .002)
    for x, y, z in ((.088, .012, .15), (.074, .024, .142)): c.ball((x, y, z), .010, 0xC2362C)

# ---------------------------------------------------------------- lamps, walls, corners
@piece('pendant', 1.6, 420, *[(x, y, CH, 0) for x, y in PENDANTS])
def _(c):
    c.lathe([(0, -.09), (.05, -.09), (.075, -.045), (0, -.03)], BRASS, r=.008); c.rod((0, 0, -.06), (0, 0, -.60), .011, IRON); c.lathe([(0, -.655), (.075, -.655), (.055, -.605), (.022, -.58), (0, -.575)], BRASS, r=.008)
@glows('CafeGlobe', 0xFFE9C4, 1.5, 1.4, 260, *[(x, y, CH, 0) for x, y in PENDANTS])
def _(c): c.ball((0, 0, -.79), (.150, .150, .145), 0)
def picture(c, w, h, f):   # the frame stands on the wall, its middle on the origin
    g = grain(WALNUT, OAK2, 2, 60, .5); c.box((0, .0, -h / 2), (w, .03, h), PAPER, .004)
    for s in (-1, 1): c.box((s * w / 2, -.008, -h / 2 - .025), (.05, .06, h + .05), g, .016); c.box((0, -.008, s * h / 2 - .025), (w + .05, .06, .05), g, .016)
    f(c)
@piece('pic_hills', 1.5, 1500, (-IX + .035, 1.6, FL + 1.85, 90), hide=lambda x, y, z, n: y > .012)
def _(c):   # the falls under the mountains
    def f(c):
        c.box((0, -.010, -.25), (.70, .02, .50), lambda x, y, z: mix(paint(len(x), 0xF2C98E), 0x7FA3B8, ss(z, -.1, .2)), .004); c.ball((.19, -.022, .11), (.042, .012, .042), 0xF6E2A6)
        for P, h, y in (([(-.35, -.06), (-.18, .16), (-.06, .02), (.06, .19), (.22, .0), (.35, .09), (.35, -.10), (-.35, -.10)], 0x7D8FA6, -.022), ([(-.35, -.03), (-.2, .02), (-.02, -.06), (.2, .0), (.35, -.05), (.35, -.25), (-.35, -.25)], 0x5E8468, -.030)): c.slab(P, .018, h, (0, y, 0), .004)
        for P in ([(-.218, .11), (-.18, .16), (-.147, .115), (-.18, .125)], [(.02, .14), (.06, .19), (.10, .14), (.06, .152)]): c.slab(P, .012, SNOW, (0, -.030, 0), .004)
        c.slab([(-.03, -.07), (.03, -.07), (.05, -.19), (.13, -.25), (-.13, -.25), (-.05, -.19)], .014, 0xCFE4EC, (0, -.038, 0), .004)
        for x, z, s in ((-.27, -.13, 1), (-.18, -.17, .8), (.22, -.14, 1), (.30, -.17, .8)):
            for k in range(3): c.slab([(-.055 * s + .012 * k, 0), (.055 * s - .012 * k, 0), (0, .06 * s)], .016, GREEN2, (x, -.040, z + .038 * k * s), .003)
    picture(c, .70, .50, f)
@piece('pic_cup', 1.5, 1300, (-IX + .035, 3.2, FL + 1.85, 90), hide=lambda x, y, z, n: y > .012)
def _(c):   # a blue pot and a cup
    def f(c):
        c.box((0, -.010, -.325), (.50, .02, .65), lambda x, y, z: mix(paint(len(x), 0xE2A860), 0xB4663E, ss(-z, .12, .14)), .004)
        c.lathe([(0, 0), (.10, 0), (.115, .10), (.07, .24), (.06, .25), (0, .25)], SLATE, (-.05, -.018, -.17), .008, sq=.16); c.ball((-.05, -.022, .10), (.060, .014, .022), SLATE2); c.ball((-.05, -.022, .13), .015, BRASS)
        c.line([(.055, -.022, -.05), (.12, -.022, .0), (.145, -.022, .08)], .020, SLATE, .012); c.line([(-.14, -.022, .05), (-.205, -.022, .03), (-.20, -.022, -.07), (-.155, -.022, -.10)], .012, SLATE)
        c.lathe([(0, 0), (.040, 0), (.065, .075), (0, .075)], CREAM, (.11, -.034, -.22), .005, sq=.2); c.torus((.185, -.034, -.18), .022, .007, CREAM, axis=1); c.box((.11, -.034, -.235), (.18, .018, .012), CREAM, .004)
        for x in (.09, .13): c.line([(x, -.030, -.13), (x + .015, -.030, -.10), (x - .01, -.030, -.07)], .006, CREAM)
    picture(c, .50, .65, f)
@piece('board', 1.4, 2300, (-IX + .035, 4.32, FL + 1.72, 90), hide=lambda x, y, z, n: y > .012)
def _(c):   # new: the notice board
    def f(c):
        c.box((0, -.006, -.26), (.72, .02, .52), lambda x, y, z: mix(paint(len(x), 0xC79A62), 0x9A6E3E, .7 * ss(noise(x, y, z, 150), 0, .6)), .004)
        for x, z, w, h, a, q, t in ((-.23, .09, .18, .22, -4, CREAM, 'CAT'), (.02, .10, .19, .16, 3, 0xE9C46A, 'MUSIC'), (.25, .06, .17, .23, -3, 0xBFD3DE, 'SKATE'), (-.20, -.15, .22, .14, 5, 0xE8B9A4, 'ROOM'), (.12, -.13, .24, .18, -5, CREAM, 'QUILTS')):
            with c.at((x, -.022, z), ay=a):
                c.box((0, 0, -h / 2), (w, .010, h), q, .003); c.text(t, (0, -.007, h * .22), .034 if len(t) < 6 else .029, INK, .006)
                for k in range(3): c.box((0, -.006, -h * (.05 + .14 * k)), (w * (.7 - .15 * (k == 2)), .004, .007), 0x8C867C, .001)
                c.ball((0, -.012, h / 2 - .018), .011, (RUST, SLATE, 0x5E8A5E)[len(t) % 3])
    picture(c, .72, .52, f)
@piece('clock', 1.4, 1100, (IX - .03, 3.4, FL + 2.1, -90), hide=lambda x, y, z, n: y > .012)
def _(c):
    c.P(lambda x, y, z: smax(np.hypot(x, z) - .20, np.abs(y + .005) - .022, .01), CREAM, (-.2, .2, -.03, .02, -.2, .2)); c.torus((0, -.015, 0), .205, .030, wood(BRASS, 0x9C6E2C, 16), axis=1)
    for k in range(12): a = k * pi / 6; c.ball((.155 * math.sin(a), -.030, .155 * math.cos(a)), (.013, .006, .013) if k % 3 else (.019, .007, .019), INK, .001)
    c.rod((0, -.034, 0), (-.065, -.034, .065), .010, INK, .007); c.rod((0, -.036, 0), (.045, -.036, .125), .008, INK, .005); c.ball((0, -.038, 0), .017, BRASS)
@piece('sign', 1.6, 1300, (IX - .03, 2.42, FL + 1.80, -90), hide=lambda x, y, z, n: y > .012)
def _(c):   # new: a tin sign by the window tables
    c.box((0, 0, -.21), (.78, .035, .42), CREAM, .035); c.box((0, -.010, -.18), (.72, .035, .36), wood(RUST, RUST2, 9), .03); c.text('GOOD', (0, -.032, .085), .085, CREAM, .010, 'slab'); c.text('MORNING', (0, -.032, -.045), .080, CREAM, .010, 'slab')
    for i in range(3): c.ball(((i - 1) * .14, -.030, -.135), (.032, .010, .021), 0xE9C46A)
@piece('fern', 1.8, 2600, (-IX + .26, 7.24, FL, 0))
def _(c):
    t = wood(0xB4663E, 0x8E4A2C, 12, .5); c.lathe([(0, 0), (.12, 0), (.155, .22), (.175, .22), (.175, .29), (.145, .29), (.135, .24), (0, .24)], t, r=.008); c.ball((0, 0, .24), (.14, .14, .03), COCOA)
    rng = np.random.default_rng(3)
    for i in range(17):   # arching fronds, leaflets down both sides
        a = i * 2.4; R_ = rng.uniform(.20, .30) if i < 11 else .14; R_ = min(R_, .22) if math.cos(a) < -.2 or math.sin(a) > .3 else R_; up = rng.uniform(.24, .34) + (.12 if i >= 11 else 0); p = lambda t: np.array((R_ * t * math.cos(a), R_ * t * math.sin(a), .26 + up * math.sin(t * 2.1)))
        c.line([tuple(p(t)) for t in (0, .35, .7, 1)], .007, GREEN2, .003, n=3)
        for t in np.linspace(.22, 1, 8):
            q = p(t); s = .058 * (1.15 - .75 * t)
            for g in (-1, 1): c.rod(tuple(q), tuple(q + np.array((-g * math.sin(a), g * math.cos(a), -.25)) * s), .013, (GREEN, 0x4F7F58)[i % 2], .005, k=.004)
@piece('coats', 1.9, 2300, (-3.06, .70, FL, 90))
def _(c):   # new: a coat stand with somebody's scarf, coat and hat
    b = shade(0x8E5A34, OAK2, 16, .5); c.rod((0, 0, .10), (0, 0, 1.68), .024, b); c.ball((0, 0, 1.71), .038, b)
    for a in range(4): t = a * pi / 2 + .78; p = lambda r, z: (r * math.cos(t), r * math.sin(t), z); c.line([p(.02, .26), p(.10, .17), p(.20, .02)], .020, b, .017); c.line([p(.02, 1.50), p(.09, 1.49), p(.14, 1.58)], .014, b); c.ball(p(.14, 1.59), .020, b)
    w = shade(0x4E6E58, 0x38523F, 9, .5); c.P(lambda x, y, z: smax(np.hypot((x - .10) / (1.0 - .35 * ss(z, .95, 1.45)), (y + .10) / (.75 - .2 * ss(z, .95, 1.45))) - .135 - .016 * np.sin(np.arctan2(y + .10, x - .10) * 6), np.maximum(.74 - z, z - 1.50), .06), w, (-.10, .30, -.27, .07, .72, 1.52), .02)
    c.rod((.03, -.17, 1.36), (.01, -.20, .98), .040, w, k=.02); c.rod((.21, -.09, 1.36), (.235, -.09, .98), .040, w, k=.02); c.torus((.10, -.10, 1.47), .062, .026, w, k=.02)
    for z in (.92, 1.05, 1.18): c.ball((.115, -.232, z), .014, BRASS)
    s = stripes(0xC2362C, CREAM, .10, 2, .5); c.line([(-.10, -.12, 1.56), (-.125, -.145, 1.40), (-.12, -.15, 1.02)], .040, s, .034); c.line([(-.10, -.10, 1.56), (-.15, -.08, 1.42), (-.165, -.07, 1.18)], .038, s, .032)
    c.lathe([(0, 0), (.115, 0), (.105, .02), (.07, .022), (.062, .10), (.03, .115), (0, .10)], COCOA, (-.02, .03, 1.70), .010); c.torus((-.02, .03, 1.735), .069, .010, 0xC9A052)

def solids():   # what you walk into, plain
    B = [(0, D / 2, FL - .03, 2 * IX, Y1 - Y0, .03), ((CX0 + CX1) / 2, (CY0 + CY1) / 2, FL, CX1 - CX0 + .12, CY1 - CY0 + .12, CT - FL), (0, BY, FL, 2 * IX - .14, .38, .94), (0, Y1 - .125, SH1 - .04, 2 * IX - .3, .25, .04), (0, Y1 - .125, SH2 - .04, 2 * IX - .3, .25, .04)]
    B += [(PC[0], PC[1], CT, 1.22, .48, .515), (1.25, 5.22, CT, .56, .44, .95), (-2.35, 5.22, CT, .46, .44, .35), (.55, 5.22, CT, .17, .22, .5)]
    B += [(x, y, FL + .69, .68, .68, .07) for x, y in TABLES] + [(x, y, FL, .16, .16, .7) for x, y in TABLES] + [(x, y, FL, .36, .36, .48) for x, y, _ in CHAIRS]
    B += [(x + .19 * math.sin(math.radians(-a)), y + .19 * math.cos(math.radians(a)), FL + .48, *((.05, .32) if a % 180 else (.32, .05)), .40) for x, y, a in CHAIRS]
    B += [(x, .72, FL, .32, .32, .785) for x in STOOLS] + [((RW[0] + RW[1]) / 2, Y0 + .185, FL + .97, RW[1] - RW[0] + .1, .35, .055), (-IX + .26, 7.24, FL, .34, .34, .55), (-3.02, .72, FL, .36, .40, 1.6)]
    return boxes('CafeInside-colonly', B)
def glass():
    out = [boxes('case', [(PC[0], PC[1] - .212, CT + .10, 1.15, .006, .375), (PC[0] - .578, PC[1], CT + .10, .006, .42, .375), (PC[0] + .578, PC[1], CT + .10, .006, .42, .375)])]
    def turned(at, prof, n=20): V = [(at[0] + r * math.cos(i * tau / n), at[1] + r * math.sin(i * tau / n), at[2] + z) for r, z in prof for i in range(n)]; out.append(mesh_of('turned', V, [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(prof) - 1) for i in range(n)]))
    for x in JARS: turned((x, Y1 - .14, SH2), [(.066, .002), (.068, .19), (.056, .215)], 14)
    turned((.55, 5.23, CT), [(.056, .312), (.094, .43), (.094, .517)]); turned((-2.0, 5.10, CT), [(.058, .002), (.062, .11), (.052, .125), (.056, .14)])
    for o in out[1:]: only(o); bpy.ops.object.shade_smooth()
    return out
VIEWS = {'in': ((2.6, 1.0, 2.0), (-1.2, 5.2, 1.3)), 'left': ((1.4, 3.0, 2.0), (-3.2, 2.4, 1.2)), 'right': ((-1.2, 2.8, 2.0), (3.2, 2.6, 1.2)), 'counter': ((-.4, 3.5, 2.0), (.2, 5.4, 1.5)), 'behind': ((-2.6, 7.0, 2.1), (2.0, 5.2, 1.3)), 'front': ((.4, 4.3, 2.1), (.2, 0, 1.2)),
    'espresso': ((1.0, 4.2, 2.1), (1.2, 5.2, 1.85)), 'case': ((-1.6, 4.1, 1.9), (-1.6, 5.2, 1.6)), 'bar': ((-.6, 5.9, 2.0), (-.8, 7.8, 1.8)), 'bar2': ((1.4, 5.9, 2.0), (1.6, 7.8, 1.8)), 'table': ((-1.5, 2.6, 1.8), (-2.6, 2.0, 1.1)), 'corner': ((-1.9, 1.8, 1.8), (-3.1, .4, 1.3)), 'wall': ((-1.4, 3.6, 2.0), (-3.3, 3.6, 2.0)), 'wall2': ((1.4, 3.0, 2.0), (3.3, 3.0, 2.1))}
if __name__ == '__main__': ROOM.build('clay_cafe_in', glass, solids, views=VIEWS)
