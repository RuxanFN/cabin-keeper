"""
Pixel Pines Arcade's outside in clay: soft corrugated blue walls with a peak over the door, big dark-framed windows, the neon
marquee between its pink pylons under the purple arch, neon corner posts, and pixel pines on the roof. The colliders, the clear
glass and the paved court are arcade.py's, on the same measurements; clay_shop.py explains how a building in clay is built.
    blender -b --factory-startup --python blender/build_arcade.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

BLUE, BLUE2, TRIM, TRIM2, FRAME, PINK, PINK2, PURP, PURP2, NAVY, NAVY2 = 0x3F80C4, 0x28588E, 0xE2E5EA, 0xB4BAC4, 0x2E3038, 0xE4609F, 0xB03A78, 0x7A48BC, 0x502C86, 0x262E62, 0x181C42
CONC, CONC2, CHROME, INK = 0x8E8B87, 0x6C6966, 0xC8CED6, 0x1C1A24
N_PURP, N_PINK, N_TEAL, N_WHITE, N_RED, N_YEL, N_GREEN = 0xB04CFF, 0xFF4FB0, 0x3FF0E0, 0xEAF4FF, 0xFF4030, 0xFFD040, 0x5CF07A
X2, D, T, FL = 8.0, 12.0, .22, .35                          # arcade_bld's
RZ = FL + 4.1; TOP = RZ + .55                               # the roof, the parapet's top
WIN = [(-6.9, -1.3, FL + .55, FL + 2.75), (1.3, 6.9, FL + .55, FL + 2.75)]; DR = (-.7, .7, FL, FL + 2.5)
peak = lambda x: TOP + np.maximum(0, 1 - np.abs(x) / 4.6) * 1.1
MY, PX, PT = -1.55, 2.6, FL + 4.3; MZ0, MZ1, MH = FL + 2.75, FL + 4.15, 2.75; MZ, MR = (MZ0 + MZ1) / 2, (MZ1 - MZ0) / 2
OUTSIDE = Shop('ArcadeOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
blue, trim, pink, purp, navy, conc, dark = wood(BLUE, BLUE2, 3, .4), wood(TRIM, TRIM2, 6, .4), wood(PINK, PINK2, 5, .45), wood(PURP, PURP2, 5, .45), wood(NAVY, NAVY2, 5, .5), stony(CONC, CONC2, 6, .5), wood(FRAME, 0x1E1F26, 7, .5)
def neon(name, col, S, tris, *places, power=3.0): return glows('Arc' + name, col, power, S, tris, *places)

# ---------------------------------------------------------------- the shell
P_ = .20   # the corrugation's pitch
def tin(c, x0, x1, top, z1, cut=None):   # corrugated metal facing -Y, in sheets that lap every 2 m
    lap = lambda x: ss(np.abs((x / 2 + .5) % 1 - .5) * 2, .0, .03)
    c.P(lambda x, y, z: np.maximum(smax(np.maximum(-y - .030 - .026 * np.cos(x / P_ * tau) + .008 * (1 - lap(x)), y - .05), np.maximum(np.maximum(x0 - x, x - x1), np.maximum(.22 - z, z - top(x))), .012), cut(x, z) if cut else -9), lambda x, y, z: mix(blue(x, y, z), 0x9CC4EA, .35 * ss(np.cos(x / P_ * tau), .3, 1)), (x0, x1, -.07, .06, .2, z1), .004)
    for x in np.arange(math.ceil(x0), x1 + .01, 1.0):
        for z in (.75, 2.6, 4.5):
            if cut is None or cut(np.array([x]), np.array([z]))[0] < -.1: c.ball((x, -.062, z), (.030, .016, .030), TRIM2)
SHEETS = [(g * X2, 2 + 4 * k, 0, g * 90) for g in (-1, 1) for k in range(3)] + [(-6 + 4 * k, D, 0, 180) for k in range(4)]
@piece('tin', 4.6, 2600, *SHEETS, vox=.0026, hide=lambda x, y, z, n: y > .02)
def _(c): tin(c, -2.02, 2.02, lambda x: TOP, TOP)
@piece('front', 8, 9000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > .03)
def _(c): tin(c, -X2, X2, peak, TOP + 1.1, lambda x, z: np.max(np.stack([np.minimum(np.minimum(x - a, b - x), np.minimum(z - z0, z1 - z)) for a, b, z0, z1 in [(a, b, .1, z1) for a, b, _, z1 in WIN] + [(DR[0], DR[1], .1, DR[3])]]), 0))
@piece('back_peak', 5, 500, (0, .06, 0, 0), hide=lambda x, y, z, n: (y < 0) | (z < RZ))
def _(c): c.slab([(-4.6, RZ - .1), (4.6, RZ - .1), (4.6, TOP), (0, TOP + 1.1), (-4.6, TOP)], .10, blue, (0, .05, 0), .01)
for n, h, at in (('plinth', 3.02, [(g * X2, y, 0, g * 90) for g in (-1, 1) for y in (3, 9)]), ('plinth_back', 4.02, [(-4, D, 0, 180), (4, D, 0, 180)]), ('plinth_front', 3.60, [(g * 4.42, 0, 0, 0) for g in (-1, 1)])):
    @piece(n, 5, 600, *at, hide=lambda x, y, z, n: y > -.01)
    def _(c, h=h): c.P(lambda x, y, z: soft([np.abs(x) - h, np.abs(y) - .055, np.abs(z - .02) - .24], .03) + .006 * (1 - ss(np.abs((x + 1) % 2 - 1), 0, .03)), conc, (-h - .04, h + .04, -.1, .05, -.25, .32), .006)
@piece('cap', 8.4, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):   # the flashing round the parapet and up the peak, snow along it
    W = [((g * X2, D / 2, TOP), (0, 0, 90), D + .3) for g in (-1, 1)] + [((0, D, TOP), (0, 0, 0), 2 * X2 + .3)] + [((g * (X2 + 4.6) / 2, .02, TOP), (0, 0, 0), X2 - 4.6 + .3) for g in (-1, 1)] + [((g * 2.3, .02, TOP + .55), (0, g * 13.45, 0), math.hypot(4.6, 1.1) + .10) for g in (-1, 1)]
    for at, (ax, ay, az), L in W:
        with c.at(at, ax, ay, az): c.box((0, 0, -.02), (L, .34, .13), trim, .035); c.P(lambda x, y, z, L=L: rbox(x, y, z, (0, 0, .14), (L / 2 - .02, .15, .05), .05) - .022 * noise(x + at[0], y + at[1], z * 0, 2.3), snowy, (-L / 2 - .05, L / 2 + .05, -.22, .22, .06, .25), .02)
    icicles(c, -X2 + .2, -4.8, -.17, TOP, .27, .08, .30, .030, 5); icicles(c, 4.9, X2 - .1, -.17, TOP, .27, .08, .30, .030, 6)
@piece('roof', 9, 1500, (0, D / 2, RZ, 0), hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c): c.P(lambda x, y, z: soft([np.abs(x) - X2 + .12, np.abs(y) - D / 2 + .12, np.abs(z - .1) - .14], .05) - .05 * noise(x, y, z * 0, .8), snowy, (-X2, X2, -D / 2, D / 2, -.05, .36), .02)
PIX = ("0001000", "0011100", "0111110", "0011100", "0111110", "1111111", "0111110", "1111111", "0001000", "0001000")
def pixels(c, rows, s, cols, y=0, d=None):   # a picture in cubes, its bottom middle on the origin
    n = len(rows)
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != '0': c.box(((i - (len(r) - 1) / 2) * s, y, (n - 1 - j) * s), (s * .97, d or s * 1.6, s * .97), cols(i, j, ch), s * .16, .002)
@piece('pixel_pine', 3, 3600, (-6.3, .25, TOP + .10, 0, .8), (6.3, .25, TOP + .10, 0, .8), vox=.0026)
def _(c):   # new: the pixel pines themselves, snow on their steps
    pixels(c, PIX, .20, lambda i, j, ch: 0x7A5232 if j > 7 else (0x3FA05E, 0x348A50, 0x4CB26C)[(i * 2 + j) % 3])
    for i, j in ((3, 0), (2, 1), (4, 1), (1, 2), (5, 2), (1, 4), (5, 4), (0, 5), (6, 5), (0, 7), (6, 7)): c.box(((i - 3) * .20, 0, (9 - j) * .20 + .17), (.20, .33, .07), snowy, .025)

# ---------------------------------------------------------------- the storefront
@piece('window', 5.6, 4600, *[((a + b) / 2, 0, 0, 0) for a, b, _, _ in WIN], vox=.0026)
def _(c):
    w, z0, z1 = 5.6, FL + .55, FL + 2.75; c.box((0, .02, .22), (w + .02, .10, z0 - .22), navy, .02)
    for k in range(4): c.box((w * ((k + .5) / 4 - .5), -.035, .36), (w / 4 - .16, .04, z0 - .48), wood(NAVY, 0x3A4688, 5, .5), .02)
    for k in range(5): c.box((w * (k / 4 - .5), .06, z0 - .02), (.11, .24, z1 - z0 + .04), dark, .025)
    for z, h, t in ((z0 - .06, .13, .30), (z1 - .08, .15, .28), (z1 - .60, .075, .22)): c.box((0, .06, z), (w + .16, t, h), dark, .025)
    snowcap(c, -w / 2, w / 2, -.12, -.01, z0 + .06, .06, .025, .012, 6); c.box((0, -.04, z1 + .06), (w + .24, .16, .08), trim, .025)
@neon('Blue', N_TEAL, 5.6, 240, *[((a + b) / 2, 0, 0, 0) for a, b, _, _ in WIN], power=2.2)
def _(c): c.rod((-2.74, -.13, FL + 2.75 + .02), (2.74, -.13, FL + 2.75 + .02), .024, 0)
@piece('doorcase', 3, 900, (0, 0, 0, 0))
def _(c):
    for g in (-1, 1): c.box((g * .76, .05, .12), (.14, .28, DR[3] - .08), dark, .03)
    c.box((0, .05, DR[3] - .02), (1.66, .28, .15), dark, .03); c.box((0, .10, FL - .06), (1.4, .30, .07), trim, .015)
@piece('door', 2.6, 1500, (0, T / 2, FL + .01, 0), vox=.0026)
def _(c):
    w, h = 1.37, 2.46
    for g in (-1, 1): c.box((g * (w / 2 - .055), 0, 0), (.11, .07, h), dark, .022)
    c.box((0, 0, 0), (w, .068, .20), dark, .022); c.box((0, 0, h - .13), (w, .068, .13), dark, .022)
    for y in (-1, 1): c.rod((-w / 2 + .12, y * .075, 1.05), (w / 2 - .12, y * .075, 1.05), .024, CHROME); [c.rod((g * (w / 2 - .12), 0, 1.05), (g * (w / 2 - .12), y * .075, 1.05), .017, CHROME) for g in (-1, 1)]
    c.box((0, -.018, 1.38), (.52, .02, .19), pink, .02); c.text('PUSH', (0, -.030, 1.475), .105, CREAM, .010)
def signboard(c, w, h): c.box((0, 0, -h / 2), (w, .05, h), INK, .03); [c.rod((g * w * .4, 0, h / 2 - .02), (g * w * .4, 0, h / 2 + .30), .008, INK) for g in (-1, 1)]
@piece('open_board', 2, 400, (-4.0, .42, FL + 1.80, 0), (4.0, .42, FL + 1.80, 0, 1.0))
def _(c): signboard(c, 1.7, .56)
@neon('Red', N_RED, 2, 520, (-4.0, .42, FL + 1.80, 0), power=2.4)
def _(c): c.text('OPEN', (0, -.026, 0), .34, 0, .025)
@neon('Yellow', N_YEL, 2, 700, (4.0, .42, FL + 1.80, 0), power=2.0)
def _(c): c.text('PRIZES', (0, -.026, 0), .29, 0, .025)

# ---------------------------------------------------------------- the marquee
@piece('pylon', 4, 1500, (0, MY, 0, 0), vox=.0026)
def _(c):   # two, leaning out as they rise
    for g in (-1, 1):
        cx = lambda z, g=g: g * (PX + z / PT * .25); c.P(lambda x, y, z, cx=cx: soft([np.abs(x - cx(z)) - .20 - .14 * z / PT + .03, np.abs(y) - .22 - .08 * z / PT + .03, np.abs(z - PT / 2) - PT / 2 + .03], .03), pink, (min(cx(0), cx(PT)) - .36, max(cx(0), cx(PT)) + .36, -.32, .32, 0, PT), .01)
        c.box((g * PX, 0, 0), (.62, .66, .16), dark, .035); c.ball((g * (PX + .05), -.25, .05), (.42, .22, .10), snowy, .05)
        for k in range(6): z = .55 + .42 * k; x = cx(z); c.ball((x, -.24 - .08 * z / PT, z), (.075, .045, .075), PINK2, .012)
@neon('Bulb', 0xFFE6B0, 4, 420, (0, MY, 0, 0), power=2.4)
def _(c): [c.ball((g * (PX + (.55 + .42 * k) / PT * .25), -.285 - .08 * (.55 + .42 * k) / PT, .55 + .42 * k), .050, 0) for g in (-1, 1) for k in range(6)]
stad = lambda x, z: np.hypot(np.maximum(np.abs(x) - MH, 0), z - MZ) - MR
@piece('marquee', 6.4, 3600, (0, MY, 0, 0), vox=.0026)
def _(c):
    c.P(lambda x, y, z: soft([stad(x, z) + .04, np.abs(y) - .16], .04), navy, (-MH - MR - .01, MH + MR + .01, -.21, .21, MZ0 - .01, MZ1 + .01), .01)
    c.P(lambda x, y, z: soft([np.abs(stad(x, z) + .03) - .04, np.abs(y) - .21], .025), purp, (-MH - MR - .06, MH + MR + .06, -.25, .25, MZ0 - .05, MZ1 + .05), .01)
    c.text('ARCADE', (0, -.20, MZ + .27), .66, 0x4A5AA8, .025, k=.03); snowcap(c, -2.5, 2.5, -.16, .16, MZ1 + .02, .15, .07, .03, 3)
@neon('White', N_WHITE, 6.4, 1500, (0, MY, 0, 0), power=1.1)
def _(c): c.text('ARCADE', (0, -.225, MZ + .27), .60, 0, .050)
@neon('Pink', N_PINK, 6.4, 1700, (0, MY, 0, 0), power=1.5)
def _(c): c.text('PIXEL PINES', (0, -.20, MZ - .32), .31, 0, .045)
@neon('Teal', N_TEAL, 6.4, 500, (0, MY, 0, 0), power=2.4)
def _(c):
    for z in (MZ - .58, MZ - .07): h = MH + math.sqrt(max((MR - .07) ** 2 - (z - MZ) ** 2, 0)) - .13; c.rod((-h, -.215, z), (h, -.215, z), .022, 0)
arc_pt = lambda t, r=0: ((PX + .25 - r) * math.cos(t), PT + (1.75 - r) * math.sin(t))
@piece('arch', 6.4, 2600, (0, MY, 0, 0), vox=.0026)
def _(c):
    q = [arc_pt(t) for t in np.linspace(0, pi, 41)]; i_ = [arc_pt(t, .19) for t in np.linspace(0, pi, 41)]; o_ = [arc_pt(t, -.19) for t in np.linspace(0, pi, 41)]
    c.slab(o_ + i_[::-1], .36, purp, (0, 0, 0), .035)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x / (PX + .44), (z - PT) / 1.94) - 1.02) * 1.94 - .06 - .02 * noise(x, y * 0, z, 4), np.maximum(np.abs(y) - .15, PT + 1.05 + .15 * np.sin(x * 3) - z), .06), snowy, (-3, 3, -.2, .2, PT + .8, PT + 2.2), .02)
@neon('Purple', N_PURP, 6.4, 1500, (0, MY, 0, 0), power=2.4)
def _(c): c.line([(x, -.215, z) for x, z in (arc_pt(t) for t in np.linspace(.03, pi - .03, 30))], .042, 0, n=2)
@piece('heart', 2.4, 1700, (0, MY - .02, PT + .02, 0), vox=.0026)
def _(c):   # new: a pixel heart under the arch, one life left
    G = ("0110001100", "1111011110", "1231111110", "1311111110", "1111111110", "0111111100", "0011111000", "0001110000", "0000100000")
    pixels(c, [r[:9] for r in G], .125, lambda i, j, ch: {'1': (0xE8425A, 0xDA364E)[(i + j) % 2], '2': 0xFFF2F0, '3': 0xF9A0A8}[ch], 0, .24); c.box((0, 0, -.12), (.10, .10, .14), IRON, .02)

# ---------------------------------------------------------------- neon corner posts
@piece('corner', 4, 1700, *[(g * (X2 - .1), -.2, 0, 0) for g in (-1, 1)], vox=.0026)
def _(c): c.box((0, 0, 0), (.64, .52, 4.72), navy, .05); c.box((0, 0, 4.68), (.78, .66, .13), trim, .035); c.box((0, 0, 0), (.74, .62, .22), conc, .035); snowcap(c, -.33, .33, -.27, .27, 4.80, .16, .07, .02, 6)
@neon('Teal', N_TEAL, 4, 620, *[(g * (X2 - .1), -.2, 0, 0) for g in (-1, 1)], power=2.4)
def _(c):
    for z in np.arange(.55, 4.5, .36): c.line([(-.345, .16, z), (-.345, -.20, z), (-.28, -.275, z), (.28, -.275, z), (.345, -.20, z), (.345, .16, z)], .024, 0, n=2)

# ---------------------------------------------------------------- out front
@piece('bench', 2.4, 2200, (-4.8, -1.0, 0, 0), (4.8, -1.0, 0, 0), block=True)
def _(c):
    for k in range(3): c.box((0, -.15 + k * .15, .43), (1.62, .135, .05), purp, .02)
    for k in range(2): c.box((0, .225 + .015 * k, .60 + k * .17), (1.62, .05, .14), purp, .02)
    for g in (-1, 1): c.line([(g * .68, -.18, .0), (g * .68, -.16, .40), (g * .68, .16, .40), (g * .68, .27, .90)], .032, FRAME, n=4); c.rod((g * .68, .20, .0), (g * .68, .14, .40), .032, FRAME)
    snowcap(c, -.72, -.05, -.20, .16, .475, .09, .04, .016, 6); snowcap(c, .30, .74, -.18, .14, .475, .07, .03, .014, 7)
@piece('bin', 1.8, 1500, (6.7, -1.0, 0, 0), block=True)
def _(c): c.lathe([(0, 0), (.23, 0), (.26, .78), (.22, .78), (0, .70)], lambda x, y, z: mix(paint(len(x), FRAME), 0x54586A, ss(np.sin(np.arctan2(y, x) * 12), -.1, .4)), r=.012); c.torus((0, 0, .80), .262, .030, pink); c.lathe([(0, .82), (.27, .82), (.24, .92), (.12, 1.00), (0, 1.01)], pink, r=.012); c.box((0, -.21, .84), (.22, .10, .09), INK, .02); c.ball((0, 0, 1.01), (.21, .21, .07), snowy, .03)
@piece('joystick', 2.4, 1900, (-6.75, -1.1, 0, 10), block=True)
def _(c):   # new: a joystick as tall as a child, for photos
    c.box((0, 0, 0), (.92, .72, .34), navy, .07); c.box((0, 0, .30), (.84, .64, .05), wood(PURP, PURP2), .025); c.lathe([(0, .33), (.20, .33), (.17, .41), (.07, .46), (0, .46)], INK, (-.14, .02, 0), .014); c.rod((-.14, .02, .42), (-.09, -.02, 1.08), .042, CHROME, k=.01); c.ball((-.085, -.02, 1.20), .185, wood(0xE0403A, 0xA82822, 6)); c.ball((-.15, -.12, 1.29), (.045, .03, .04), 0xF6A09A, .02)
    for x, y, q in ((.18, -.14, N_YEL), (.32, .04, 0x3EC0B4)): c.cyl((x, y, .33), .075, .05, INK, .012); c.cyl((x, y, .36), .058, .055, q, .02)
    c.ball((-.10, .06, 1.375), (.12, .11, .045), snowy, .03); c.ball((.30, .24, .35), (.17, .10, .05), snowy, .03); c.ball((-.42, -.36, .03), (.24, .14, .07), snowy, .04)
@piece('board', 1.6, 2600, (3.55, -2.55, 0, 12), block=True)
def _(c): chalkboard(c, (('HIGH SCORE', .70, .056, 0xF7D060), ('OTTO 9,850', .57, .054, 0xF4F0E4), ('PIP 9,840', .46, .054, 0x8CE0D4), ('BEAT IT?', .27, .064, 0xF080B4)), None, (PURP, PURP2))
@piece('pine', 2, 2600, (-3.75, -.62, 0, 0, 1.1), (3.75, -.62, 0, 70, 1.1), block=True)
def _(c):   # new: little firs in pink tubs, coloured bulbs on them
    pot(c, PINK, PINK2, .16, .34); c.ball((0, 0, .31), (.19, .19, .04), SOIL); rng = np.random.default_rng(5); c.lathe([(0, .36), (.23, .42), (0, 1.12)], GREEN2, r=.01)
    for i in range(230): f = rng.uniform(0, 1) ** 1.3; a = rng.uniform(0, tau); R = .25 * (1 - f) + .012; z = .44 + .72 * f; c.rod((R * .7 * math.cos(a), R * .7 * math.sin(a), z + .02), ((R + .055) * math.cos(a), (R + .055) * math.sin(a), z - .03), .021, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
    for i in range(20): f = i / 20; a = i * 2.4; R = .27 * (1 - f) + .045; c.ball((R * math.cos(a), R * math.sin(a), .46 + .68 * f), .026, (N_YEL, 0xE0403A, 0x3EC0B4, N_PINK)[i % 4], .003)
    c.box((0, 0, 1.17), (.12, .05, .12), 0xF7C840, .02)
DRIFTS = [(g * (X2 + .3), y, 0, g * 90, 1.2) for g in (-1, 1) for y in (1.6, 5.0, 9.3)] + [(x, D + .3, 0, 180, 1.2) for x in (-5.4, -1.2, 2.4, 6.0)]
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
VIEWS = {'front': ((0, -15, 3.4), (0, 0, 3.2)), 'left': ((-12, -10.5, 4.6), (-1, 0, 2.8)), 'right': ((13, -9, 4.4), (1, 1, 2.8)), 'door': ((.6, -5.2, 1.7), (0, 0, 2.2)), 'name': ((-2.2, -6.0, 4.0), (0, -1.5, 4.4)), 'window': ((-3.4, -4.0, 1.7), (-4.6, 0, 1.6)),
    'yard': ((-5.2, -4.4, 1.6), (-6.8, -.6, 1.0)), 'yard2': ((4.6, -5.2, 1.7), (4.8, -.8, 1.0)), 'corner': ((9.6, -3.6, 5.4), (6.6, 0, 5.0)), 'back': ((-12, 20, 6), (0, 11, 2.4))}
if __name__ == '__main__':
    x = DR[0] + .01; OUTSIDE.build('clay_arcade', door=((x, T / 2, FL), (x + .10, T / 2 - .01, FL + .20), (x + 1.28, T / 2 + .01, FL + 2.34), (x, T / 2 - .035, FL), (x + 1.38, T / 2 + .035, FL + 2.47)), views=VIEWS)
