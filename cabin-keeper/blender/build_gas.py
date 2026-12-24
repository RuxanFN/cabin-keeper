"""
Hollis Oil & Gas in clay, outside: the clapboard house over its red storefront, the porch roof over the island and its two
pumps, the service bay, the pole sign by the road, and what stands about. The forecourt, the glass, the colliders, the markers
gas_station.gd uses and the nozzles are gas_station.py's, on the same measurements; clay_shop.py explains how a shop in clay is built.
    blender -b --factory-startup --python blender/build_gas.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

CLAP, CLAP2, RED, RED2, WHITE, BLUE, BLUE2, GRN, GRN2 = 0xF1EADB, 0xD9CFB9, 0xC63B31, 0x93261F, 0xF7F2E6, 0x3A6EA8, 0x264C7A, 0x3F7A52, 0x2A5638
YEL, YEL2, BLOCK_, BLOCK2, CONC, CONC2, ZINC, ZINC2, RUB, RUB2, NAVYT, LEAFC = 0xE8BA44, 0xB98A24, 0xEBE3CF, 0xD2C7AC, 0xB1ADA5, 0x8F8A81, 0xBFC6CA, 0x848D93, 0x2C2A2C, 0x454246, 0x2A3E60, 0xD2622F
W2, D, FL, Z1, Z2 = 4.2, 7.0, .22, 3.5, 6.4
def slab_h(x, y):                                          # the forecourt's top, as gas_station.py's
    e = min(max((-33.5 - x + 54.0) / 24.0, 0.0), 1.0); return .03 + (y - (2.8 + 3.2 * e * e * (3 - 2 * e) + .15 - 17.2) - 1.2) * .0065
WALL = Walls(W2, D, [(-W2 - .1, W2 + .1, -1, Z1 + .05)], [(-1, -.1, D + .1, -1, 4.6)])
OUTSIDE = Shop('GasOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
white, red, blue, yel, conc, zinc, rub, blk = wood(WHITE, 0xDDD4C2, 6, .4), wood(RED, RED2, 6, .45), wood(BLUE, BLUE2, 8, .45), wood(YEL, YEL2, 7, .5), stony(CONC, CONC2, 7, .6), wood(ZINC, ZINC2, 12, .5), wood(RUB, RUB2, 12, .6), wood(0x3A3638, 0x25221F, 9, .4)
def leaf(c, at, R, col=LEAFC, th=.03):   # a maple leaf on a face
    H = [(0, 1.0), (.13, .74), (.3, .82), (.23, .5), (.47, .58), (.5, .44), (.94, .34), (.76, .14), (.86, .01), (.44, .0), (.52, -.22), (.25, -.21), (.05, -.27), (.05, -.62)]
    c.slab([(u * R, (w - .19) * R) for u, w in H + [(-u, w) for u, w in reversed(H)]], th, col, at, .006)

# ---------------------------------------------------------------- the house
@piece('siding', 7.4, 14000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden(Z2 - .1))
def _(c): WALL.boards(c, CLAP, CLAP2, 0xE2CFA2, -.10, lambda x, y: x * 0 + Z2, Z2)
@piece('footing', 6, 3600, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, .12)
@piece('trim', 7, 4600, (0, 0, 0, 0), vox=.0026)
def _(c):
    for g in (-1, 1):
        c.box((g * (W2 + .0), .0, -.28), (.24, .24, Z2 + .2), white, .035); c.box((g * W2, D, -.28), (.20, .20, Z2 + .2), white, .035); c.box((g * (W2 + .04), D / 2, Z2 - .22), (.11, D, .24), white, .03)
    for y in (-.04, D + .04): c.box((0, y, Z2 - .22), (2 * W2 + .1, .12, .24), white, .03)
    c.box((0, -.07, Z1 - .04), (2 * W2 + .24, .15, .13), white, .03)
OVH, TP = .45, math.tan(math.radians(26)); EX, EY0, EY1, RZ = W2 + OVH, -OVH, D + OVH, Z2 + .05
def inset(x, y): return np.minimum(EX - np.abs(x), np.minimum(y - EY0, EY1 - y))
@piece('roof', 8.6, 9500, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (inset(x, y) > OVH + .1))
def _(c):
    k = math.cos(math.radians(26)); row = .30
    side = lambda x, y: EX - np.abs(x) < np.minimum(y - EY0, EY1 - y)
    def d(x, y, z):
        e = inset(x, y); s = e / row; u = np.where(side(x, y), y, x); q = np.abs((u / .34 + .5 * np.floor(s)) % 1 - .5) * .34
        return smax((np.abs(z - RZ - e * TP + .07) - .07) * k + .030 * (s % 1) - .020 + .016 * (1 - ss(.17 - q, .004, .024)), -e, .02)
    def col(x, y, z): s = np.floor(inset(x, y) / row); return pick((0x6C6F6B, 0x5C5F5C, 0x7A7D78, 0x656660), hash2(s, np.floor(np.where(side(x, y), y, x) / .34 + .5 * s)))
    c.P(d, col, (-EX - .02, EX + .02, EY0 - .02, EY1 + .02, RZ - .2, RZ + 2.05), .004)
    c.P(lambda x, y, z: smax((np.abs(z - RZ - inset(x, y) * TP - .085) - .06 - .02 * noise(x, y, z * 0, 1.8)) * k, .42 + .14 * np.sin((x + y) * 2.1) + .07 * np.sin((x - y) * 4.3) - inset(x, y), .07), snowy, (-EX, EX, EY0, EY1, RZ, RZ + 2.25), .03)
    for y in (EY0 - .01, EY1 + .01): c.box((0, y, RZ - .25), (2 * EX + .06, .08, .24), white, .03); icicles(c, -EX + .1, EX, y, RZ - .22, .37, .10, .34, .04, int(y) + 9)
    for g in (-1, 1): c.box((g * EX, D / 2, RZ - .25), (.08, D + 2 * OVH, .24), white, .03)
    c.box((0, D / 2, RZ - .24), (2 * EX, D + 2 * OVH, .04), CLAP2, .01)
@piece('chimney', 2.8, 1700, (-2.3, 5.1, Z2 + .5, 0))
def _(c):
    h = 2.15; bricks(c, (0, 0, 0), (.62, .62, h), (0x9E4E38, 0x7E3A2A, 0xB0604A, 0x8A4432), 0xB8AE9C); bricks(c, (0, 0, h - .02), (.76, .76, .17), (0x9E4E38, 0x7E3A2A), 0xB8AE9C); snowcap(c, -.35, .35, -.35, .35, h + .14, .11, .05, .015, 8)
    c.lathe([(0, h + .1), (.11, h + .1), (.09, h + .38), (.115, h + .40), (.115, h + .44), (.07, h + .44), (.06, h + .34), (0, h + .34)], 0xB4663E, r=.008); c.torus((0, 0, .55), .37, .08, snowy, k=.05)
WINS = [(-2.95, 0, 4.25, 0), (2.95, 0, 4.25, 0), (W2, 3.5, 4.25, 90), (W2, 4.2, 1.0, 90, .93), (-1.6, D, 1.0, 180, .87), (-2.0, D, 4.25, 180, .9), (2.0, D, 4.25, 180, .9)]
@piece('window', 2.8, 2700, *WINS)
def _(c):   # double hung, red shutters, a curtain drawn back either side
    w, h = 1.0, 1.5
    for g in (-1, 1): c.box((g * w / 2, -.06, -.02), (.13, .13, h + .06), white, .03); c.ball((g * .37, -.045, h * .56), (.13, .025, h * .42), 0xC9604E, .01)
    c.box((0, -.06, h - .05), (w + .16, .13, .14), white, .03); c.box((0, -.08, h + .07), (w + .36, .19, .07), white, .025); c.box((0, -.05, h * .52 - .03), (w, .10, .075), white, .02); c.box((0, -.05, 0), (.05, .08, h), white, .015); c.box((0, -.10, -.10), (w + .34, .24, .08), white, .03); snowcap(c, -w / 2 - .12, w / 2 + .12, -.21, -.09, -.03, .06, .03, .01, 9)
    for g in (-1, 1): c.box((g * (w / 2 + .225), -.055, -.02), (.28, .06, h + .08), red, .02); [c.box((g * (w / 2 + .225), -.088, .08 + k * .155), (.20, .03, .10), RED2, .012) for k in range(9)]
@glows('GasWindow', 0xFFD08A, 1.2, 2.8, 60, *WINS)
def _(c): c.box((0, -.036, .02), (.92, .04, 1.44), 0, .008)
@piece('window_low', 2, 1000, (-W2, 3.5, 5.25, -90))
def _(c):
    w, h = 1.0, .75; c.box((0, -.03, .02), (w, .04, h), 0x4A5A66, .01)
    for g in (-1, 1): c.box((g * w / 2, -.06, -.02), (.13, .13, h + .06), white, .03)
    c.box((0, -.06, h - .05), (w + .16, .13, .14), white, .03); c.box((0, -.05, 0), (.05, .08, h), white, .015); c.box((0, -.10, -.10), (w + .34, .24, .08), white, .03)
@piece('board', 3.6, 6200, (0, -.05, 5.0, 0))
def _(c):   # HOLLIS, over the porch roof
    c.box((0, -.02, -.92), (4.44, .10, 1.84), red, .05); c.box((0, -.07, -.80), (4.20, .07, 1.60), wood(0xF4E8CA, 0xDCC898, 4, .5), .03); y = -.108
    c.text('HOLLIS', (0, y, .34), .54, RED, .028, 'slab'); c.text('OIL and GAS', (0, y, -.17), .25, NAVYT, .022, 'slab'); c.text('HOME OWNED - OPERATED', (0, y, -.59), .135, RED, .016); c.rod((-1.7, y, -.385), (1.7, y, -.385), .014, NAVYT)
    for g in (-1, 1): leaf(c, (g * 1.78, y, .37), .22)
    snowcap(c, -2.18, 2.18, -.08, .02, .915, .10, .045, .02, 4)
GOOSE = [(g * 1.15, 0, 6.02, 0, 1.15) for g in (-1, 1)]
@piece('gooseneck', 1.6, 800, *GOOSE)
def _(c): gooseneck(c, red)
@glows('GasLampLitBoard', 0xFFE2B0, 2.6, 1.2, 160, *GOOSE)
def _(c): c.ball((0, -.44, -.035), (.075, .075, .06), 0)

# ---------------------------------------------------------------- the storefront
KX = .62
@piece('storefront', 4.6, 6200, (0, 0, 0, 0), vox=.0026)
def _(c):
    for g in (-1, 1):
        a, b = KX, W2 - .12; m, w = g * (a + b) / 2, b - a
        c.box((m, .0, .0), (w, .16, FL + .58), red, .02)
        for k in range(6): c.box((g * (a + (k + .5) * w / 6), -.085, FL + .10), (w / 6 - .07, .035, .38), wood(0xD2493E, RED2, 7, .4), .02)
        c.box((m, -.05, FL + .56), (w, .17, .09), white, .025); c.box((m, .0, 2.70), (w, .15, .10), white, .025); c.box((g * 2.3, .0, FL + .6), (.10, .14, 2.14 - FL), white, .025); c.box((g * KX, .0, 0), (.12, .20, 2.80), white, .025)
    c.box((0, .0, 2.35), (2 * KX, .16, .10), white, .02); c.box((0, .0, 2.70), (2 * KX, .15, .10), white, .025)
@piece('band', 4.4, 5200, (0, -.02, 3.12, 0), vox=.0025)
def _(c):
    c.box((0, -.03, -.32), (2 * W2 - .16, .17, .64), red, .045); c.text('GROCERIES - ICE - MAPS', (0, -.118, 0), .235, WHITE, .022)
    for z in (-.255, .255): c.rod((-W2 + .16, -.115, z), (W2 - .16, -.115, z), .016, WHITE)
DWD = 2 * KX - .1; DHN = -DWD / 2
@piece('door', 2.1, 3300, (0, .03, FL + .01, 0), vox=.0026)
def _(c):   # shut; build() hangs it on its hinge
    w, h = DWD - .02, 2.12
    for g in (-1, 1): c.box((g * (w / 2 - .058), 0, .005), (.115, .062, h - .005), red, .02)
    for z, t in ((.005, .22), (h - .13, .13), (.47, .07)): c.box((0, 0, z), (w - .02, .060, t), red, .02)
    c.box((0, 0, .20), (w - .2, .034, .30), zinc, .008)
    for y in (-1, 1):
        c.rod((-w / 2 + .16, y * .075, .90), (w / 2 - .16, y * .075, .90), .022, zinc); [c.rod((g * (w / 2 - .20), y * .02, .90), (g * (w / 2 - .20), y * .075, .90), .015, zinc) for g in (-1, 1)]
    with c.at((0, -.055, 1.74)): leaf_wreath(c, .155)
@piece('thermometer', 1.3, 700, (W2 + .04, .55, 1.55, 90))
def _(c):
    c.box((0, -.02, -.38), (.19, .05, .76), blue, .024); c.rod((0, -.05, -.26), (0, -.05, .24), .018, WHITE); c.ball((0, -.055, -.27), .032, RED); c.rod((0, -.062, -.26), (0, -.062, -.06), .010, RED); [c.box((.052, -.048, -.18 + k * .07), (.035, .008, .010), WHITE, .002) for k in range(7)]; c.ball((0, -.03, .39), (.10, .045, .025), snowy, .01)

# ---------------------------------------------------------------- the porch roof over the pumps
IY = -3.2; IZ = slab_h(0, IY) + .18; CX, CY, ZW, ZF = 3.95, -4.75, Z1 + .28, Z1 + .02
def czt(y): return ZW + (ZF - ZW) * (y / CY)
CAN = math.degrees(math.atan2(ZW - ZF, -CY)); BMZ = czt(IY) - .26; FZ0, FZ1 = czt(CY) - .36, czt(CY) + .06
@piece('canopy', 7, 9500, (0, 0, 0, 0), vox=.0026)
def _(c):
    with c.at((0, CY / 2, czt(CY / 2) - .02), ax=CAN): slope(c, CX + .04, -CY + .08, .42, (0x6C6F6B, 0x5C5F5C, 0x7A7D78, 0x656660), .30, .34, .03, .055)
    with c.at((0, CY / 2, czt(CY / 2) - .235), ax=CAN):
        n = 27
        for k in range(n): c.box(((k - (n - 1) / 2) * 2 * CX / n, 0, 0), (2 * CX / n - .012, -CY, .06), wood(WHITE, 0xDDD4C2, 4, .25 + .25 * (k % 2)), .016)
    for g in (-1, 1):
        with c.at((g * (CX + .02), CY / 2, czt(CY / 2) - .36), ax=CAN): c.box((0, 0, 0), (.10, -CY + .06, .44), red, .03)
    c.box((0, -.05, ZW - .30), (2 * CX, .10, .28), white, .025); icicles(c, -CX + .1, CX, CY - .05, FZ0 + .02, .33, .06, .30, .032, 12)
@piece('slogan', 4.2, 5200, (0, CY - .03, (FZ0 + FZ1) / 2, 0), vox=.0025)
def _(c):
    c.box((0, 0, -.225), (2 * CX + .14, .12, .45), red, .035); c.text('SERVICE IS OUR BUSINESS', (0, -.062, 0), .185, WHITE, .020)
    for z in (-.175, .175): c.rod((-CX, -.06, z), (CX, -.06, z), .014, WHITE)
@piece('posts', 5, 3000, (0, IY, 0, 0))
def _(c):
    c.box((0, 0, BMZ - .30), (2 * CX - .1, .22, .30), white, .035)
    for g in (-1, 1):
        x = g * 2.85; c.box((x, 0, IZ - .02), (.22, .22, BMZ - .28 - IZ), white, .035); c.box((x, 0, IZ - .02), (.32, .32, .36), white, .045); c.box((x, 0, BMZ - .41), (.32, .32, .11), white, .035); c.box((x, 0, IZ + .33), (.27, .27, .07), red, .02)
        for s in (-1, 1): c.line([(x + s * .08, 0, BMZ - .86), (x + s * .16, 0, BMZ - .58), (x + s * .44, 0, BMZ - .34)], .050, white, k=.015)
FIX = [(x, y, czt(y) - .29, 0) for x, y in ((-1.6, -3.95), (1.6, -3.95), (0, -1.6))]
@piece('fixture', 2, 500, *FIX)
def _(c): c.box((0, 0, -.06), (1.32, .28, .09), white, .03)
@glows('GasTubeCanopy', 0xF2F6FF, 3.0, 2, 160, *FIX)
def _(c): [c.rod((-.56, y, -.075), (.56, y, -.075), .028, 0) for y in (-.07, .07)]

# ---------------------------------------------------------------- the island and the pumps
@piece('island', 4.6, 3400, (0, IY, 0, 0))
def _(c):
    def d(x, y, z): return soft([np.hypot(np.maximum(np.abs(x) - 2.7, 0), y) - .60, z - IZ, IZ - .40 - z], .035)
    c.P(d, lambda x, y, z: mix(conc(x, y, z), YEL, ss(np.abs(x) - 2.45, 0, .02)), (-3.36, 3.36, -.66, .66, IZ - .42, IZ + .04), .004)
    c.P(lambda x, y, z: np.hypot(np.hypot(np.maximum(np.abs(x) - 2.7, 0), y) - .60, z - IZ + .03) - .028, zinc, (-3.36, 3.36, -.66, .66, IZ - .08, IZ + .02), .004)
    for x, y, a in ((-2.2, .36, .30), (2.1, -.38, .26), (-.45, .42, .20), (3.0, .25, .18), (-3.05, -.2, .16)): c.ball((x, y, IZ + .01), (a, .12, .035), snowy, .03)
def pump(c, body, panel, plate, grade, g):
    """One pump, z 0 its foot; g: which side its hose hangs. The dial's glass is where gas_station.gd writes the litres."""
    c.box((0, 0, 0), (.72, .52, .12), blk, .03)
    c.P(lambda x, y, z: smax(np.where(z > 1.50, np.hypot(x, z - 1.50) - .30, np.abs(x) - .30 - .012 * ss(1.0 - z, 0, .9)), np.maximum(np.abs(y) - .195, .10 - z), .05), body, (-.33, .33, -.22, .22, .08, 1.84), .004)
    for f in (-1, 1):
        with c.at((0, 0, 0), az=0 if f < 0 else 180):
            c.box((0, -.193, .86), (.48, .022, .62), panel, .010); c.box((0, -.205, 1.12), (.40, .022, .29), zinc, .012); c.box((0, -.2145, 1.145), (.35, .012, .235), 0x15181A, .005)
            c.box((0, -.205, .905), (.43, .020, .125), plate, .008); c.text(grade, (0, -.216, .967), .054, WHITE, .007)
            for k in range(6): c.box((0, -.200, .20 + k * .065), (.40, .022, .034), zinc if plate == RED else 0x3A3638, .010)
            c.torus((0, -.195, 1.62), .10, .014, panel, axis=1); leaf(c, (0, -.198, 1.63), .068, WHITE if body is red else RED, .02)
    c.cyl((0, 0, 1.80), .075, .10, zinc, .015); c.torus((0, 0, 1.86), .080, .016, zinc); c.ball((0, .05, 1.82), (.17, .12, .035), snowy, .03)
    c.rod((-g * .30, 0, .98), (-g * .345, 0, .98), .035, zinc); c.rod((-g * .345, 0, .98), (-g * .40, 0, 1.17), .016, zinc); c.ball((-g * .40, 0, 1.17), .030, rub)
    c.box((g * .325, -.05, .90), (.075, .16, .18), blk, .02); c.cyl((g * .315, .10, 1.265), .038, .07, zinc, .01)
@piece('pump_a', 2.3, 4600, (1.1, IY, IZ, 0))
def _(c): pump(c, red, WHITE, RED, 'REGULAR', 1)
@piece('pump_b', 2.3, 4600, (-1.1, IY, IZ, 0))
def _(c): pump(c, wood(0xF3EAD2, 0xD8CAA6, 8, .5), 0xE2DCC9, BLUE, 'EXTRA', -1); [c.box((0, 0, z), (.645, .412, .030), BLUE, .010) for z in (.60, .70)]
GL_ = [(1.1, IY, IZ + 2.13, 0), (-1.1, IY, IZ + 2.13, 0)]
@glows('GasGlobeClay', 0xFFF4DE, 1.5, 1.5, 420, *GL_)
def _(c): c.ball((0, 0, 0), (.205, .115, .205), 0)
for n, q, col in (('globe_a', GL_[0], RED), ('globe_b', GL_[1], BLUE)):
    @piece(n, 1.5, 1100, q)
    def _(c, col=col):
        c.torus((0, 0, 0), .205, .034, col, axis=1); c.ball((0, 0, .235), (.10, .055, .025), snowy, .01)
        for f in (0, 180):
            with c.at((0, 0, 0), az=f): c.text('GAS', (0, -.112, 0), .115, col, .012)
@piece('service', 2.3, 4300, (0, IY, IZ, 0))
def _(c):   # the island's sign on its post, the windshield bucket, towels
    c.box((0, 0, -.02), (.08, .08, 2.1), zinc, .02); c.box((0, 0, 0), (.20, .20, .06), zinc, .02); c.box((0, 0, 1.77), (.74, .055, .64), WHITE, .025); snowcap(c, -.34, .34, -.03, .03, 2.40, .06, .03, .01, 9)
    for f in (0, 180):
        with c.at((0, 0, 0), az=f): c.box((0, -.026, 1.805), (.67, .02, .57), wood(GRN, GRN2, 8), .012); c.text('SELF SERVE', (0, -.038, 2.265), .066, WHITE, .008); c.text('ISLAND', (0, -.038, 2.115), .090, WHITE, .008); c.box((0, -.034, 1.84), (.61, .014, .15), RED, .006); c.text('NO SMOKING', (0, -.042, 1.947), .040, WHITE, .005); c.text('STOP MOTOR', (0, -.042, 1.880), .040, WHITE, .005)
    c.cup((0, -.17, .80), .135, .27, blue, .014, .110, fill=0x6E8EA2, level=.8); c.torus((0, -.17, 1.07), .135, .012, BLUE2); c.box((0, -.05, .95), (.06, .10, .05), zinc, .01); c.rod((.03, -.17, .90), (.17, -.20, 1.42), .015, 0x9A6238); c.box((.175, -.20, 1.41), (.24, .05, .05), blk, .015)
    c.box((0, .12, 1.18), (.30, .16, .32), blue, .03); c.box((0, .20, 1.22), (.20, .02, .045), WHITE, .008); c.box((.01, .205, 1.10), (.16, .012, .14), WHITE, .004)
@piece('trash', 1.7, 1100, (.50, IY + .22, IZ, 0))
def _(c): c.cyl((0, 0, 0), .165, .62, zinc, .02, r1=.185); [c.torus((0, 0, z), .176, .012, zinc) for z in (.18, .42)]; c.lathe([(0, .60), (.20, .60), (.20, .64), (.10, .72), (0, .73)], zinc, r=.010); c.rod((-.05, 0, .75), (.05, 0, .75), .014, zinc); c.ball((0, 0, .72), (.15, .15, .035), snowy, .03)
@piece('extinguisher', 1.5, 1000, (2.85, IY - .125, IZ + .50, 0))
def _(c): c.box((0, .0, .10), (.19, .05, .06), blk, .012); c.lathe([(0, 0), (.075, 0), (.08, .03), (.08, .36), (.035, .46), (.03, .50), (0, .50)], red, (0, -.09, 0), .010); c.box((.02, -.09, .51), (.13, .04, .03), blk, .010); c.line([(.04, -.10, .50), (.12, -.14, .42), (.11, -.15, .20)], .013, blk); c.box((0, -.172, .15), (.09, .012, .11), WHITE, .004)

# ---------------------------------------------------------------- the service bay
BX0, BX1, BZ, BZB = -9.8, -W2, 4.45, 4.22; BC, BW = (BX0 + BX1) / 2, BX1 - BX0; GD0, GD1, GDZ = -9.35, -6.05, 3.15; GB = slab_h((GD0 + GD1) / 2, -.1); GX = (GD0 + GD1) / 2
BAY = Walls(BW / 2, D, [(GD0 - BC - .02, GD1 - BC + .02, -1, GDZ)])
def bhide(x, y, z, n): return ((BAY.off(x, y) < -.02) & (z < BZ)) | (x > BW / 2 - .02)
@piece('blocks', 7, 9000, (BC, 0, 0, 0), vox=.0026, hide=bhide)
def _(c):   # painted block
    W_, H_ = .44, .22
    def relief(u, z): r = np.floor(z / H_); a, b = np.abs((u / W_ + .5 * r) % 1 - .5) * W_, np.abs(z / H_ % 1 - .5) * H_; return .034 - .020 * (1 - ss(np.minimum(W_ / 2 - a, H_ / 2 - b), .004, .030))
    BAY.skin(c, relief, lambda u, z: mix(paint(len(u), BLOCK_), BLOCK2, .15 + .55 * hash2(np.floor(u / W_ + .5 * np.floor(z / H_)), np.floor(z / H_))) * stone_tone_(u, z * 0, z, .6)[:, None], .38, lambda x, y: x * 0 + BZ - .5, BZ)
    BAY.skin(c, lambda u, z: .05 + 0 * u, lambda u, z: red(u, u * 0, z), -.22, lambda x, y: x * 0 + .43, .46)
@piece('bay_top', 7, 5200, (BC, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (x > BW / 2 - .02) | (x > BW / 2 - .25) & (y > .1) & (y < D - .1) & (z < BZ - .2))   # the garage's west wall is thin: the band came through it
def _(c):
    c.P(lambda x, y, z: soft([np.abs(BAY.off(x, y) + .02) - .07, np.abs(z - BZB) - .49], .04), red, BAY.box(BZB - .55, BZB + .55, .14), .01)
    c.P(lambda x, y, z: soft([np.abs(BAY.off(x, y) + .07) - .11, np.abs(z - BZ - .33) - .04], .05), white, BAY.box(BZ + .2, BZ + .45, .16), .02)
    for z in (-.42, .42): c.P(lambda x, y, z_, q=BZB + z: np.hypot(BAY.off(x, y) - .055, z_ - q) - .020, WHITE, BAY.box(BZB + z - .03, BZB + z + .03, .12), .004)
    c.P(lambda x, y, z: soft([np.abs(BAY.off(x, y) + .07) - .06, np.abs(z - BZ - .44 - .02 * noise(x, y, z * 0, 2.2)) - .02], .06), snowy, BAY.box(BZ + .33, BZ + .58, .10), .03)
    snowcap(c, -BW / 2 + .2, BW / 2, .2, D - .2, BZ + .02, .16, .05, .04, 1.4); icicles(c, -BW / 2, BW / 2, -.06, BZB - .48, .41, .06, .28, .034, 14)
@piece('service_name', 3.4, 4200, (GX, -.075, BZB, 0))
def _(c): c.text('SERVICE', (0, 0, .10), .43, WHITE, .035, 'slab'); c.text('TIRES - BATTERIES - LUBE', (0, 0, -.285), .115, WHITE, .022)
@piece('service_side', 3.4, 2400, (BX0 - .075, D / 2, BZB, -90))
def _(c): c.text('SERVICE', (0, 0, .02), .48, WHITE, .035, 'slab')
@piece('garage_case', 4, 1500, (GX, 0, GB, 0))
def _(c):
    w, h = GD1 - GD0, GDZ - GB
    for g in (-1, 1): c.box((g * (w / 2 + .075), .03, -.05), (.17, .26, h + .06), white, .035)
    c.box((0, .03, h - .02), (w + .34, .27, .18), white, .035); c.box((0, -.02, h + .15), (w + .44, .24, .06), white, .025); snowcap(c, -w / 2 - .18, w / 2 + .18, -.12, -.05, h + .205, .05, .025, .01, 8)
PH = (GDZ - GB) / 5
for k in range(5):
    @piece('gar%d' % k, 3, 1500, (GX, .25, GB + (k + .5) * PH, 0))
    def _(c, k=k):   # a section of the garage door, its own node: garage.gd runs it up the tracks
        w = GD1 - GD0 + .03; c.box((0, 0, -PH / 2 + .008), (w, .06, PH - .016), white, .018)
        for i in range(4):
            x = (i - 1.5) * w / 4
            for f in (-1, 1):
                if k == 3: c.box((x, f * .030, -.17), (.66, .024, .34), white, .012); c.box((x, f * .036, -.13), (.56, .020, .26), 0xFFDF9E, .006); c.box((x, f * .042, -.13), (.03, .020, .26), WHITE, .006)
                else: c.box((x, f * .030, -.19), (w / 4 - .12, .024, .38), wood(0xFBF6EA, 0xDDD4C2, 5, .5), .014)
        if k == 0: c.rod((-.13, -.075, -.02), (.13, -.075, -.02), .018, zinc); [c.rod((g * .13, -.02, -.02), (g * .13, -.075, -.02), .015, zinc) for g in (-1, 1)]
@piece('office', 2.6, 2000, (-5.15, -.03, 1.05, 0))
def _(c):
    w, h = 1.1, 1.4; c.box((0, -.03, .0), (w, .05, h), 0xF0CE92, .01)
    for g in (-1, 1): c.box((g * w / 2, -.06, -.02), (.13, .13, h + .06), white, .03)
    c.box((0, -.06, h - .05), (w + .16, .13, .14), white, .03); c.box((0, -.08, h + .07), (w + .36, .19, .07), white, .025); c.box((0, -.055, h * .52 - .03), (w, .08, .075), white, .02); c.box((0, -.055, 0), (.05, .07, h), white, .015); c.box((0, -.10, -.10), (w + .34, .24, .08), white, .03); snowcap(c, -w / 2 - .12, w / 2 + .12, -.21, -.09, -.03, .06, .03, .01, 9)
    for k in range(5): c.box((0, -.058, h - .16 - k * .085), (w - .12, .018, .060), 0xE8DCC0, .008)
for i, (x, n) in enumerate(((-5.5, 3), (-4.64, 2))):
    @piece('tires%d' % i, 2, 1300 * n, (x, -.55, slab_h(x, -.55), 0), block=True)
    def _(c, n=n):   # snow tyres, chunky treads
        for k in range(n):
            X, Z = .015 * (-1) ** k, .108 + k * .21
            def d(x, y, z, X=X, Z=Z): q = np.hypot(x - X, y); a = np.arctan2(y, x - X); return soft([np.abs(q - .29) - .115, np.abs(z - Z) - .098], .055) + .016 * ss(q, .385, .400) * ss(np.sin(a * 22 + 2.2 * np.sign(z - Z)), -.1, .3)
            c.P(d, rub, (X - .43, X + .43, -.43, .43, Z - .11, Z + .11), .003); c.torus((X, 0, Z + .092), .275, .008, WHITE if k == n - 1 else RUB2)
        c.P(lambda x, y, z, Z=n * .21: np.hypot(np.hypot(x, y) - .29, (z - Z) / .45) - .10 + .02 * np.sin(np.arctan2(y, x) * 3 + 1), snowy, (-.42, .42, -.42, .42, n * .21 - .05, n * .21 + .06), .02)
@piece('air', 1.7, 1700, (-9.62, -.45, slab_h(-9.62, -.45), 0), block=True)
def _(c):
    c.box((0, 0, 0), (.30, .28, .07), conc, .02); c.box((0, 0, 0), (.18, .17, 1.0), red, .03); c.box((0, 0, .96), (.26, .23, .29), red, .045); c.box((0, -.112, 1.07), (.18, .02, .10), WHITE, .008); c.text('AIR', (0, -.122, 1.12), .065, RED, .008); c.torus((0, -.10, 1.02), .024, .008, zinc, axis=1)
    for r, y in ((.15, -.115), (.165, -.145), (.14, -.165)): c.torus((0, y, .70), r, .019, rub, axis=1)
    c.box((0, -.10, .82), (.06, .13, .035), zinc, .01); c.ball((0, 0, 1.255), (.15, .14, .05), snowy, .04)

# ---------------------------------------------------------------- the west wall, the porch walk, the back
@piece('ice', 2.4, 2600, (W2 + .39, 1.25, 0, 90), block=True)
def _(c):
    c.box((0, 0, -.02), (1.32, .72, 1.14), white, .05); c.box((0, -.01, 1.10), (1.38, .78, .09), white, .035); c.text('ICE', (0, -.362, .60), .36, BLUE, .022); c.rod((-.58, -.362, .94), (.58, -.362, .94), .010, BLUE)
    for x, z in ((-.52, .30), (.52, .30), (-.52, .84), (.52, .84)): [c.rod((x - .055 * math.cos(a), -.366, z - .055 * math.sin(a)), (x + .055 * math.cos(a), -.366, z + .055 * math.sin(a)), .008, 0x8FC4E2) for a in (0, 1.05, 2.1)]
    c.rod((-.16, -.42, 1.04), (.16, -.42, 1.04), .020, zinc); snowcap(c, -.64, .64, -.34, .34, 1.18, .12, .05, .025, 4); icicles(c, -.6, .62, -.38, 1.11, .2, .02, .10, .016, 5)
@piece('firewood', 2.6, 4300, (W2 + .37, 3.0, 0, 90), block=True)
def _(c):
    b = grain(0x7A5236, 0x4E3420, 2, 40, .5)
    for x in (-.72, .72): [c.box((x, y, -.03), (.07, .07, 1.06), b, .015) for y in (-.27, .27)]
    for z in (.13, .60): c.box((0, 0, z), (1.50, .62, .045), grain(0x7A5236, 0x4E3420, 0, 40, .5), .012)
    c.box((-.29, .30, 1.38), (1.16, .05, .34), wood(0xF4E8CA, 0xDCC898), .02); c.text('FIREWOOD', (-.29, .268, 1.55), .145, 0x5A3A26, .012); rng = np.random.default_rng(6)
    for bx in (-.37, .37):
        for bz in (.18, .65):
            for i, (dx, dz) in enumerate(((-.15, .07), (0, .07), (.15, .07), (-.075, .195), (.075, .195), (0, .315))):
                r = .073 + rng.uniform(-.006, .006); x, z = bx + dx, bz + dz; c.rod((x, -.19, z), (x, .20, z), r, wood(0x7A5638, 0x4E3420, 20, .6), k=.004)
                c.P(lambda X, Y, Z, x=x, z=z, r=r: np.maximum(np.hypot(X - x, Z - z) - r * .9, np.abs(Y + .245) - .03), lambda X, Y, Z, x=x, z=z: mix(paint(len(X), 0xE2BE86), 0xB08148, .6 * ss(np.sin(np.hypot(X - x, Z - z) * 230), .2, .9)), (x - r, x + r, -.28, -.21, z - r, z + r), .004)
            rope(c, [(bx - .235, -.05, bz + .03), (bx - .20, -.05, bz + .20), (bx, -.05, bz + .40), (bx + .20, -.05, bz + .20), (bx + .235, -.05, bz + .03)], .012)
    for x in (-.36, .37): c.ball((x, 0, 1.055), (.27, .20, .045), snowy, .04)
@piece('bench', 2, 2000, (2.05, -.62, FL, 0), block=True)
def _(c): bench(c, 1.3, 0x9A6238, 0x6A3E20)
@piece('oil', 2, 3600, (-2.6, -.40, FL, 0), block=True)
def _(c):   # motor oil on three steps
    g_ = wood(GRN, GRN2, 10, .4)
    for x in (-.48, .48): c.rod((x, -.30, .02), (x, .20, 1.10), .018, g_); c.rod((x, .20, .0), (x, .20, 1.10), .018, g_); c.rod((x, -.30, .02), (x, .20, .02), .018, g_)
    for t in range(3):
        z, y = .22 + t * .30, -.22 + t * .14; c.box((0, y, z), (.98, .17, .03), g_, .010)
        for k in range(6):
            x = -.385 + k * .154; q = (0xD2493E, 0x3A6EA8, 0xE8BA44, 0x4E8E5A)[(k + t) % 4]; c.cyl((x, y, z + .03), .056, .155, lambda X, Y, Z, z=z, q=q: mix(paint(len(X), q), WHITE, ss(.030 - np.abs(Z - z - .105), 0, .004)), .008); c.torus((x, y, z + .183), .050, .006, zinc)
    c.box((0, .20, .98), (.66, .04, .22), wood(0xF4E8CA, 0xDCC898), .015); c.text('MOTOR OIL', (0, .176, 1.09), .090, RED, .010)
@piece('pop', 2, 2900, (3.45, -.46, FL, 0), block=True)
def _(c):   # new: a red pop cooler, two bottles left on its lid
    c.box((0, 0, .10), (.80, .52, .72), red, .06); c.box((0, 0, .79), (.84, .56, .10), white, .04)
    for x in (-.32, .32): [c.rod((x, y, 0), (x, y, .13), .028, zinc) for y in (-.18, .18)]
    c.box((0, -.262, .36), (.62, .022, .30), WHITE, .012); c.text('COLD', (0, -.274, .575), .100, RED, .010); c.text('POP', (0, -.274, .445), .110, BLUE, .010); c.box((.32, -.27, .70), (.07, .04, .09), zinc, .012)
    for x, y, q in ((-.24, -.05, 0x7A3A1E), (-.12, .06, 0x4E8E5A)): c.lathe([(0, 0), (.035, 0), (.037, .12), (.016, .19), (.016, .235), (0, .235)], q, (x, y, .89), .004); c.cyl((x, y, 1.125), .020, .014, RED, .004)
    c.ball((.18, .06, .90), (.19, .15, .04), snowy, .03)
@piece('jugs', 1.8, 2300, (-3.55, -.46, FL, 0), block=True)
def _(c):   # new: washer fluid, blue as the sky, stacked two high
    def jug(x, y, z): c.box((x, y, z), (.17, .12, .22), wood(0x4FA0D8, 0x2F74AC, 14, .4), .035); c.cyl((x - .035, y, z + .21), .026, .035, WHITE, .008); c.line([(x + .01, y, z + .21), (x + .05, y, z + .265), (x + .075, y, z + .19)], .014, 0x4FA0D8); c.box((x, y - .062, z + .05), (.11, .010, .09), WHITE, .004); c.ball((x, y - .068, z + .095), (.022, .006, .022), BLUE, .002)
    c.box((0, 0, 0), (.62, .34, .06), grain(0xB4875A, 0x80582F, 0, 50, .5), .012); [jug((k - 1) * .195, y, .055) for k in range(3) for y in (-.075, .075)]; c.box((0, 0, .275), (.58, .30, .02), 0xC39A66, .006); [jug((k - .5) * .21, -.02, .29) for k in range(2)]
@piece('snowman', 2, 2600, (5.05, -.70, slab_h(5.05, -.7), -18), block=True)
def _(c):   # new: the crew's snowman, in a Hollis cap, a dipstick for an arm
    c.ball((0, 0, .27), (.35, .34, .31), snowy, .02, .012, 9); c.ball((0, 0, .72), (.26, .25, .24), snowy, .02, .010, 9); c.ball((0, 0, 1.08), (.19, .185, .18), snowy, .02); s = stripes(BLUE, WHITE, .07); c.torus((0, 0, .925), .17, .045, s, flat=.9); c.rod((.10, -.17, .90), (.13, -.25, .64), .046, stripes(BLUE, WHITE, .07, 2), .052)
    for x in (-.065, .065): c.ball((x, -.165, 1.12), .021, 0x241D1A)
    c.rod((0, -.17, 1.07), (.02, -.35, 1.05), .030, 0xE8822E, .006); [c.ball((x, -.172 + .02 * abs(x) * 10, 1.0 - .018 + abs(x) * .22), .011, 0x241D1A) for x in (-.07, -.035, 0, .035, .07)]; [c.ball((0, -.245 + .01 * k, .80 - .11 * k), .022, 0x241D1A) for k in range(3)]
    c.lathe([(0, 1.17), (.20, 1.17), (.19, 1.26), (.11, 1.33), (0, 1.35)], red, r=.012); c.P(lambda x, y, z: soft([np.hypot(x, y + .13) - .16, np.abs(z - 1.185) - .006], .012), red, (-.18, .18, -.31, .05, 1.16, 1.21), .01); c.ball((0, -.185, 1.255), (.052, .02, .040), WHITE, .006); c.ball((0, -.203, 1.255), .018, LEAFC, .003)
    c.rod((-.22, 0, .76), (-.55, -.10, 1.02), .016, 0x5E3A22); c.rod((-.45, -.07, .94), (-.50, -.05, 1.08), .011, 0x5E3A22); c.rod((.22, -.02, .76), (.52, -.12, .60), .016, 0x5E3A22); c.box((.55, -.13, .46), (.10, .10, .17), red, .02); c.line([(.52, -.13, .62), (.55, -.13, .68), (.59, -.13, .62)], .010, zinc)
@piece('back', 2.8, 3000, (2.5, D, 0, 180))
def _(c):   # the back door, its stoop, two bins
    q = wood(0x3F6B4A, 0x28472F, 7, .5); c.box((0, -.03, FL), (.92, .08, 2.15), q, .02); [c.box((x, -.075, FL + z), (.32, .03, h), q, .014) for x in (-.2, .2) for z, h in ((.18, .70), (1.05, .85))]; c.ball((-.36, -.10, FL + 1.0), .035, BRASS)
    for g in (-1, 1): c.box((g * .52, -.05, FL - .02), (.13, .13, 2.24), white, .03)
    c.box((0, -.05, FL + 2.16), (1.20, .14, .14), white, .03); c.box((0, -.45, -.15), (1.4, .9, .29), conc, .04); c.ball((-.4, -.65, .13), (.27, .18, .045), snowy, .03); c.ball((.45, -.60, .13), (.24, .2, .04), snowy, .03)
    for x in (-1.05, -1.62): c.cyl((x, -.42, 0), .235, .72, q, .03, r1=.255); c.lathe([(0, .71), (.28, .71), (.28, .745), (.14, .80), (0, .81)], q, (x, -.42, 0), .010); c.ball((x, -.42, .81), (.21, .21, .05), snowy, .04)

# ---------------------------------------------------------------- the pole sign by the road
PX, PY = 5.95, -7.0; PZ = slab_h(PX, PY); DZ, AZ = PZ + 6.6, PZ + 5.25
@piece('pole', 5, 3000, (PX, PY, PZ, 0))
def _(c):
    c.cyl((0, 0, -.30), .31, .86, yel, .04); c.rod((0, 0, .5), (0, 0, 5.75), .085, zinc, .072); c.ball((0, 0, .57), (.27, .27, .06), snowy, .05)
    c.rod((0, -.12, 5.25), (0, 1.20, 5.25), .035, zinc); c.rod((0, .05, 4.80), (0, .60, 5.22), .024, zinc); c.box((0, .62, 5.283), (.08, 1.1, .035), snowy, .017, .01, .006)
    for y in (.30, 1.05): c.rod((0, y, 5.23), (0, y, 5.00), .012, IRON)
@piece('sign', 3, 3800, (PX, PY, DZ, 0))
def _(c):
    c.P(lambda x, y, z: np.maximum(soft([np.hypot(y, z) - .80, np.abs(x) - .055], .035), .70 - np.hypot(y, z) - 9 * (np.abs(x) < .045)), red, (-.1, .1, -.86, .86, -.86, .86), .004); c.torus((0, 0, 0), .83, .035, zinc, axis=0)
    for a in (90, -90):
        with c.at((0, 0, 0), az=a): leaf(c, (0, -.085, .15), .36, LEAFC, .035); c.text('HOLLIS', (0, -.080, -.37), .175, RED, .018, 'slab')
    c.P(lambda x, y, z: soft([np.abs(np.hypot(y, z) - .885) - .02, np.abs(x) - .05, .50 + .04 * np.sin(y * 8) - z], .03), snowy, (-.09, .09, -.75, .75, .42, .96), .02)
@glows('GasSignFaceClay', 0xF6EEDC, 1.1, 3, 420, (PX, PY, DZ, 0))
def _(c): c.P(lambda x, y, z: soft([np.hypot(y, z) - .70, np.abs(x) - .060], .012), 0, (-.09, .09, -.74, .74, -.74, .74), .002)
@piece('hanger', 2.2, 1900, (PX, PY + .68, AZ - .48, 0))
def _(c):
    c.box((0, 0, -.27), (.09, 1.06, .54), red, .025); c.box((0, 0, .265), (.10, .98, .05), snowy, .024, .01, .008)
    for a in (90, -90):
        with c.at((0, 0, 0), az=a): c.box((0, -.045, -.22), (.94, .02, .44), wood(0xF4E8CA, 0xDCC898), .010); c.text('GAS', (0, -.057, 0), .28, RED, .014, 'slab')
HEAPS = [(6.45 + .15 * math.sin(k), y, slab_h(6.4, y) - .05, 80 + 13 * k, 1 + .12 * (k % 3)) for k, y in enumerate((-5.4, -4.1, -2.8, -1.5, -.4))] + [(-10.6 - .15 * math.sin(k), y, 0, 95 - 11 * k, 1 + .1 * (k % 3)) for k, y in enumerate((-5.8, -4.5, -3.2, -1.9, -.7))]
@piece('heap', 3, 420, *HEAPS)
def _(c): c.P(lambda x, y, z: smin(smin(ell(x, y, z, (0, 0, .02), (.62, .48, .36)), ell(x, y, z, (.45, .1, .0), (.42, .36, .26)), .15), ell(x, y, z, (-.42, -.08, 0), (.44, .38, .28)), .15) - .035 * noise(x, y, z, 5), snowy, (-.95, .95, -.58, .58, -.10, .46), .03)
DRIFTS = [(W2 + .3, 5.3, 0, 90), (-3.0, D + .3, 0, 180), (.6, D + .3, 0, 180), (-7.6, D + .3, 0, 180), (BX0 - .3, 2.4, 0, -90), (BX0 - .3, 5.2, 0, -90)]
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
def solids(): return drift_solids('GasDrifts-colonly', DRIFTS)
VIEWS = {'front': ((-1.6, -14, 3.6), (-1.6, 0, 3.0)), 'left': ((-13, -9.5, 4.5), (-3, 0, 2.6)), 'right': ((11, -9.0, 3.6), (1.0, -1, 2.8)), 'pumps': ((.4, -6.4, 1.8), (0, -3.2, 1.6)), 'store': ((.9, -2.6, 1.7), (.6, 0, 1.6)),
    'walk': ((-2.2, -2.6, 1.5), (-3.0, 0, .9)), 'bay': ((-7.0, -5.0, 2.0), (-7.0, 0, 2.2)), 'up': ((0, -7.5, 6.2), (0, 0, 5.2)), 'west': ((8.2, -.2, 1.9), (4.2, 1.8, .9)), 'pole': ((9.5, -9.4, 6.4), (5.95, -6.8, 6.0)), 'pump': ((1.8, -5.0, 1.9), (1.1, -3.2, 1.6)), 'back': ((7, 16, 6), (-1, 4, 2.5))}
if __name__ == '__main__':
    OUTSIDE.build('clay_gas', solids=solids, views=VIEWS, movers={'gar%d' % k: 'NoColGarPanel%d' % k for k in range(5)},
        door=((DHN, .03, 0), (DHN + .11, .022, FL + .55), (-DHN - .11, .038, FL + 1.99), (DHN + .01, -.01, FL + .01), (-DHN - .01, .07, FL + 2.13)))
