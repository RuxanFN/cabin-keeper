"""
The library's outside in clay: pale stone blocks under a slate gable, the portico with its four columns and name, tall dark
windows in stone surrounds, oak doors under a fanlight, two stone owls by the steps. The glass and the colliders are
town_map.py's library_bld, on the same measurements; clay_shop.py explains how a building in clay is built.
    blender -b --factory-startup --python blender/build_library.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

X2, D, T, FL = 6.0, 9.0, .22, .35                           # library_bld's: half width, depth, walls, floor
RZ, PITCH = FL + 5.0, 24; PA = math.radians(PITCH); RISE = D / 2 * math.tan(PA); OV = .28
Z0, Z1 = FL + .9, FL + 3.6                                  # every window's sill and head
DW, DH, FAN = 1.7, 2.6, FL + 3.3                            # the doors; the fanlight over them ends at FAN
FW, SW, WW, SWW = (-4.4, 4.4), (2.25, 6.05), 1.4, 1.3       # window middles, front and sides; widths
PX, PY, CXS = 3.4, -2.1, (-2.7, -.9, .9, 2.7)
ASH, ASH2, CUT, CUT2, COL, COL2 = (0xB9B2A6, 0xA9A296, 0xC6BFB2, 0xB0A794), 0x8E877B, 0xDCD5C4, 0xB7AE9A, 0xEEE8DA, 0xCFC6B2
OAK, OAK2, SASHC, BRONZE, BRONZE2, SLATE = 0x7A4A2A, 0x4E2C18, 0x4A382C, 0x8A6236, 0x5A3C20, (0x5E6672, 0x525A66, 0x69717D, 0x4A525E)
OUTSIDE = Shop('LibraryOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
cut, col_, oak = stony(CUT, CUT2, 6, .45), wood(COL, COL2, 5, .4), lambda ax=2: grain(OAK, OAK2, ax, 30, .5)
WALL = Walls(X2, D, [(x - WW / 2, x + WW / 2, Z0, Z1) for x in FW] + [(-DW / 2, DW / 2, FL - .3, FAN)], [(g, y - SWW / 2, y + SWW / 2, Z0, Z1) for g in (-1, 1) for y in SW])
TOP = lambda x, y: RZ + np.where(np.abs(x) > X2 - .3, np.maximum(D / 2 - np.abs(y - D / 2), 0) * math.tan(PA), 0) + .02

# ---------------------------------------------------------------- the stone body
BW, BH = .62, .357
def block(u, z): r = np.floor((z - FL) / BH); q = u / BW + .5 * (r % 2) + .07 * np.sin(r * 5); return q, r, hash2(np.floor(q), r + 3)
@piece('walls', 9, 15000, (0, 0, 0, 0), vox=.0025, hide=WALL.hidden())
def _(c):
    def relief(u, z): q, r, h = block(u, z); e = np.minimum(BW / 2 - np.abs(q % 1 - .5) * BW, BH / 2 - np.abs((z - FL) / BH - r - .5) * BH); return .012 + (.020 + .018 * h) * ss(e, .006, .034)
    def col(u, z): q, r, h = block(u, z); e = np.minimum(BW / 2 - np.abs(q % 1 - .5) * BW, BH / 2 - np.abs((z - FL) / BH - r - .5) * BH); return mix(mix(pick(ASH, h), ASH2, .35 * ss(noise(u, z * 0, z, 5), 0, 1)), 0x7E776C, .8 * (1 - ss(e, .002, .016)))
    WALL.skin(c, relief, lambda u, z: col(u, z) * stone_tone_(u, z * 0, z)[:, None], FL, TOP, RZ + RISE + .02, .006)
@piece('footing', 8, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, FL, z0=-.4)
@piece('quoin', 3, 420, *[(g * X2, y, FL + .02 + k * .72, a) for k in range(7) for g, y, a in ((-1, 0, 0), (1, 0, 90), (1, D, 180), (-1, D, -90))])
def _(c): c.box((.15, .13, 0), (.42, .38, .34), cut, .035); c.box((.10, .19, .36), (.32, .50, .34), cut, .035)
@piece('bands', 9, 3600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.03)
def _(c):   # a water table, a string course under the eaves
    for z, h, o in ((FL + .02, .16, .085), (FL + 4.42, .12, .075), (RZ - .20, .22, .10)): c.P(lambda x, y, zz, z=z, h=h, o=o: np.maximum(soft([np.abs(WALL.off(x, y)) - o + .02, np.abs(zz - z - h / 2) - h / 2 + .02], .02), WALL.cut(x, y, zz)), cut, WALL.box(z - .02, z + h + .02, .14), .006)

# ---------------------------------------------------------------- the roof
L = (D / 2 + OV) / math.cos(PA); EZ = RZ - OV * math.tan(PA)
@piece('roof', 11, 5200, (0, D / 2, 0, 0), (0, D / 2, 0, 180), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (np.abs(x) < X2 - .1) & (y > -D / 2 + .1))
def _(c):
    with c.at((0, -(D / 2 + OV) / 2, (EZ + RZ + RISE) / 2 + .12), ax=PITCH): slope(c, X2 + .28, L, .62, SLATE, .30, .38, .035, .075)
    c.rod((-X2 - .2, 0, RZ + RISE + .30), (X2 + .2, 0, RZ + RISE + .30), .14, snowy, k=.12)
@piece('eaves', 9, 3000, (0, D / 2, 0, 0), (0, D / 2, 0, 180), vox=.0026)
def _(c):
    c.box((0, -D / 2 - OV + .06, EZ - .10), (2 * X2 + .50, .14, .19), cut, .035); icicles(c, -X2 - .1, X2 + .1, -D / 2 - OV + .01, EZ - .07, .41, .10, .34, .042, 8)
    for g in (-1, 1):
        with c.at((X2 + .20, g * (D / 2 + OV) / 2, (EZ + RZ + RISE) / 2 + .01), ax=-g * PITCH): c.box((0, 0, -.13), (.14, L + .02, .24), cut, .035)
@piece('oculus', 3, 1500, (X2 + .03, D / 2, RZ + .62, 90), (-X2 - .03, D / 2, RZ + .62, -90))
def _(c):   # a round window in each gable
    c.torus((0, -.03, 0), .37, .075, cut, axis=1); c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .34, np.abs(y) - .025), lambda x, y, z: mix(paint(len(x), 0x3E5068), 0x8FA6BC, .7 * ss(np.sin((x + z) * 9), .3, .9)), (-.36, .36, -.05, .05, -.36, .36), .003)
    for a in (0, 90): c.rod((-.34 * math.cos(math.radians(a)), -.03, -.34 * math.sin(math.radians(a))), (.34 * math.cos(math.radians(a)), -.03, .34 * math.sin(math.radians(a))), .022, CUT)
    [c.ball((.37 * math.cos(a), -.06, .37 * math.sin(a)), (.085, .06, .085), cut, .02) for a in np.arange(4) * pi / 2]
@piece('chimney', 3.2, 2000, (X2 - 1.4, D * .78, RZ + .5, 0))
def _(c):
    t = RISE + .35; bricks(c, (0, 0, 0), (.62, .56, t), STONES, 0xB8AE9C); bricks(c, (0, 0, t - .02), (.76, .70, .17), STONES, 0xB8AE9C); snowcap(c, -.36, .36, -.33, .33, t + .14, .10, .045, .014, 9)
    for g in (-1, 1): c.lathe([(0, t + .1), (.09, t + .1), (.075, t + .36), (.10, t + .39), (.10, t + .43), (0, t + .43)], 0xB4663E, (g * .15, 0, 0), .008)

# ---------------------------------------------------------------- windows
def tall(c, w, h):   # a dark sash of 2 x 4 panes set back in a stone surround with a keystone
    s = wood(SASHC, 0x2E221A, 14, .5); y = T / 2
    for g in (-1, 1): c.box((g * (w / 2 - .035), y, 0), (.09, .13, h), s, .02); c.box((g * (w / 2 + .09), -.05, -.03), (.20, .17, h + .12), cut, .035); c.box((g * (w / 2 + .005), .05, 0), (.05, .22, h), cut, .015)
    for z in (0, h / 2 - .045, h - .09): c.box((0, y, z), (w, .13, .09), s, .02)
    c.box((0, y, 0), (.05, .09, h), s, .015); [c.box((0, y, h * k / 4 - .02), (w, .09, .042), s, .013) for k in (1, 3)]
    c.box((0, -.06, h), (w + .48, .20, .23), cut, .04); c.box((0, -.09, h + .22), (w + .58, .28, .06), cut, .025); c.slab([(-.10, h - .06), (.10, h - .06), (.16, h + .33), (-.16, h + .33)], .28, cut, (0, -.08, 0), .03)
    c.box((0, -.09, -.13), (w + .46, .30, .13), cut, .035); snowcap(c, -w / 2 - .17, w / 2 + .17, -.23, -.02, -.02, .08, .035, .013, 7)
    for x0, x1 in ((-w / 2 - .24, -.19), (.19, w / 2 + .24)): snowcap(c, x0, x1, -.21, -.02, h + .26, .07, .03, .01, 8)
@piece('win_front', 4, 3600, *[(x, 0, Z0, 0) for x in FW], vox=.0026)
def _(c): tall(c, WW, Z1 - Z0)
@piece('win_side', 4, 3300, *[(g * X2, y, Z0, 90 * g) for g in (-1, 1) for y in SW], vox=.0026)
def _(c): tall(c, SWW, Z1 - Z0)

# ---------------------------------------------------------------- the doors, their fanlight and what is by them
@piece('doorcase', 4, 3600, (0, 0, FL, 0), vox=.0026)
def _(c):
    h = FAN - FL
    for g in (-1, 1): c.box((g * (DW / 2 + .12), -.05, -.02), (.26, .19, h + .10), cut, .035); c.box((g * (DW / 2 + .12), -.07, -.02), (.34, .24, .30), cut, .035)
    c.box((0, -.05, h), (DW + .52, .19, .26), cut, .04); c.slab([(-.11, h - .06), (.11, h - .06), (.17, h + .34), (-.17, h + .34)], .30, cut, (0, -.09, 0), .03)
    c.box((0, T / 2, DH), (DW, .16, .11), oak(0), .025); c.box((0, T / 2, h - .06), (DW, .13, .07), oak(0), .02); [c.box((g * (DW / 2 - .03), T / 2, DH + .05), (.07, .13, h - DH), oak(), .02) for g in (-1, 1)]
    for a in (30, 60, 90, 120, 150): m = math.radians(a); e = min(.80 / max(abs(math.cos(m)), 1e-6), .56 / math.sin(m)); c.rod((0, T / 2, DH + .10), (e * math.cos(m), T / 2, DH + .10 + e * math.sin(m)), .019, SASHC)
    c.ball((0, T / 2, DH + .10), (.15, .05, .13), oak(), .01); c.box((0, T / 2, -.05), (DW + .1, T + .10, .06), cut, .02)
def leaf(c, g):   # an oak leaf, its middle on x 0; g: the side its handle is on
    w, h = DW / 2 - .02, DH - .03; c.box((0, 0, .005), (w, .06, h - .01), oak(), .018)
    for y in (-1, 1):
        for z, t in ((.22, .66), (1.06, .70), (1.92, .44)):
            with c.at((0, y * .012, z + t / 2), az=0 if y < 0 else 180): moulding(c, w - .30, t - .10, oak(), .055); c.box((0, -.032, -t / 2 + .13), (w - .44, .03, t - .26), wood(OAK, OAK2, 9, .4), .012)
        c.box((g * (w / 2 - .075), y * .037, .86), (.075, .016, .34), BRASS, .008); c.line([(g * (w / 2 - .075), y * .04, .92), (g * (w / 2 - .075), y * .10, .95), (g * (w / 2 - .075), y * .10, 1.12), (g * (w / 2 - .075), y * .04, 1.15)], .016, BRASS)
    c.box((0, -.036, .035), (w - .10, .012, .14), wood(BRASS, 0x9C6E2C, 20), .006)
@piece('door', 2.9, 3000, (-DW / 4, T / 2, FL + .01, 0), vox=.0024)
def _(c):
    leaf(c, 1); c.box((0, -.07, 1.42), (.44, .025, .19), wood(OAK2, 0x2E1A0E), .012); c.text('OPEN', (0, -.084, 1.515), .10, 0xE8C878, .012); c.line([(-.17, -.06, 1.60), (0, -.055, 1.74), (.17, -.06, 1.60)], .008, IRON)
@piece('door_fixed', 2.9, 4200, (DW / 4, T / 2, FL + .01, 0), vox=.0024)
def _(c):
    leaf(c, -1)
    with c.at((0, -.075, 1.66)): leaf_wreath(c, .22, 9)
LAMPS = [(g * 1.45, -.03, FL + 2.3, 0, 1.35) for g in (-1, 1)]
@piece('lamp', 1.4, 800, *LAMPS)
def _(c): lantern(c)
@glows('LibraryLamp', 0xFFD79A, 2.4, 1.4, 60, *LAMPS)
def _(c): lantern_flame(c)

# ---------------------------------------------------------------- the portico
@piece('steps', 7, 4200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.5) | (y > -.02))
def _(c):
    c.box((0, PY / 2, -.4), (2 * PX, -PY, FL + .4), cut, .035, .01, .004)
    for k in range(3): zt = FL * (2 - k) / 3 + .002; c.box((0, PY - .15 - k * .3, -.4), (2 * PX - .6 - k * .3, .33, zt + .4), stony(CUT, CUT2, 4, .35 + .2 * (k % 2)), .035, .008, .005)
    rng = np.random.default_rng(3)
    for k in range(3):
        for g in (-1, 1): r = rng.uniform(.25, .42); c.ball((g * (PX - .45 - k * .15 - r * .5), PY - .14 - k * .3, FL * (2 - k) / 3), (r, .14, .055), snowy, .03)
    for g in (-1, 1): c.ball((g * 3.05, PY + .30, FL), (.42, .22, .07), snowy, .03); c.ball((g * 2.0, -.16, FL), (.36, .13, .05), snowy, .03)
    doormat(c, -.42, FL - .002, 1.5, 0x8A6A46, 0x6A2A24)
@piece('column', 5, 3400, *[(x, -1.7, FL, 0) for x in CXS], vox=.0022)
def _(c):   # fluted, with scrolls
    H = 3.60; c.box((0, 0, 0), (.60, .60, .11), col_, .03); c.torus((0, 0, .155), .235, .055, col_); c.torus((0, 0, .245), .215, .034, col_)
    R = lambda z: .222 - .034 * np.clip((z - .3) / 3, 0, 1) ** 1.6
    c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - R(z) + .018 * ss(np.cos(np.arctan2(y, x) * 12), -.1, .8) * ss(z, .32, .44) * (1 - ss(z, 3.16, 3.26)), np.maximum(.12 - z, z - 3.36)), col_, (-.25, .25, -.25, .25, .1, 3.4), .005)
    c.torus((0, 0, 3.32), .205, .030, col_); c.box((0, 0, 3.36), (.46, .40, .12), col_, .04)
    for g in (-1, 1):
        for y in (-.19, .19): c.torus((g * .225, y, 3.38), .062, .034, col_, axis=1); c.ball((g * .225, y, 3.38), .032, col_)
        c.rod((g * .225, -.19, 3.38), (g * .225, .19, 3.38), .072, col_)
    c.box((0, 0, H - .13), (.56, .56, .14), col_, .03)
@piece('beam', 7, 4600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > -.02)
def _(c):
    U = lambda o, z0, z1, r=.03: c.box((0, (PY - o) / 2, FL + z0), (6.8 + 2 * o, -PY + o, z1 - z0), col_, r)
    U(0, 3.60, 3.68); U(.035, 3.67, 3.72); U(0, 3.70, 4.04); U(.05, 4.03, 4.09); U(.14, 4.09, 4.20)
    for t in np.arange(-3.3, 3.35, .22): c.box((t, PY - .075, FL + 4.02), (.11, .12, .075), col_, .018)
    for g in (-1, 1): [c.box((g * 3.475, y, FL + 4.02), (.12, .11, .075), col_, .018) for y in np.arange(PY + .1, -.1, .22)]
@piece('name', 5, 2600, (0, PY - .005, FL + 3.875, 0), vox=.0020)
def _(c): c.text('PUBLIC LIBRARY', (0, 0, 0), .225, wood(BRONZE, BRONZE2, 12, .5), .035, 'slab', wall=.005)
PB, PT = FL + 4.17, FL + 4.90; A = math.degrees(math.atan2(PT - PB, 3.5)); LS = math.hypot(3.5, PT - PB)
@piece('pediment', 7, 5200, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > -.02)
def _(c):
    c.slab([(-3.45, PB), (3.45, PB), (0, PT)], -PY - .06, col_, (0, PY / 2 + .03, 0), .02)
    for g in (-1, 1):
        with c.at((g * 1.75, PY / 2, (PB + PT) / 2 + .05), ay=g * A):
            c.box((0, -.02, -.05), (LS + .12, -PY + .16, .12), col_, .03); c.P(lambda x, y, z: smax(np.abs(z - .13) - .065 - .02 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - LS / 2 - .02, np.abs(y + .02) - 1.10), .05), snowy, (-LS / 2 - .1, LS / 2 + .1, -1.2, 1.16, .02, .26), .02)
    b = wood(0x8E3B35, 0x64241F, 9, .4)   # new: an open book over the door
    for g in (-1, 1):
        with c.at((g * .27, PY - .05, PB + .30), ay=g * 9): c.box((0, 0, -.17), (.54, .07, .35), b, .02); c.box((-g * .01, -.05, -.145), (.50, .06, .30), 0xF6F0E0, .03); [c.box((0, -.085, z), (.36, .012, .018), 0xB8AE98, .005) for z in (-.07, -.01, .05, .10)]
@piece('owl', 2.2, 3200, (-PX + .10, PY - .62, 0, 8), (PX - .10, PY - .62, 0, -8), block=True)
def _(c):   # new: a stone owl on a pedestal each side of the steps, reading spectacles on
    s = wood(0xA9A296, 0x7E776C, 11, .5); c.box((0, 0, -.1), (.52, .52, .72), cut, .035); c.box((0, 0, .02), (.60, .60, .12), cut, .03); c.box((0, 0, .60), (.62, .62, .09), cut, .03)
    c.ball((0, 0, .93), (.20, .17, .27), s, .03); c.ball((0, -.02, 1.22), (.185, .16, .155), s, .05); c.ball((0, -.12, .92), (.135, .07, .20), 0xC8C0B2, .02)
    for g in (-1, 1):
        c.rod((g * .10, -.02, 1.30), (g * .165, -.01, 1.43), .05, s, .012); c.ball((g * .19, .02, .92), (.05, .13, .21), 0x8E877B, .02); c.ball((g * .072, -.155, 1.235), (.058, .03, .058), 0xF2EAD8); c.ball((g * .072, -.186, 1.235), (.026, .014, .026), 0x2A2624); c.torus((g * .072, -.185, 1.235), .068, .010, BRASS, axis=1)
        [c.ball((g * .07 + (k - 1) * .035, -.16, .69), (.020, .045, .022), 0x8A7A5C) for k in range(3)]
    c.rod((-.012, -.195, 1.24), (.012, -.195, 1.24), .009, BRASS); c.rod((0, -.17, 1.20), (0, -.21, 1.155), .026, 0xC99A48, .008); c.ball((0, .0, 1.385), (.12, .11, .035), snowy, .02); [c.ball((g * .22, .16, .70), (.09, .10, .035), snowy, .02) for g in (-1, 1)]
@piece('board', 1.6, 3600, (PX + .75, PY - .45, 0, 12), block=True)
def _(c): chalkboard(c, [('STORY', .66, .105, 0xF6E3A8), ('HOUR', .52, .105, 0xF6E3A8), ('SAT  2 PM', .37, .058, CREAM), ('COCOA TOO', .25, .048, 0xE8A0A0)])
@piece('returns', 2.2, 2600, (-X2 + 1.05, -.62, 0, 0), block=True)
def _(c):   # new: the book return, a green iron box with a slot
    q = wood(0x35604C, 0x21402F, 9, .4); c.box((0, 0, .06), (.62, .56, 1.0), q, .05); c.P(lambda x, y, z: np.maximum(np.hypot(y, (z - 1.03) * 1.25) - .28, np.maximum(np.abs(x) - .31, 1.0 - z)), q, (-.33, .33, -.3, .3, .98, 1.30), .02); [c.box((x, y, -.05), (.08, .08, .14), IRON, .015) for x in (-.23, .23) for y in (-.2, .2)]
    c.box((0, -.285, .86), (.48, .05, .13), IRON, .015); c.box((0, -.31, .955), (.50, .05, .035), BRASS, .01); c.box((0, -.285, .42), (.44, .02, .26), CREAM, .01); c.text('BOOK', (0, -.298, .61), .085, 0x21402F, .012); c.text('RETURN', (0, -.298, .49), .068, 0x21402F, .012); snowcap(c, -.29, .29, -.2, .2, 1.22, .10, .045, .014, 8)
@piece('bench', 2.6, 2200, (X2 - 1.45, -.52, 0, 0), block=True)
def _(c): bench(c, 1.5, 0x8A5C3A, 0x5E3A22); snowcap(c, -.62, -.10, -.20, .16, .455, .06, .028, .01, 8)
@piece('shrub', 2, 1500, (-X2 + .28, -.42, 0, 0), (X2 - .22, -.42, 0, 80), block=True)
def _(c): boxbush(c)
@piece('drift', 2, 260, *drifts_at(X2, D))
def _(c): drift(c)

VIEWS = {'front': ((0, -12, 3.0), (0, 0, 3.0)), 'left': ((-10, -9, 5), (0, 3, 2.6)), 'right': ((11, -8, 6), (0, 3.5, 2.6)), 'door': ((1.3, -5.2, 2.0), (0, 0, 2.0)), 'steps': ((-5.6, -5.0, 1.8), (-3.2, -1.0, 1.0)), 'back': ((8, D + 9, 5), (0, D / 2, 3)), 'far': ((5.4, -5.0, 1.8), (3.8, -.8, .9))}
if __name__ == '__main__': OUTSIDE.build('clay_library', views=VIEWS, door=((-DW / 2 + .01, T / 2, FL), None, None, (-DW / 2 + .02, T / 2 - .03, FL + .02), (-.02, T / 2 + .03, FL + DH - .03)))
