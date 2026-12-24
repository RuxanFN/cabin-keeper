"""
Maplewood Falls Community Church's outside in clay: fat white clapboard on fieldstones, the steep metal roof under snow, the
square tower with its red doors, rose window, open belfry and spire, and stained glass that glows in lead. The colliders and
the walls' other side are church.py's, on the same measurements; clay_shop.py explains how a building in clay is built.
    blender -b --factory-startup --python blender/build_church.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

CLAP, CLAP2, TRIM, TRIM2, RED, RED2 = 0xF1EDE3, 0xD9D3C5, 0xFBF8F0, 0xDAD4C6, 0xA63830, 0x74241F
INK = 0x2A2422
ROOF, ROOF2, LEAD, GOLD, GOLD2, OAK, OAK2 = 0x6A7583, 0x4B5563, 0x3A3836, 0xD6A648, 0x9C7028, 0x8A5A34, 0x5C3820
X2, FL, TD, TW, Y1, AY1 = 5.5, .8, 3.4, 1.8, 21.4, 24.0      # church_bld's: half width, floor, tower's depth and half width, the nave's back wall, the apse's
EZ, RIDGE, AW, AZ = FL + 5.4, FL + 5.4 + X2, 2.42, FL + 6.2  # eaves, ridge (45 degrees), the apse's half width and wall top
TZ = RIDGE + .2; BZ1 = TZ + 2.6; SZ = BZ1 + .38              # the belfry's floor and top, the spire's foot
WINY = [TD + 2.6 + 2.4 * k for k in range(5)]; WB, WS, WW, WR = FL + 1.5, 2.0, 1.0, .62   # windows: sill, jambs' height, width, the point's rise
DW, DH, T = 1.8, 2.55, .22
NM = (TD + Y1) / 2; NL = Y1 - TD
OUTSIDE = Shop('ChurchOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
white, red, gold, oak = wood(TRIM, TRIM2, 6, .4), wood(RED, RED2, 7, .45), wood(GOLD, GOLD2, 9, .5), grain(OAK, OAK2, 0, 40, .5)

# ---------------------------------------------------------------- walls
BH, SEAM = .22, 3.0
def lapped(u, z, z0=FL - .1):
    r = (z - z0) / BH; t = r % 1; j = np.abs((u / SEAM + .37 * np.floor(r) + .5) % 1 - .5) * SEAM; return .050 - .034 * t - .022 * ss(t, .9, 1) - .022 * (1 - ss(t, 0, .1)) - .008 * (1 - ss(j, .004, .022))
def lapcol(u, z, z0=FL - .1): r = np.floor((z - z0) / BH); return mix(mix(paint(len(u), CLAP), CLAP2, .6 * hash2(r, np.floor(u / SEAM + .37 * r) % 2)), 0xE8D9B8, .22 * hash2(r + 9, np.floor(u / SEAM + .37 * r) % 2))
LAPC = lapcol; lapcol = rows(LAPC, FL - .1, BH)
def clad(c, off, u, x0, x1, z1, top, box): c.P(lambda x, y, z: smax(np.maximum(off(x, y) - lapped(u(x, y), z), -off(x, y) - .05), np.maximum(np.maximum(x0 - u(x, y), u(x, y) - x1), np.maximum(FL - .1 - z, z - top(x, y))), .01), lambda x, y, z: lapcol(u(x, y), z), box, .004)
SIDES = [(g * X2, NM + k * 6, 0, g * 90) for g in (-1, 1) for k in (-1, 0, 1)]
@piece('side', 6, 3000, *SIDES, vox=.0027, hide=lambda x, y, z, n: y > .02)
def _(c):   # six metres of the nave's wall; the boards' pattern repeats, so three stand end to end
    clad(c, lambda x, y: -y, lambda x, y: x, -3.03, 3.03, EZ, lambda x, y: EZ, (-3.05, 3.05, -.07, .06, FL - .12, EZ + .01))
    c.box((0, -.05, EZ - .33), (6.08, .10, .32), white, .025); c.box((0, -.06, FL - .11), (6.08, .12, .13), white, .03)
def stones(c, x0, x1):   # round fieldstones along a wall
    def cell(x, z): r = np.floor((z + .25) / .22); u = x / .5 + .5 * (r % 2) + .10 * np.sin(x * tau / 3 + r * 2); return u, r, hash2(np.floor(u) % 12, r + 3)
    def d(x, y, z): u, r, h = cell(x, z); return np.maximum(soft([np.abs(u % 1 - .5) * .5 - .155 + .05 * h, np.abs(y + .03) - .02 - .03 * h, np.abs((z + .25) % .22 - .11) - .032 - .008 * h], .064), np.maximum(np.maximum(x0 - x, x - x1), z - FL + .1))
    c.box(((x0 + x1) / 2, .0, -.25), (x1 - x0, .09, FL + .13), MORTAR, .01); c.P(d, of(lambda x, y, z: (lambda q: mix(pick(STONES, q[2]), 0x6A655F, .35 * ss(noise(x, y, z, 12), 0, 1)))(cell(x, z)), 'stone'), (x0, x1, -.16, .07, -.26, FL - .09), .008)
@piece('footing', 5, 1800, *SIDES, hide=lambda x, y, z, n: y > -.01)
def _(c): stones(c, -3, 3)
@piece('footing_end', 3.6, 900, *[(g * 3.7, y, 0, a) for g in (-1, 1) for y, a in ((TD, 0), (Y1, 180))], hide=lambda x, y, z, n: y > -.01)
def _(c): stones(c, -1.86, 1.86)
def gable(c):   # the nave's front and back; the tower and the apse cover their middles
    clad(c, lambda x, y: -y, lambda x, y: x, -X2, X2, RIDGE, lambda x, y: EZ + X2 - np.abs(x) - .02, (-X2, X2, -.07, .06, FL - .12, RIDGE))
    for g in (-1, 1): c.box((g * (X2 - .02), -.02, FL - .1), (.20, .20, EZ - FL + .1), white, .03); c.box((g * 3.6, -.06, FL - .11), (3.7, .12, .13), white, .03)
for n, y, a, m in (('gable', TD, 0, 1.7), ('gable_back', Y1, 180, 2.36)): piece(n, 7, 5200, (0, y, 0, a), vox=.0027, hide=lambda x, y, z, n, m=m: (y > .02) | (np.abs(x) < m) & (z < 6.9))(gable)
@piece('rakes', 7, 2600, (0, TD, 0, 0), (0, Y1, 0, 180), vox=.0026)
def _(c):
    L = (X2 + .5) * math.sqrt(2)
    for g in (-1, 1):
        with c.at((g * (X2 + .5) / 2, -.36, RIDGE - (X2 + .5) / 2 + .04), ay=g * 45): c.box((0, 0, -.18), (L + .04, .10, .30), white, .03); c.box((0, .17, -.10), (L, .34, .07), white, .02)
        with c.at((g * (X2 + .02), -.17, EZ - .22), ay=-g * 40): c.box((0, 0, -.3), (.12, .12, .62), white, .03)

# ---------------------------------------------------------------- roofs
def metal(c, X, L, bare, snow=.06):
    """A standing-seam slope lying flat in its own space: x across (half width X), y up it (length L, the eave at -L/2); snow from `bare` metres up."""
    seam = lambda x: np.abs((x / .56 + .5) % 1 - .5) * .56
    c.P(lambda x, y, z: soft([np.abs(x) - X, np.abs(y) - L / 2, np.abs(z) - .032 - .050 * (1 - ss(seam(x), .020, .048)) - .006 * noise(x, y, z * 0, 3)], .014), lambda x, y, z: mix(pick((ROOF, 0x74808E, 0x616C7A), hash2(np.floor(x / .56 + .5), 3)), ROOF2, .45 * ss(-seam(x), -.075, -.045) + .35 * ss(noise(x, y, z, 3), 0, 1)), (-X - .02, X + .02, -L / 2 - .02, L / 2 + .02, -.06, .12), .004)
    c.P(lambda x, y, z: smax(np.abs(z - .04 - snow) - snow - .025 * noise(x, y, z * 0, 1.7), np.maximum(np.abs(x) - X + .03, np.maximum(y - L / 2 - .03, -y - L / 2 + bare + .30 * np.sin(x * 1.31) + .16 * np.sin(x * 3.1 + 2))), .08), snowy, (-X, X, -L / 2, L / 2 + .04, .0, .13 + 2 * snow), .025)
RX, RL = NL / 2 + .36, (X2 + .5) * math.sqrt(2)
@piece('roof', 9.4, 5200, (0, NM, 0, 0), (0, NM, 0, 180), vox=.0028, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (x < X2 - .1) & (np.abs(y) < NL / 2 - .05))
def _(c):   # one slope; the other is the same turned round
    with c.at(((X2 + .5) / 2, 0, RIDGE + .10 - (X2 + .5) / 2), az=90):
        with c.at((0, 0, 0), ax=45): metal(c, RX, RL, 1.35)
    c.rod((.02, -RX + .1, RIDGE + .24), (.02, RX - .1, RIDGE + .24), .17, snowy, k=.12)
    icicles_y(c, X2 + .46, -RX + .1, RX, EZ - .42, .39, 7)
@piece('apse', 5, 3600, (0, Y1, 0, 0), vox=.0027, hide=lambda x, y, z, n: (np.abs(x) < AW - .02) & (y < 2.58) & (z < AZ + .92 - .385 * y))
def _(c):
    w = Walls(AW, AY1 - Y1); off = lambda x, y: np.maximum(np.abs(x) - AW, y - 2.6)
    c.P(lambda x, y, z: smax(np.maximum(off(x, y) - lapped(w.run(x, y), z), -off(x, y) - .05), np.maximum(np.maximum(FL - .1 - z, -y), z - AZ - 1.0 * (1 - y / 2.6)), .01), lambda x, y, z: lapcol(w.run(x, y), z), (-AW - .07, AW + .07, 0, 2.67, FL - .12, AZ + 1.0), .004)
    for g in (-1, 1): c.box((g * AW, 2.6, FL - .1), (.18, .18, AZ - FL + .06), white, .03)
    c.box((0, 2.64, AZ - .30), (2 * AW, .10, .30), white, .025); c.box((0, 2.66, FL - .11), (2 * AW + .1, .12, .13), white, .03)
    with c.at((0, 1.45, AZ + .50), az=180):
        with c.at((0, 0, 0), ax=21.5): metal(c, 2.76, 3.3, .7)
    icicles(c, -2.66, 2.7, 3.0, AZ - .16, .33, .10, .32, .036, 9)
@piece('footing_apse', 5, 1500, (0, Y1, 0, 0), hide=lambda x, y, z, n: (np.abs(x) < AW) & (y < 2.59))
def _(c):
    with c.at((0, 2.6, 0), az=180): stones(c, -AW - .05, AW + .05)
    for g in (-1, 1):
        with c.at((g * AW, 1.3, 0), az=g * 90): stones(c, -1.3, 1.3)
@piece('chimney', 2.6, 1500, (X2 - 1.1, Y1 - 3, RIDGE - X2 + .75, 0))
def _(c): bricks(c, (0, 0, 0), (.62, .62, 1.75), (0x9C4B3C, 0x88402F, 0xAC5B46, 0x7A3A2E), MORTAR, .27, .13); c.box((0, 0, 1.73), (.76, .76, .11), STONES[1], .03); snowcap(c, -.35, .35, -.35, .35, 1.83, .14, .06, .015, 8)

# ---------------------------------------------------------------- the tower
TOWER = Walls(TW, TD, [(-DW / 2, DW / 2, -.3, FL + DH)])
@piece('tower', 6, 9000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (TOWER.off(x, y) < -.02) | (y > TD - .02) & (z < EZ + X2 - 1.7) | (z < EZ) & (y > TD + .001))
def _(c):
    TOWER.skin(c, lapped, lapcol, FL - .1, lambda x, y: TZ, TZ)
    for g in (-1, 1): c.box((g * (TW - .02), 0, FL - .1), (.20, .20, TZ - FL), white, .035); c.box((g * (TW - .02), TD, EZ + 3.2), (.20, .20, TZ - EZ - 3.3), white, .035)
    for z, h, t in ((FL - .11, .13, .06), (FL + 4.33, .16, .07), (FL + 4.49, .06, .13), (TZ - .32, .30, .07)):
        for g in (-1, 1): c.box((g * (TW + t / 2), TD / 2 - .02, z), (t, TD + .02, h), white, .025)
        if z > 1: c.box((0, -t / 2, z), (2 * TW + .12, t, h), white, .025)
        else: [c.box((g * (DW / 2 + .55), -t / 2, z), (.9, t, h), white, .025) for g in (-1, 1)]
@piece('footing_tower', 3.6, 1700, (0, 0, 0, 0), hide=lambda x, y, z, n: (np.abs(x) < TW - .02) & (y > .02))
def _(c):
    stones(c, -TW - .05, TW + .05)
    for g in (-1, 1):
        with c.at((g * TW, TD / 2, 0), az=g * 90): stones(c, -TD / 2, TD / 2)
BX, BY = TW - .22, TD / 2 - .22
def arched(c, half, y0):   # one side of the belfry: a pointed opening in a white wall, spindles and a rail across it
    A_ = [(half, 2.6)] + [(u, 1.45 + .85 * (1 - (abs(u) / half) ** 1.55)) for u in np.linspace(half, -half, 13)] + [(-half, 2.6)]
    c.slab(A_, .20, white, (0, y0, 0), .02); c.line([(u, y0 - .11, z - .035) for u, z in A_[1:-1]], .040, white, k=.01, n=2)
    c.box((0, y0, .80), (2 * half, .13, .09), white, .025); c.box((0, y0, .14), (2 * half, .11, .07), white, .02)
    n = int(2 * half / .30); [c.lathe([(0, 0), (.035, 0), (.045, .12), (.028, .28), (.045, .46), (.035, .62), (0, .62)], white, (-half + (k + .5) * 2 * half / n, y0, .19), .01) for k in range(n)]
@piece('belfry', 4, 9500, (0, TD / 2, TZ, 0), vox=.0026)
def _(c):
    c.box((0, 0, -.02), (2 * TW + .30, TD + .30, .12), white, .04)
    for gx in (-1, 1):
        for gy in (-1, 1): c.box((gx * BX, gy * BY, .05), (.46, .46, 2.58), white, .035); c.box((gx * BX, gy * BY, .08), (.54, .54, .20), white, .03); c.box((gx * BX, gy * BY, 1.36), (.52, .52, .10), white, .03)
    for a, half, y in ((0, TW - .44, -TD / 2 + .12), (180, TW - .44, -TD / 2 + .12), (90, TD / 2 - .44, -TW + .12), (-90, TD / 2 - .44, -TW + .12)):
        with c.at((0, 0, 0), az=a): arched(c, half, y)
    c.box((0, 0, 2.52), (2 * TW - .2, TD - .2, .10), OAK2, .02); c.box((0, 0, 2.58), (2 * TW + .22, TD + .22, .16), white, .04); c.box((0, 0, 2.72), (2 * TW + .46, TD + .46, .12), white, .045); c.box((0, 0, 2.82), (2 * TW + .16, TD + .16, .14), white, .04)
    for gx in (-1, 1): c.box((gx * (TW - .5), 0, 1.0), (.17, .50, 1.55), wood(OAK, OAK2), .03)
    for a, m, y in ((0, 2 * TW, TD), (180, 2 * TW, TD), (90, TD, 2 * TW), (-90, TD, 2 * TW)):
        with c.at((0, 0, 0), az=a): snowcap(c, -m / 2 - .18, m / 2 + .18, -y / 2 - .21, -y / 2 + .02, 2.83, .12, .05, .02, 4); icicles(c, -m / 2 - .1, m / 2 + .15, -y / 2 - .19, 2.74, .31, .08, .26, .032, 5 + a % 7)
@piece('spire', 5.4, 6200, (0, TD / 2, SZ, 0), vox=.0026)
def _(c):   # eight sides of metal shingles in rows, thinner and lighter upward; snow round its foot and caught on it
    a = np.radians(22.5 + 45 * np.arange(8)); H, R = 6.0, 1.70; sl = math.cos(math.atan(R / H))
    side = lambda x, y: np.max(np.stack([x * math.cos(t) + y * math.sin(t) for t in a]), 0); ang = lambda x, y: np.floor((np.arctan2(y, x) / tau * 8) % 8)
    along = lambda x, y: np.min(np.stack([np.where(ang(x, y) == k, -x * math.sin(math.radians(22.5 + 45 * k)) + y * math.cos(math.radians(22.5 + 45 * k)), 9) for k in range(8)]), 0)
    row = lambda z: z / .30
    def d(x, y, z): s = row(z); q = np.abs((along(x, y) / .34 + .5 * np.floor(s)) % 1 - .5) * .34; return np.maximum((side(x, y) - R * (1 - z / H) - .02 - .035 * (1 - s % 1) + .016 * (1 - ss(.17 - q, .004, .022))) * sl, np.maximum(-z, z - H + .04))
    c.P(d, lambda x, y, z: mix(pick((ROOF, 0x74808E, 0x5D6876), hash2(np.floor(along(x, y) / .34 + .5 * np.floor(row(z))) + 40 * ang(x, y), np.floor(row(z)))), ROOF2, .25), (-1.95, 1.95, -1.95, 1.95, 0, H), .005)
    c.P(lambda x, y, z: smax(np.abs(side(x, y) - R * (1 - z / H) - .05) - .075 - .03 * noise(x, y, z, 3), np.maximum(-z, z - .55 - .22 * np.sin(np.arctan2(y, x) * 3 + 1) - .12 * np.sin(np.arctan2(y, x) * 7)), .08), snowy, (-2, 2, -2, 2, -.02, 1.1), .03)
    for t, z, r in ((-1.9, 2.1, .24), (-.7, 2.9, .19), (.9, 2.5, .22), (2.4, 1.9, .25), (-1.3, 3.9, .15)): q = R * (1 - z / H) * .98; c.ball((q * math.cos(t), q * math.sin(t), z), (r, r, r * .8), snowy, .05)
@piece('cross', 2, 900, (0, TD / 2, SZ + 5.90, 0))
def _(c): c.ball((0, 0, .10), .15, gold); c.rod((0, 0, .1), (0, 0, 1.22), .044, gold, k=.02); c.rod((-.27, 0, .92), (.27, 0, .92), .044, gold); [c.ball(p, .062, gold, .01) for p in ((0, 0, 1.24), (-.29, 0, .92), (.29, 0, .92))]; c.ball((0, 0, .92), .075, gold, .01)
@piece('bell', 2.4, 2200, (0, TD / 2, TZ + 1.55, 0))
def _(c):   # church.gd swings it: it hangs on BellPivot
    b = wood(0xB48A48, 0x7A5828, 7, .55); c.box((0, 0, .0), (2.24, .28, .22), wood(OAK, OAK2), .035); [c.torus((g * .30, 0, .11), .16, .022, IRON, axis=0) for g in (-1, 1)]
    c.lathe([(0, -.05), (.12, -.06), (.22, -.12), (.26, -.26), (.29, -.48), (.36, -.68), (.45, -.80), (.45, -.84), (.39, -.84), (.31, -.70), (.23, -.45), (.18, -.16), (0, -.12)], b, r=.012); c.torus((0, 0, -.79), .435, .026, b); c.torus((0, 0, -.30), .27, .012, b); c.torus((0, 0, -.60), .335, .012, b)
    c.rod((0, 0, -.12), (0, 0, -.80), .020, IRON); c.ball((0, 0, -.82), .075, IRON)

# ---------------------------------------------------------------- stained glass: soft panes in lead, each colour its own glow
JEWEL = (('Red', 0xD0403A), ('Blue', 0x3C68C8), ('Gold', 0xF0B040), ('Green', 0x3E9A62))
def arch(w, h, r, n=9): return [(-w / 2, 0), (w / 2, 0), (w / 2, h)] + [(s * w / 2 * (1 - t ** 1.75), h + r * t ** .82) for s, ts in ((1, np.linspace(.1, 1, n)), (-1, np.linspace(1, .1, n)[1:])) for t in ts] + [(-w / 2, h)]
def panes(w, h, r, mz, mr):   # -> (distance to the nearest pane, which colour it is) on (x, z): diamonds, with a flower in a gold ring at mz
    P = np.asarray(arch(w - .10, h, r - .06)); a = .25
    def f(x, z):
        z1 = z - .05; p, q = x / a + z1 / (a * 1.5), x / a - z1 / (a * 1.5); i, j = np.floor(p), np.floor(q); k = (hash2(i + 3, j + 11) * 4).astype(int) % 4
        d = (np.maximum(np.abs(p - i - .5), np.abs(q - j - .5)) - .405) * a * .83; R = np.hypot(x, z - mz); t = np.arctan2(z - mz, x) * 8 / tau
        d = np.maximum(d, mr + .035 - R); ring = np.abs(R - mr + .018) - .024; pet = np.maximum(np.abs(R - mr * .56) - mr * .20, (np.abs(t % 1 - .5) - .39) * R * tau / 8); eye = R - mr * .27
        e = np.stack([d, ring, pet, eye]); m = np.argmin(e, 0); c = np.where(m == 0, k, np.where(m == 1, 2, np.where(m == 2, np.floor(t).astype(int) % 2, 2)))
        return np.maximum(np.min(e, 0), poly2(x, z1, P)), c
    return f
def stained(name, w, h, r, places, tris, mz, mr, S=2.6, sill=True, y=0):
    f = panes(w, h, r, mz, mr)
    @piece(name, S, tris, *places)
    def _(c):
        c.slab(arch(w, h, r), .05, LEAD, (0, -.03, 0), .01)
        P, Q = arch(w + .02, h, r), arch(w + .34, h, r + .20); ring = lambda x, z: np.maximum(poly2(x, z + .06, np.asarray(Q)), -poly2(x, z, np.asarray(P)))
        c.P(lambda x, y, z: soft([ring(x, z) + .02, np.abs(y + .055) - .055], .02), white, (-w / 2 - .2, w / 2 + .2, -.13, .02, -.08, h + r + .2), .01)
        if sill: c.box((0, -.09, -.11), (w + .50, .24, .09), white, .03); snowcap(c, -w / 2 - .2, w / 2 + .2, -.19, -.06, -.03, .07, .03, .012, 7)
        c.ball((0, -.10, h + r + .10), (.085, .05, .10), white, .02)
    for i, (n, col) in enumerate(JEWEL):
        @glows('ChurchGlass' + n, col, 1.1, S, 700, *places)
        def _(c, i=i): c.P(lambda x, y, z: np.maximum(np.where(f(x, z)[1] == i, f(x, z)[0], .05) - .004, np.abs(y + .062) - .014), 0, (-w / 2, w / 2, -.085, -.04, 0, h + r), .004)
stained('window', WW, WS, WR, [(g * (X2 + .03), y, WB, g * 90) for y in WINY for g in (-1, 1)] + [(g * 3.7, y, WB, a) for g in (-1, 1) for y, a in ((TD - .03, 0), (Y1 + .03, 180))], 1900, 1.80, .30)
stained('window_apse', .8, 1.1, .5, [(0, AY1 + .03, FL + 3.0, 180)], 1200, .95, .24)
stained('transom', 1.40, .30, .66, [(0, -.02, FL + DH + .24, 0)], 1500, .40, .25, sill=False)
def rose(x, z):
    R = np.hypot(x, z); t = np.arctan2(z, x) * 8 / tau; o = np.maximum(np.abs(R - .43) - .075, (np.abs(t % 1 - .5) - .40) * R * tau / 8); p = np.maximum(np.abs(R - .225) - .095, (np.abs((t + .5) % 1 - .5) - .38) * R * tau / 8); e = np.stack([o, p, R - .085]); m = np.argmin(e, 0)
    return np.min(e, 0), np.where(m == 0, np.floor(t).astype(int) % 2, np.where(m == 1, 2 + np.floor(t + .5).astype(int) % 2, 2))
@piece('rose', 2.2, 2000, (0, -.02, FL + 5.62, 0))
def _(c):
    c.cyl((0, 0, 0), .001, .001, LEAD); c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .56, np.abs(y + .02) - .035), LEAD, (-.57, .57, -.06, .02, -.57, .57)); c.torus((0, -.05, 0), .61, .075, white, axis=1, k=.01)
    for k in range(12): a = k * tau / 12; c.ball((.70 * math.cos(a), -.05, .70 * math.sin(a)), (.085, .05, .085), white, .02)
for i, (n, col) in enumerate(JEWEL):
    @glows('ChurchGlass' + n, col, 1.1, 2.2, 260, (0, -.02, FL + 5.62, 0))
    def _(c, i=i): c.P(lambda x, y, z: np.maximum(np.where(rose(x, z)[1] == i, rose(x, z)[0], .05) - .004, np.abs(y + .062) - .014), 0, (-.55, .55, -.085, -.04, -.55, .55), .004)

# ---------------------------------------------------------------- the doors and the steps
@piece('doorcase', 3.2, 2600, (0, 0, FL, 0))
def _(c):
    for g in (-1, 1): c.box((g * (DW / 2 + .11), -.05, -.02), (.24, .16, DH + .06), white, .035); c.box((g * (DW / 2 + .11), -.06, 0), (.30, .20, .24), white, .035); c.box((g * (DW / 2 + .11), -.06, DH - .14), (.30, .20, .10), white, .03); c.box((g * (DW / 2 - .012), T / 2 + .02, 0), (.05, T + .03, DH), white, .015)
    c.box((0, -.05, DH - .01), (DW + .52, .19, .17), white, .035); c.box((0, -.08, DH + .14), (DW + .66, .27, .065), white, .025); c.box((0, T / 2, DH - .02), (DW, T + .02, .06), white, .015); c.box((0, .08, -.05), (DW, .30, .075), stony(STONES[2], STONES[0]), .02)
def leaf(c, g):   # a red panelled leaf, its middle on x 0; g: the side its handle is on
    w, h = .88, DH - .03; q = grain(RED, RED2, 2, 26, .5)
    for s in (-1, 1): c.box((s * (w / 2 - .075), 0, .005), (.15, .064, h - .005), q, .02)
    for z, t in ((.005, .22), (.95, .18), (h - .20, .20)): c.box((0, 0, z), (w - .02, .062, t), q, .02)
    c.box((0, 0, .15), (w - .2, .032, h - .3), RED2, .01); [c.box((s * .15, 0, .28), (.25, .068, .60), q, .028) for s in (-1, 1)]; [c.box((s * .15, 0, 1.20), (.25, .068, 1.05), q, .028) for s in (-1, 1)]
    for z in (.42, 1.02, 2.10):   # iron strap hinges
        for y in (-1, 1): c.rod((-g * (w / 2 - .02), y * .036, z), (g * .02, y * .036, z), .020, IRON, .013); c.ball((g * .04, y * .038, z), (.030, .014, .030), IRON)
    for y in (-1, 1): c.box((g * (w / 2 - .075), y * .036, .92), (.075, .016, .26), BRASS, .008); c.torus((g * (w / 2 - .075), y * .065, 1.03), .048, .011, BRASS, axis=1); c.ball((g * (w / 2 - .075), y * .055, 1.075), .020, BRASS)
@piece('door', 2.4, 2600, (-DW / 4, T / 2, FL + .01, 0), vox=.0026)
def _(c):   # the leaf that swings, its wreath on it
    leaf(c, 1)
    with c.at((0, -.045, 1.72)): leaf_wreath(c, .20)
@piece('door_open', 2.4, 2200, (DW / 2 - .04, T / 2 + .46, FL + .01, -90), vox=.0026)
def _(c): leaf(c, 1)
@piece('steps', 3.4, 2600, (0, 0, 0, 0))
def _(c):   # painted red, worn at the middle, snow left at the ends
    q = lambda x, y, z: mix(red(x, y, z), 0xC9705F, .45 * bump(x, 0, .55) * ss(noise(x, y, z, 6), -.6, .6))
    for k in range(2): c.box((0, -.8 - .36 * (2 - k) + .19, -.1), (2.94, .40, FL * (k + 1) / 3 + .1), q, .045, .008, .004)
    c.box((0, -.40, -.1), (2.94, .82, FL + .1), q, .045, .008, .004); doormat(c, -.34, FL - .004, 1.15, 0x8A6A46, 0x5A3822)
    for x, y, z, r in ((-1.22, -1.36, FL / 3, .19), (1.20, -1.38, FL / 3, .21), (-1.24, -1.0, FL * 2 / 3, .16), (1.25, -1.0, FL * 2 / 3, .15), (1.20, -.25, FL, .20), (-1.22, -.22, FL, .18)): c.ball((x, y, z - .01), (r, r * .8, .055), snowy, .03)
@piece('rail', 2.4, 1500, (-1.5, 0, 0, 0), (1.5, 0, 0, 0))
def _(c):   # white, a garland wound on it
    P = lambda t: (0, -1.48 + 1.40 * t, .92 + FL * t)
    c.rod(P(-.04), P(1.0), .046, white)
    for t in (0, 1): x, y, z = P(t); c.box((0, y, z - .92), (.11, .11, .97), white, .025); c.ball((0, y, z + .10), .075, white, .01); c.ball((0, y, z + .16), (.06, .06, .03), snowy, .01)
    for k in range(1, 8): t = k / 8; x, y, z = P(t); zb = FL if y > -.8 else FL * 2 / 3 if y > -1.16 else FL / 3; c.rod((0, y, zb), (0, y, z), .022, white)
    rng = np.random.default_rng(6)
    for k in range(150): t = rng.uniform(.03, .97); a = 7 * t * tau; x, y, z = P(t); p = (.055 * math.cos(a), y, z + .055 * math.sin(a)); c.rod(p, (p[0] * 1.9 + rng.uniform(-.03, .03), y + rng.uniform(-.05, .05), z + .055 * math.sin(a) * 1.9 + rng.uniform(-.02, .03)), .017, (GREEN, GREEN2, GREEN3)[k % 3], .007, k=.004)
    for k in range(9): t = .06 + k * .11; a = 7 * t * tau; x, y, z = P(t); c.ball((.085 * math.cos(a), y, z + .085 * math.sin(a)), .021, BERRY)
LAMPS = [(g * (DW / 2 + .50), -.02, FL + 2.0, 0, 1.25) for g in (-1, 1)]
@piece('lamp', 1.4, 700, *LAMPS)
def _(c): lantern(c)
@glows('ChurchLamp', 0xFFD79A, 2.4, 1.4, 60, *LAMPS)
def _(c): lantern_flame(c)

# ---------------------------------------------------------------- in the yard
@piece('notice', 3, 3000, (-4.6, -2.6, 0, 0))
def _(c):
    for g in (-1, 1): c.box((g * .84, 0, 0), (.13, .13, 1.98), white, .03); c.ball((g * .84, -.02, .04), (.26, .20, .08), snowy, .04)
    c.box((0, 0, .96), (1.66, .09, 1.02), white, .03); c.box((0, -.042, 1.03), (1.52, .03, .88), 0x2E3A33, .012); c.slab([(-1.06, 1.98), (1.06, 1.98), (.0, 2.42)], .24, white, (0, 0, 0), .03)
    c.text('MAPLEWOOD FALLS', (0, -.06, 1.76), .088, CREAM, .012, 'slab'); c.text('COMMUNITY CHURCH', (0, -.06, 1.59), .074, CREAM, .012, 'slab'); c.text('SUNDAY 10 AM', (0, -.06, 1.36), .095, 0xE6BC62, .010); c.text('ALL WELCOME', (0, -.06, 1.20), .095, 0xE6BC62, .010)
    c.text('+', (0, -.125, 2.12), .20, GOLD, .014)
    for g in (-1, 1):
        with c.at((g * .55, 0, 2.24), ay=g * 22.5): snowcap(c, -.62, .62, -.15, .15, -.02, .10, .045, .015, 5)
SHRUBS = [(-2.45, -.45, .02, 0, 1.0), (2.45, -.45, .02, 40, 1.0), (-X2 + .55, TD - .5, .02, 80, .95), (X2 - .55, TD - .5, .02, 10, .95)]
@piece('shrub', 2.2, 1500, *SHRUBS)
def _(c): sprigs(c, (0, 0, .32), .33, 620, 4, long=(.07, .13)); c.ball((0, 0, .68), (.30, .28, .10), snowy, .04)
@piece('creche', 2.6, 5200, (3.70, TD - .85, 0, 0), block=True)
def _(c):   # new: a little stable with a crib in straw, a sheep and a donkey, a gold star over it
    w = grain(0x9A6A40, 0x5E3C22, 2, 40, .5); straw = lambda x, y, z: mix(paint(len(x), 0xE0BC68), 0xB08838, .6 * ss(np.sin(x * 60 + 3 * np.sin(y * 40)), 0, 1))
    for k in range(9): c.box((-.72 + k * .18, .32, 0), (.165, .05, 1.0 + .38 * (1 - abs(k - 4) / 4)), w, .014)
    for g in (-1, 1): c.rod((g * .78, -.36, 0), (g * .78, -.36, 1.02), .045, w); c.rod((g * .78, .32, 0), (g * .78, .32, 1.02), .045, w); [c.box((g * .78, -.02, .16 + .26 * k), (.045, .68, .15), w, .014) for k in range(2)]
    c.rod((-.84, -.38, 1.02), (.84, -.38, 1.02), .040, w)
    for g in (-1, 1):
        with c.at((g * .47, -.04, 1.20), ay=g * 24): [c.box((-.42 + .28 * k, 0, 0), (.27, .92, .05), w, .016) for k in range(4)]; snowcap(c, -.52, .50, -.44, .42, .045, .12, .05, .02, 5)
    c.ball((0, -.02, .0), (.78, .42, .07), straw, .02, .012, 30)
    c.box((0, -.14, .17), (.40, .24, .13), w, .02)
    for g in (-1, 1): c.rod((g * .13, -.26, .04), (-g * .13, -.26, .30), .018, w); c.rod((g * .13, -.02, .04), (-g * .13, -.02, .30), .018, w)
    c.ball((0, -.14, .31), (.20, .12, .05), straw, .01, .010, 50); c.ball((.02, -.15, .36), (.13, .075, .055), 0xF6F1E4, .01); c.ball((-.12, -.16, .385), .052, 0xEDBE98, .004)
    for i in range(34): a = i * 2.4; r = .10 * math.sqrt(i / 34); c.ball((-.47 + r * 1.5 * math.cos(a), -.10 + r * math.sin(a), .25 + .06 * math.cos(i)), .055, 0xF3EEE2, .004)   # the sheep
    c.ball((-.33, -.19, .33), (.055, .065, .062), 0x4A403C); [c.ball((-.33 + g * .055, -.17, .37), (.030, .018, .014), 0x4A403C) for g in (-1, 1)]; [c.rod((-.47 + x, -.10 + y, .02), (-.47 + x, -.10 + y, .20), .018, 0x4A403C) for x in (-.09, .09) for y in (-.05, .05)]
    dk = wood(0x8C8078, 0x6A605A, 9); c.ball((.50, .02, .42), (.20, .13, .13), dk); c.rod((.38, -.02, .48), (.33, -.10, .66), .068, dk, .060, k=.02); c.ball((.30, -.18, .67), (.060, .105, .062), dk, .02); c.ball((.29, -.27, .65), (.045, .040, .045), 0xD8CFC4, .01)
    for g in (-1, 1): c.rod((.33 + g * .035, -.10, .72), (.33 + g * .065, -.08, .86), .022, dk, .014); c.ball((.30 + g * .056, -.22, .69), .010, INK)
    [c.rod((.50 + x, .02 + y, .02), (.50 + x, .02 + y, .36), .032, dk) for x in (-.13, .13) for y in (-.06, .06)]
    P = [((.17 if k % 2 == 0 else .07) * math.sin(k * tau / 10), (.17 if k % 2 == 0 else .07) * math.cos(k * tau / 10)) for k in range(10)]; c.rod((0, -.40, 1.38), (0, -.40, 1.55), .014, IRON); c.slab(P, .05, gold, (0, -.42, 1.68), .012)
@piece('bench', 2.2, 1800, (-3.7, TD - .55, 0, 0), block=True)
def _(c): bench(c, 1.5, 0x9A6A40, 0x5E3C22); snowcap(c, -.70, .30, -.18, .12, .455, .08, .035, .015, 7)
@piece('shovel', 1.8, 900, (-2.05, .22, 0, 0))
def _(c):   # new: left leaning by the steps after the path was cleared
    with c.at((0, 0, .02), ax=-7): c.rod((0, 0, .30), (0, 0, 1.30), .019, wood(0xC89A5E, 0x8E6536)); c.box((0, -.015, .0), (.40, .035, .36), 0x3E6FA0, .02); c.rod((-.075, 0, 1.31), (.075, 0, 1.31), .022, 0x3E6FA0)
DRIFTS = [(g * (X2 + .3), y, 0, g * 90, 1.35) for g in (-1, 1) for y in (TD + 1.4, TD + 5, 13.0, 17.2, 20.4)] + [(g * (AW + .3), Y1 + 1.3, 0, g * 90, 1.0) for g in (-1, 1)] + [(-1.2, AY1 + .3, 0, 180, 1.1), (1.3, AY1 + .3, 0, 180, 1.0), (-4.2, Y1 + .3, 0, 180, 1.1), (4.2, Y1 + .3, 0, 180, 1.2)]
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
VIEWS = {'front': ((0, -17, 5.5), (0, 0, 8.4)), 'left': ((-15, -10, 5.5), (-.6, 5, 6.5)), 'right': ((16, -5, 5.5), (0, 9, 5.5)), 'door': ((-1.2, -5.0, 2.0), (0, 0, 2.6)), 'tower': ((3.2, -6.5, 10), (0, 0, 11.0)), 'belfry': ((-4.6, -5.4, 14.4), (0, 1.7, 14.6)),
    'window': ((9.2, 7.6, 3.2), (5.5, 8.6, 3.2)), 'yard': ((3.2, -1.6, 1.6), (3.7, 2.6, .8)), 'notice': ((-4.2, -5.6, 1.7), (-4.6, -2.6, 1.3)), 'corner': ((-4.6, -1.2, 1.8), (-3.4, 2.8, 1.0)), 'back': ((10, 34, 8), (0, 20, 5.0)), 'side': ((-13, 13, 3.4), (-5, 12, 3.6))}
if __name__ == '__main__':
    x = -DW / 2 + .005; OUTSIDE.build('clay_church', door=((x, T / 2, FL), (x + .02, T / 2 - .002, FL + 1), (x + .03, T / 2 + .002, FL + 1.01), (x + .01, T / 2 - .035, FL), (x + .88, T / 2 + .035, FL + DH - .02)), movers={'bell': 'BellPivot'}, views=VIEWS)
