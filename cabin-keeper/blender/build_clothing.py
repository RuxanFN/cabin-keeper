"""
The clothing store on East Main Street, Flannel & Fir, in clay, outside only: oxblood brick to the sills, pine-green boards above, a stepped
false front with the sign in its neon, a striped awning, and two deep show windows dressed for winter. It isn't open yet: the door is shut
and the windows end at a panelled back. Its box to bump into and its place are town_map.py's ('clothing'); clay_shop.py explains how a shop in
clay is built, clay_front.py has the parts the stores share.
    blender -b --factory-startup --python blender/build_clothing.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

X2, D, FL, RF, FH = 4.5, 8.0, .30, 4.05, 5.0       # half width, depth, floor, flat roof, the false front's shoulders (town_map.py: 9 x 8, 5 high)
PINE_, PINE2, OX, OX2, OX3, MUST, NAVY, PLAID = 0x46705C, 0x2F5042, 0x8E4438, 0x6E3029, 0xA55A48, 0xD9A441, 0x34506E, 0xB23A32
LW, RW = (-3.95, -1.10, .85, 2.95), (1.10, 3.95, .85, 2.95)     # the show windows
DR = (-.62, .62, FL, 2.62)
BACK = 1.45                                        # how deep the show windows are
SHOP = Shop('Clothing'); piece, glows = SHOP.piece, SHOP.glows
WALL = Walls(X2, D, [LW, RW, (DR[0] - .04, DR[1] + .04, -.3, DR[3] + .03)])
cream, green, oak = wood(CREAM, 0xD6C8A8, 7, .35), wood(PINE_, PINE2, 8, .5), lambda ax=0: grain(0x8A5C38, 0x5E3A20, ax, 40, .5)
front = lambda x: np.where(np.abs(x) < 2.2, FH + .55, FH)                     # the false front steps up behind the sign
top = lambda x, y: np.where(y < .25, front(x) - .10, RF)

# ---------------------------------------------------------------- the body
@piece('boards', 9, 13000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden(RF - .1))
def _(c): WALL.boards(c, PINE_, PINE2, 0x5F8A70, .85, top, FH + .6)
@piece('bricks', 9, 11000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c):   # fat bricks up to the sills, each its own red
    bw, bh = .34, .13
    def cell(u, z): r = np.floor(z / bh); q = u / bw + .5 * (r % 2); return q, r, hash2(np.floor(q), r + 7)
    def relief(u, z): q, r, h = cell(u, z); e = np.minimum(.5 - np.abs(q % 1 - .5), 99) * bw; f = (.5 - np.abs(z / bh - r - .5)) * bh; return .02 + (.030 + .014 * h) * ss(np.minimum(e, f), .006, .026)
    def col(u, z): q, r, h = cell(u, z); e = np.minimum((.5 - np.abs(q % 1 - .5)) * bw, (.5 - np.abs(z / bh - r - .5)) * bh); return mix(pick((OX, OX2, OX3, 0x7C3A30), h), 0xB5A99A, 1 - ss(e, .006, .016))
    WALL.skin(c, relief, col, -.25, lambda x, y: .80 + 0 * x, .84, .004)
    for g in (-1, 1): c.box((g * 2.555, -.035, .77), (3.82, .17, .09), stony(STONES[2], STONES[0]), .03); c.box((g * (X2 + .01), D / 2, .77), (.12, D, .08), stony(STONES[2], STONES[0]), .03)
    c.box((0, D + .01, .77), (2 * X2 + .1, .12, .08), stony(STONES[2], STONES[0]), .03)
@piece('roof', 8, 2600, (0, 0, 0, 0), vox=.003)
def _(c):
    c.box((0, D / 2 + .1, RF - .10), (2 * X2 - .1, D - .3, .14), 0x4A4440, .03); snowcap(c, -X2 + .08, X2 - .08, .28, D - .05, RF + .02, .24, .10, .05, 1.4)
    for g in (-1, 1): c.box((g * (X2 - .02), D / 2 + .1, RF - .06), (.16, D, .24), green, .04); snowcap(c, g * X2 - .10, g * X2 + .10, .3, D, RF + .16, .10, .05, .015, 5)
    c.box((0, D - .02, RF - .06), (2 * X2, .16, .24), green, .04)
    icicles(c, -X2 + .2, X2 - .2, D + .06, RF - .04, .42, .10, .32, .036, 9)
@piece('trim', 9, 8200, (0, 0, 0, 0), vox=.0026)
def _(c):
    for g in (-1, 1):
        c.box((g * (X2 - .04), -.03, -.02), (.24, .16, FH - .02), cream, .04); c.box((g * (X2 - .02), D, .0), (.18, .16, RF - .04), cream, .035)
        x0, x1 = (g * 2.2, g * (X2 + .12)); c.box(((x0 + x1) / 2, -.06, FH - .12), (abs(x1 - x0), .34, .16), cream, .04); snowcap(c, min(x0, x1), max(x0, x1), -.22, .12, FH + .05, .10, .045, .015, 6)
        [c.box((g * x, -.10, FH - .30), (.12, .20, .17), cream, .03) for x in (2.6, 3.15, 3.7, 4.25)]                       # brackets under the cornice
        c.box((g * 2.2, -.03, FH - .1), (.18, .20, .66), cream, .035)
    c.box((0, -.07, FH + .44), (4.72, .38, .17), cream, .045); snowcap(c, -2.32, 2.32, -.25, .12, FH + .62, .12, .05, .018, 5)
    c.box((0, -.02, 3.10), (2 * X2 - .3, .12, .12), cream, .03)
@piece('chimney', 2.6, 1500, (2.9, 6.1, RF, 0))
def _(c): bricks(c, (0, 0, 0), (.66, .66, 1.35), (OX, OX2, OX3), MORTAR, .27, .13); c.box((0, 0, 1.33), (.80, .80, .12), STONES[1], .03); snowcap(c, -.37, .37, -.37, .37, 1.44, .13, .06, .015, 8)
@piece('window', 3.4, 3600, ((LW[0] + LW[1]) / 2, 0, LW[2], 0), ((RW[0] + RW[1]) / 2, 0, RW[2], 0))
def _(c):   # one big pane under a row of small lights
    w, h = LW[1] - LW[0], LW[3] - LW[2]; casing(c, w, h, cream); sash(c, w, h, 1, .08, .20, CREAM); c.box((0, .085, h - .50), (w, .15, .07), cream, .02)
    for k in range(1, 6): c.box((w * (k / 6 - .5), .085, h - .46), (.05, .13, .42), cream, .018)

# ---------------------------------------------------------------- the door, shut
@piece('door', 3, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):
    w, z1 = DR[1] - DR[0], DR[3]
    for g in (-1, 1): c.box((g * (w / 2 + .07), -.02, -.02), (.18, .20, z1 + .06), cream, .035)
    c.box((0, -.03, z1), (w + .46, .24, .20), cream, .04); c.box((0, .14, FL), (w, .05, z1 - FL), 0x2A2426, .01)
    for g in (-1, 1): c.box((g * (w / 2 - .09), .08, FL), (.18, .08, z1 - FL), oak(2), .025)
    for z, t in ((FL, .30), (1.12, .16), (z1 - .20, .20)): c.box((0, .08, z), (w - .04, .075, t), oak(), .025)
    c.box((0, .09, FL + .24), (w - .30, .05, .62), grain(0x74492A, 0x4E2C1E, 2, 40, .5), .02)
    c.rod((w / 2 - .10, .01, 1.22), (w / 2 - .10, .01, 1.62), .018, BRASS); [c.rod((w / 2 - .10, .01, z), (w / 2 - .10, .06, z), .014, BRASS) for z in (1.25, 1.59)]
    c.box((0, .035, 1.52), (.52, .025, .20), wood(CREAM, 0xD6C8A8), .015); c.text('CLOSED', (0, .018, 1.62), .095, OX, .008); rope(c, [(-.2, .03, 1.72), (0, .03, 1.86), (.2, .03, 1.72)], .007)
    s = stony(STONES[0], STONES[1], 9, .6); c.box((0, -.24, -.15), (w + .62, .46, FL + .13), s, .045, .01, .006); c.box((0, -.62, -.15), (w + .92, .34, FL / 2 + .13), s, .045, .01, .006); doormat(c, -.25, FL - .015, .9, 0x4A5A4E, MUST)
    for x, y, z, r in ((-.92, -.66, FL / 2, .17), (.94, -.62, FL / 2, .18), (-.80, -.30, FL, .12)): c.ball((x, y, z - .01), (r, r * .8, .05), snowy, .03)
@piece('wreath', 1.8, 2400, (0, .02, 2.13, 0, .9))
def _(c): leaf_wreath(c, .165)
@piece('awning', 3.6, 4600, ((LW[0] + LW[1]) / 2, -.02, 0, 0), ((RW[0] + RW[1]) / 2, -.02, 0, 0), vox=.0026)
def _(c): awning(c, -1.55, 1.55, 3.72, 3.20, .95, 11, OX, CREAM, .22, .55); icicles(c, -1.4, 1.5, -.96, 3.04, .40, .04, .14, .018, 3)

# ---------------------------------------------------------------- the sign
@piece('sign', 4.6, 5200, (0, -.10, 4.62, 0))
def _(c):
    c.box((0, -.02, -.44), (4.16, .10, .88), cream, .045); c.box((0, -.06, -.37), (4.0, .10, .74), wood(NAVY, 0x22364C, 7, .5), .04)
    c.text('FLANNEL & FIR', (.03, -.115, .09), .25, CREAM, .030, 'slab'); c.text('CLOTHING', (.03, -.115, -.185), .15, MUST, .022)
    for g, x in ((-1, -1.78), (1, 1.84)): [c.slab([(-w, z), (w, z), (0, z + t)], .03, 0x5C8A62, (x, -.12, -.06), .010) for w, z, t in ((.17, -.16, .19), (.135, -.03, .17), (.095, .09, .16))]; c.box((x, -.12, -.29), (.05, .03, .08), 0x6A4A30, .006)
@glows('ClothingNeon', 0xFFB45E, 2.2, 4.6, 900, (0, -.10, 4.62, 0))
def _(c): [c.rod(a, b, .016, 0) for w, h, y in ((1.93, .31, -.125),) for a, b in (((-w, y, h), (w, y, h)), ((w, y, h), (w, y, -h)), ((w, y, -h), (-w, y, -h)), ((-w, y, -h), (-w, y, h)))]
@piece('gooseneck', 1.6, 1500, (-1.35, -.10, 5.28, 0), (1.35, -.10, 5.28, 0))
def _(c): gooseneck(c, PINE2)
@glows('ClothingBulb', 0xFFD79A, 2.4, 1.4, 60, *[(x, -.54, 5.22, 0) for x in (-1.35, 1.35)], *[(g * 2.525 + x, .48, 2.745, 0) for g in (-1, 1) for x in (-.95, -.32, .32, .95)])
def _(c): c.ball((0, 0, 0), (.045, .045, .060), 0)

# ---------------------------------------------------------------- the show windows: a floor, a panelled back, and what's in them
@piece('stage', 3.6, 3400, (-2.525, 0, 0, 0), (2.525, 0, 0, 0), hide=lambda x, y, z, n: (y > BACK - .02) | (n[:, 2] < -.6))
def _(c):
    c.box((0, BACK / 2 + .10, .72), (3.0, BACK, .12), grain(0xA87A4E, 0x74502E, 0, 40, .5), .015)
    c.P(lambda x, y, z: np.maximum(np.maximum(BACK - .05 - y + .020 * (1 - ss(np.abs((x / .30) % 1 - .5), .5, .42)), y - BACK), np.maximum(np.abs(x) - 1.5, np.maximum(.8 - z, z - 3.05))), wood(0xE6D3AE, 0xC9B084, 5, .4), (-1.52, 1.52, BACK - .09, BACK + .01, .78, 3.07), .004)
    for g in (-1, 1): c.box((g * 1.49, BACK / 2 + .1, .8), (.06, BACK, 2.25), wood(0xE6D3AE, 0xC9B084, 5, .4), .01)
    c.box((0, BACK / 2 + .1, 3.02), (3.0, BACK, .06), 0x6A5138, .01); c.box((0, BACK - .09, 1.55), (3.0, .05, .09), oak(), .015)
    c.line([(-1.4, .48, 2.95), (-.95, .48, 2.80), (-.63, .48, 2.88), (-.32, .48, 2.79), (0, .48, 2.87), (.32, .48, 2.79), (.63, .48, 2.88), (.95, .48, 2.80), (1.4, .48, 2.95)], .010, 0x3A3A38)
def plaid(a, b, s=.12): return lambda x, y, z: mix(mix(paint(len(x), a), b, .55 * (np.abs((x / s) % 1 - .5) < .17)), b, .55 * (np.abs((z / s) % 1 - .5) < .17))
LINEN, LINEN2 = 0xE4D2B4, 0xC4AE8C
def form(c, coat, legs=None, skirt=None):
    """A tailor's dummy on a turned stand, z 0 its foot; no head, a wooden knob. coat(c) dresses it. The shoulders are at 1.36."""
    c.lathe([(0, 0), (.17, 0), (.15, .035), (.03, .05), (.025, .70), (0, .70)], oak(2), r=.008)
    if legs:
        for g in (-1, 1): c.rod((g * .085, 0, .82), (g * .095, .0, .20), .088, legs, .066, k=.02); c.ball((g * .098, -.045, .115), (.062, .115, .062), 0x5A3822, .02)
    if skirt: c.lathe([(0, .34), (.27, .34), (.25, .42), (.125, .86), (0, .86)], skirt, r=.02, ribs=11, rib=.012, sq=.8)
    c.lathe([(0, 1.36), (.052, 1.36), (.048, 1.47), (0, 1.47)], LINEN, r=.01); c.ball((0, 0, 1.49), (.045, .045, .030), BRASS); coat(c)
def torso(c, col, z0=.78, w=.185, puff=.0, rows_=0):   # a coat's body and sleeves
    bump_ = (lambda z: puff * np.abs(np.sin((z - z0) * pi * rows_))) if rows_ else (lambda z: 0 * z)
    c.P(lambda x, y, z: np.maximum(ell(x, y, np.clip(z, 1.02, 1.17) * 0 + np.where(z > 1.17, z - 1.17, np.where(z < 1.02, (z - 1.02) * .25, 0)), (0, 0, 0), (w + .012, .135, .215)) - bump_(z), z0 - z), col, (-.27, .27, -.22, .22, z0 - .02, 1.42), .02)
    for g in (-1, 1): c.line([(g * .165, 0, 1.30), (g * .255, -.01, 1.10), (g * .275, -.06, .86)], .070, col, .055, k=.02)
def parka(c): torso(c, wood(MUST, 0xB07F2C, 9, .5), .66, .20, .014, 7); c.torus((0, -.01, 1.40), .10, .050, lambda x, y, z: mix(paint(len(x), 0xF0E6D2), 0xCDBB9C, ss(noise(x, y, z, 40), 0, 1)), flat=.8); c.box((0, -.146, .70), (.022, .014, .62), 0x5A3822, .004); [c.box((g * .11, -.140, .80), (.10, .03, .11), 0xC08F34, .012) for g in (-1, 1)]
def flannel(c):
    torso(c, plaid(PLAID, 0x2A2226), .74); c.box((0, -.140, .78), (.030, .014, .52), 0x7A2620, .004); [c.ball((0, -.152, z), .011, CREAM) for z in np.arange(.84, 1.30, .11)]
    for g in (-1, 1): c.slab([(0, 1.30), (g * .10, 1.38), (g * .13, 1.29)], .03, plaid(PLAID, 0x2A2226), (0, -.105, 0), .008); c.box((g * .09, -.135, 1.04), (.09, .02, .10), 0x9A2E28, .006)
def sweater(c):
    knit = lambda x, y, z: mix(mix(paint(len(x), NAVY), CREAM, ((np.abs(z - 1.18) < .055) & (np.abs((x / .075) % 1 - .5) + np.abs(z - 1.18) / .075 < .55)).astype(float)), CREAM, (np.abs(np.abs(z - 1.18) - .085) < .010).astype(float))
    torso(c, knit, .80); c.torus((0, 0, 1.39), .068, .030, NAVY); c.torus((0, 0, .81), .165, .022, 0x26405A, flat=1.2)
def woolcoat(c):
    torso(c, wood(OX, OX2, 9, .5), .52, .195); [c.ball((g * .05, -.155, z), .017, BRASS) for g in (-1, 1) for z in (.84, .98, 1.12)]
    k = plaid(0xE8DCC2, PINE_, .09); c.torus((0, 0, 1.385), .088, .042, k); c.line([(.05, -.12, 1.36), (.075, -.175, 1.20), (.065, -.175, .96)], .040, k, k=.01); c.line([(-.02, -.12, 1.36), (-.05, -.18, 1.22), (-.045, -.18, 1.06)], .038, k, k=.01)
FLOOR = .84
@piece('dummies0', 2.6, 6800, (-3.42, .72, FLOOR, 8), vox=.0024)
def _(c): form(c, parka, 0x34455C)
@piece('dummies1', 2.6, 6800, (-1.98, .78, FLOOR, -10), vox=.0024)
def _(c): form(c, flannel, 0x4A5A72)
@piece('dummies2', 2.6, 6800, (1.72, .76, FLOOR, 9), vox=.0024)
def _(c): form(c, sweater, None, plaid(PINE_, 0xD8C49A, .10))
@piece('dummies3', 2.6, 6800, (3.05, .72, FLOOR, -8), vox=.0024)
def _(c): form(c, woolcoat, 0x3A3230)
def folded(c, at, cols, w=.34, d=.26):   # a stack of folded woollens
    for k, q in enumerate(cols): c.box((at[0] + .008 * (-1) ** k, at[1], at[2] + k * .062), (w, d, .058), q, .026); c.torus((at[0], at[1] - d / 2 + .05, at[2] + k * .062 + .055), .045, .010, mixhex(q, .8) if isinstance(q, int) else CREAM)
@piece('goods0', 2.2, 5600, (-2.68, .62, FLOOR, 0))
def _(c):   # a crate of woollens, boots before it, a hat on top
    for x in (-.24, .24): c.box((x, 0, 0), (.04, .34, .40), oak(2), .012)
    for z in (.02, .15, .28): [c.box((0, y, z), (.52, .03, .10), oak(), .012) for y in (-.17, .17)]
    c.box((0, 0, .39), (.58, .42, .04), oak(), .014); folded(c, (-.08, 0, .43), (0xC9553F, 0xE8DCC2, 0x5C8A62)); c.ball((.17, -.02, .50), (.095, .095, .085), wood(MUST, 0xB07F2C, 30, .5), .01); c.torus((.17, -.02, .455), .088, .024, 0xB88530); c.ball((.17, -.02, .60), .038, CREAM)
    for x, a in ((-.16, 6), (.05, -10)):
        with c.at((x, -.36, 0), az=a): c.box((0, 0, 0), (.095, .25, .025), 0x3A2A20, .010); c.ball((0, -.05, .055), (.050, .085, .050), 0xA0683A, .012); c.rod((0, .06, .05), (0, .065, .24), .052, 0x9A6236, .056); c.torus((0, .065, .245), .050, .020, 0xEDE2CC)
@piece('goods1', 2.2, 5000, (2.40, .66, FLOOR, 0))
def _(c):   # an old suitcase, scarves over it, mittens
    c.box((0, 0, 0), (.58, .26, .40), wood(0x9A6236, 0x6E4122, 10, .5), .035); [c.box((x, 0, -.002), (.045, .272, .408), 0x5A3822, .010) for x in (-.18, .18)]; c.line([(-.08, -.14, .30), (-.06, -.165, .25), (.06, -.165, .25), (.08, -.14, .30)], .012, 0x5A3822)
    folded(c, (-.12, 0, .41), (0xD9A441, 0x34506E), .26, .22); c.line([(.10, .10, .43), (.14, -.10, .43), (.15, -.165, .36), (.15, -.175, .10)], .045, stripes(OX, CREAM, .05, 2), k=.01)
    for g in (-1, 1): c.ball((g * .068 - .12, -.01, .565), (.055, .085, .034), 0xC9453A, .012); c.ball((g * .068 - .12 + g * .050, .01, .565), (.024, .045, .024), 0xC9453A, .012); c.torus((g * .068 - .12, .075, .565), .042, .016, CREAM, axis=1)
@piece('scarves', 2.4, 2600, (-2.68, BACK - .13, 1.58, 0), (2.42, BACK - .13, 1.58, 0))
def _(c):   # hung on the rail along the back
    for x, q, l in ((-.36, 0x5C8A62, .52), (-.12, 0xE8DCC2, .60), (.12, OX, .50), (.36, MUST, .58)): c.box((x, 0, -l), (.15, .045, l + .03), stripes(q, mixhex(q, .78), .07, 2), .018); [c.rod((x + k * .035, 0, -l), (x + k * .035, -.004, -l - .05), .009, q) for k in (-2, -1, 0, 1, 2)]

# ---------------------------------------------------------------- on the sidewalk
@piece('board', 1.7, 1900, (1.55, -1.25, 0, -8), block=True)
def _(c):
    def art(c): c.slab([(-.10, .20), (.10, .20), (.10, .32), (.17, .27), (.20, .33), (.09, .42), (-.09, .42), (-.20, .33), (-.17, .27), (-.10, .32)], .014, 0xC9553F, (0, -.012, 0), .006)
    chalkboard(c, [('OPENING', .765, .070, CREAM), ('SOON', .665, .078, 0xE9C46A), ('WARM THINGS', .555, .044, 0x9CC4A4)], art)
@piece('bush', 2, 2300, (-4.10, -.62, 0, 0), (4.10, -.62, 0, 70), block=True)
def _(c): c.lathe([(0, 0), (.24, 0), (.29, .30), (.31, .30), (.31, .36), (.25, .36), (.24, .30), (0, .30)], wood(OX, OX2, 12, .5), r=.012); c.ball((0, 0, .32), (.24, .24, .04), SOIL); sprigs(c, (0, 0, .58), .22, 200, 4); c.ball((0, 0, .80), (.19, .18, .07), snowy, .03)
@piece('drift', 3, 260, *drifts_at(X2, D))
def _(c): drift(c)

def glass():   # its own see-through glass, since no shop.gd runs here to clear it
    m, b = principled('ShowGlass', 0xCFE3EA, .05); b.inputs['Alpha'].default_value = .13
    o = boxes('g', [((a + b_) / 2, .10, z0, b_ - a, .012, z1 - z0) for a, b_, z0, z1 in (LW, RW)]); o.data.materials.append(m); return [o]
VIEWS = {'front': ((0, -10.5, 2.6), (0, 0, 2.6)), 'left': ((-9, -7, 3.4), (-.5, 1.5, 2.2)), 'right': ((9, -7, 3.4), (.5, 1.5, 2.2)), 'winl': ((-2.5, -3.0, 1.9), (-2.5, .6, 1.8)), 'winr': ((2.5, -3.0, 1.9), (2.5, .6, 1.8)),
    'door': ((0, -3.2, 1.7), (0, 0, 1.5)), 'name': ((0, -5, 4.6), (0, 0, 4.6)), 'back': ((8, D + 9, 6), (0, D / 2, 2.4))}
if __name__ == '__main__': SHOP.build('clay_clothing', glass=glass, solids=lambda: drift_solids('ClothingDrifts-colonly', drifts_at(X2, D)), views=VIEWS)
