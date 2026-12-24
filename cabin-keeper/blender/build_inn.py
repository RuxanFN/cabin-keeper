"""
The town inn (for sale) in clay, outside: barn-red clapboards, fish-scale gables, three dormers and a cupola on a snowy roof, two fieldstone
chimneys, the long porch with its garland, rockers, a sled, a woodpile. The window glass, the colliders and the porch light are
build_town.py's Town_inn, on the same measurements; clay_shop.py explains how a building is built.
    blender -b --factory-startup --python blender/build_inn.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

X2, D, IH, RISE, OV, FL = 6.0, 9.0, 6.0, 2.6, .4, .32
PA = math.atan2(RISE, D / 2); PITCH = math.degrees(PA); T = math.tan(PA); EZ = IH - OV * T
RED, RED2, RED3, TRIM, GREEN_, ROOFC = 0x8E3B32, 0x6C2A24, 0xA5493D, 0xEFE3C8, 0x3E5A44, (0x4A352D, 0x3A2A24, 0x5C443A)
cream, green, oak = wood(TRIM, 0xD6C8A8, 7, .35), wood(GREEN_, 0x2C4232, 9, .5), lambda ax=0: grain(0x7E583A, 0x563820, ax, 34, .5)
FRONT = [(x, 1.55, 1.4) for x in (-4.4, -2.3, 2.3, 4.4)] + [(x, 4.55, 1.2) for x in (-4.4, -2.2, 0.0, 2.2, 4.4)]      # window middles (u, z) and heights; all 1 m wide
SIDES = [(y, z, h) for y in (2.6, 6.4) for z, h in ((1.55, 1.4), (4.55, 1.2))]
PLACES = {h: [(x, 0, z - h / 2, 0) for x, z, q in FRONT if q == h] + [(g * X2, y, z - h / 2, 90 * g) for g in (-1, 1) for y, z, q in SIDES if q == h] for h in (1.4, 1.2)}
WALL = Walls(X2, D, [(x - .5, x + .5, z - h / 2, z + h / 2) for x, z, h in FRONT] + [(-.85, .85, .02, 2.63)], [(g, y - .5, y + .5, z - h / 2, z + h / 2) for g in (-1, 1) for y, z, h in SIDES])
top = lambda x, y: IH + np.where(np.abs(x) > X2 - .3, np.maximum(D / 2 - np.abs(y - D / 2), 0) * T, 0) + .02
INN = Shop('Inn'); piece, glows = INN.piece, INN.glows

# ---------------------------------------------------------------- the body
@piece('siding', 9, 15000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden())
def _(c): WALL.boards(c, RED, RED2, RED3, FL, lambda x, y: np.minimum(top(x, y), IH + .12), IH + .12)
def scale(u, z): r = np.floor(z / .19); q = u / .25 + .5 * (r % 2); s = np.abs(q % 1 - .5) * 2; t = z / .19 - r - .62 * (1 - np.sqrt(np.maximum(1 - s ** 2, 0))); return np.where(t > 0, .052 - .034 * np.clip(t, 0, 1), .012), hash2(np.floor(q), r)
@piece('scales', 6, 9000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden())
def _(c): WALL.skin(c, lambda u, z: scale(u, z)[0], lambda u, z: (lambda s: mix(pick((RED, 0x7C3129, 0x9B443A), s[1]), 0x4E1E1A, .8 * (s[0] < .014)))(scale(u, z)), IH + .10, top, IH + RISE + .02, .006)
@piece('footing', 8, 5200, (0, 0, 0, 0), vox=.0028, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, FL, z0=-.4)
@piece('trim', 9, 4200, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.03)
def _(c):
    for g in (-1, 1):
        for y in (.05, D - .05): c.box((g * (X2 - .05), y, FL - .03), (.27, .27, IH - FL + .05), cream, .04)
        for z, h in ((FL - .05, .11), (IH / 2 - .07, .14), (IH - .06, .15)): c.box((g * X2, D / 2, z), (.17, D + .06, h), cream, .03)
    for y in (0, D): c.box((0, y, IH / 2 - .07), (2 * X2 + .06, .16, .14), cream, .03); c.box((0, y, IH - .30), (2 * X2 + .06, .16, .20), cream, .03)

# ---------------------------------------------------------------- the roof, the dormers, the cupola, the chimneys
L = (D / 2 + OV) / math.cos(PA)
@piece('roof', 11, 5600, (0, D / 2, 0, 0), (0, D / 2, 0, 180), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (np.abs(x) < X2 - .1) & (y > -D / 2 + .1))
def _(c):
    with c.at((0, -(D / 2 + OV) / 2, (EZ + IH + RISE) / 2 + .10), ax=PITCH): slope(c, X2 + OV, L, .55, ROOFC, .30, .36, .045, .08)
    c.rod((-X2 - .3, 0, IH + RISE + .27), (X2 + .3, 0, IH + RISE + .27), .14, snowy, k=.12)
@piece('eaves', 9, 3000, (0, D / 2, 0, 0), (0, D / 2, 0, 180), vox=.0026)
def _(c):
    c.box((0, -D / 2 - OV + .05, EZ - .11), (2 * (X2 + OV) - .06, .08, .21), cream, .025); icicles(c, -X2 - .3, X2 + .3, -D / 2 - OV + .02, EZ - .09, .37, .10, .36, .042, 5)
    for g in (-1, 1):
        with c.at((X2 + OV - .05, g * (D / 2 + OV) / 2, (EZ + IH + RISE) / 2 - .02), ax=-g * PITCH): c.box((0, 0, -.13), (.10, L + .02, .25), cream, .03); c.box((.02, 0, .07), (.14, L + .04, .06), cream, .025)
    with c.at((X2 + OV - .02, 0, IH + RISE - .58), az=90): c.lathe([(0, .50), (.055, .50), (.08, .34), (.05, .25), (.07, .13), (0, .0)], cream, r=.01)
DY0, DW, DT, DR = .5, 1.5, 7.75, 8.40; DA = math.atan2(DR - DT, DW / 2); DL = (DW / 2 + .22) / math.cos(DA); DE = lambda z: min((z - IH) / T, D / 2)
@piece('dormer', 4.4, 5200, *[(x, 0, 0, 0) for x in (-3.6, 0, 3.6)], vox=.0026, hide=lambda x, y, z, n: z < IH + y * T + .06)
def _(c):
    lap = lambda z: .024 * (1 - (z / .165) % 1); q = lambda z: np.floor(z / .165)
    c.P(lambda x, y, z: soft([np.abs(x) - DW / 2 - lap(z), DY0 - y - lap(z), y - 4.0, 6.1 - z, np.where(z > DT, z - DR + np.abs(x) * math.tan(DA), -9.)], .015), lambda x, y, z: pick((RED, 0x7C3129, RED3), hash2(q(z), q(z) * 0 + 3)), (-.8, .8, DY0 - .05, 4.02, 6.1, DR + .02), .006)
    for g in (-1, 1): c.box((g * (DW / 2 - .02), DY0 - .0, 6.1), (.15, .15, DT - 6.12), cream, .03); c.box((g * (DW / 2 + .02), DY0 + 1.75, DT - .12), (.09, 3.4, .12), cream, .02)
    for g in (-1, 1):
        with c.at((g * DL * math.cos(DA) / 2, DY0 + 1.62, DR + .06 - DL * math.sin(DA) / 2), ay=g * math.degrees(DA)):
            c.box((0, 0, -.05), (DL + .03, 3.74, .11), wood(ROOFC[0], ROOFC[1], 6, .5), .03); c.box((0, -1.88, -.10), (DL + .03, .09, .16), cream, .03)
            c.P(lambda x, y, z: smax(np.abs(z - .10) - .055 - .02 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - DL / 2 + .02, np.abs(y) - 1.84), .05), snowy, (-DL / 2, DL / 2, -1.9, 1.9, .0, .22), .02)
    c.rod((0, DY0 - .20, DR + .17), (0, 3.6, DR + .17), .10, snowy, k=.08)
    with c.at((0, DY0, 7.12 - .35)): casing(c, .8, .70, cream); pane(c, .8, .70); sash(c, .8, .70, 2, y=-.03, t=.07, col=TRIM); snowcap(c, -.44, .44, -.12, -.02, -.02, .05, .02, .01, 8)
def curtains(c, w, h, y=.012):   # tied back inside the glass
    for g in (-1, 1): c.P(lambda x, Y, z: np.maximum(np.maximum(np.abs(x - g * w * .40) - w * (.12 + .10 * ss(np.abs(z / h - .38), .0, .5)), np.abs(z - h / 2 - .02) - h * .47), np.abs(Y - y - .006 * np.sin(x * 90)) - .010), lambda x, Y, z: mix(paint(len(x), 0xF2E2C4), 0xCDB488, .55 * ss(np.sin(x * 90), 0, 1)), (-w / 2, w / 2, y - .03, y + .03, 0, h + .04), .003)
def pane(c, w, h):   # a window with no hole behind it: dusk on the glass, the curtains painted on
    k = lambda x, z: (np.abs(x) > w * (.24 + .16 * ss(np.abs(z / h - .38), .5, .0))).astype(float)
    c.box((0, -.036, 0), (w, .02, h), lambda x, y, z: mix(mix(mix(paint(len(x), 0x5C5040), 0x94805A, .6 * ss(np.sin((x + z) * 6), .3, .9)), 0xF2E2C4, k(x, z)), 0xCDB488, k(x, z) * .5 * ss(np.sin(x * 90), 0, 1)), .004)
CZ = IH + RISE + .2
@piece('cupola', 3, 4600, (0, D / 2, CZ, 0))
def _(c):
    c.box((0, 0, -.9), (.92, .92, 1.52), cream, .03); c.box((0, 0, -.30), (1.02, 1.02, .10), cream, .025)
    for a in (0, 90, 180, 270):
        with c.at((0, 0, 0), az=a):
            c.box((0, -.465, .10), (.60, .03, .50), 0x2A2220, .01)
            for k in range(6):
                with c.at((0, -.475, .14 + k * .082), ax=-32): c.box((0, 0, -.012), (.58, .075, .022), cream, .008)
            for g in (-1, 1): c.box((g * .32, -.475, .06), (.07, .06, .57), cream, .018)
    c.box((0, 0, .61), (1.10, 1.10, .10), cream, .025); cop = wood(0x4F8A74, 0x37695A, 6, .6)
    f = lambda x, y: np.maximum(np.abs(x), np.abs(y)); c.P(lambda x, y, z: soft([f(x, y) - .60 * (1 - np.clip((z - .70) / .66, 0, 1)) ** 1.35 - .02, .69 - z, z - 1.37], .02), cop, (-.65, .65, -.65, .65, .66, 1.4), .008)
    c.P(lambda x, y, z: smax(np.abs(f(x, y) - .60 * (1 - np.clip((z - .70) / .66, 0, 1)) ** 1.35 - .045) - .035 - .012 * noise(x, y, z, 5), .86 + .05 * np.sin(np.arctan2(y, x) * 5) - z, .04), snowy, (-.6, .6, -.6, .6, .74, 1.42), .02)
    c.ball((0, 0, 1.40), .075, BRASS); c.rod((0, 0, 1.4), (0, 0, 2.06), .018, IRON); [c.rod((-a, -b, 1.60), (a, b, 1.60), .013, IRON) for a, b in ((.26, 0), (0, .26))]; [c.ball((a, b, 1.60), .032, IRON) for a, b in ((.26, 0), (-.26, 0), (0, .26), (0, -.26))]
    c.rod((-.34, 0, 1.86), (.36, 0, 1.86), .014, IRON)   # the vane: a trotting horse on an arrow
    c.slab([(.34, 1.79), (.47, 1.86), (.34, 1.93)], .03, IRON, r=.006); c.slab([(-.44, 1.79), (-.30, 1.82), (-.30, 1.90), (-.44, 1.93), (-.38, 1.86)], .03, IRON, r=.006)
    c.ball((.0, 0, 2.03), (.13, .022, .055), IRON); c.line([(.10, 0, 2.05), (.17, 0, 2.14), (.23, 0, 2.12)], .022, IRON); [c.line([(x, 0, 2.0), (x + d, 0, 1.94), (x + d * .4, 0, 1.88)], .011, IRON, n=2) for x, d in ((-.10, -.04), (-.07, .03), (.07, .06), (.09, -.02))]; c.line([(-.12, 0, 2.05), (-.19, 0, 2.03), (-.21, 0, 1.96)], .013, IRON)
@piece('chimney', 4.2, 2300, (3.6, D * .68, IH + RISE * .5, 0))
def _(c):
    t = IH + RISE + 1.6 - IH - RISE * .5; bricks(c, (0, 0, 0), (.80, .74, t - .10), STONES, 0xB8AE9C); bricks(c, (0, 0, t - .12), (.94, .88, .18), STONES, 0xB8AE9C); snowcap(c, -.45, .45, -.42, .42, t + .05, .11, .05, .014, 9); pots(c, t)
def pots(c, t): [c.lathe([(0, t), (.105, t), (.085, t + .28), (.115, t + .31), (.115, t + .36), (.08, t + .36), (.07, t + .24), (0, t + .24)], 0xB4663E, (g * .19, 0, 0), .008) for g in (-1, 1)]
@piece('stack', 9.8, 7200, (-X2 - .66, D / 2, 0, 0), vox=.0026)
def _(c):   # the fieldstone chimney up the west gable: wide to its shoulder, narrow above
    bricks(c, (0, 0, -.3), (1.30, 1.36, 5.55), STONES, 0xB8AE9C)
    c.P(lambda x, y, z: soft([np.abs(x + .18 * np.clip((z - 5.2) / .55, 0, 1)) - .66 + .25 * np.clip((z - 5.2) / .55, 0, 1), np.abs(y) - .69 + .29 * np.clip((z - 5.2) / .55, 0, 1), 5.2 - z, z - 5.78], .03), stony(STONES[2], STONES[0], 5, .6), (-.7, .7, -.72, .72, 5.18, 5.8), .02)
    bricks(c, (-.18, 0, 5.7), (.80, .80, IH + RISE + 1.0 - 5.7), STONES, 0xB8AE9C); t = IH + RISE + .98; bricks(c, (-.18, 0, t), (.96, .96, .18), STONES, 0xB8AE9C)
    with c.at((-.18, 0, 0)): snowcap(c, -.46, .46, -.46, .46, t + .16, .11, .05, .014, 9); pots(c, t + .12)
    for g in (-1, 1): c.ball((0, g * .56, 5.50), (.42, .13, .06), snowy, .04)
@piece('attic', 2.2, 1900, (X2 + .055, D / 2, 7.15, 90), (-X2 - .055, D / 2 - 1.15, 7.0, -90), hide=lambda x, y, z, n: y > .05)
def _(c):   # a round window in the east gable, and one beside the west gable's chimney
    c.torus((0, -.03, 0), .42, .072, cream, axis=1); c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .40, np.abs(y) - .028), lambda x, y, z: mix(paint(len(x), 0x6E5A3E), 0xA88A58, .7 * ss(np.sin((x + z) * 8), .3, .9)), (-.42, .42, -.05, .05, -.42, .42), .003); [c.rod((-.40 * a, -.04, -.40 * b), (.40 * a, -.04, .40 * b), .024, cream) for a, b in ((1, 0), (0, 1))]; snowcap(c, -.26, .26, -.12, -.01, .44, .06, .02, .01, 8)

# ---------------------------------------------------------------- windows
def shutter(c, x, t):
    c.box((x, -.09, -.02), (.40, .075, t + .04), green, .02)
    for z0, z1 in ((.07, t * .52), (t * .60, t - .08)): [c.box((x, -.13, z), (.28, .030, .05), green, .012) for z in np.arange(z0, z1, .084)]
    c.ball((x, -.135, t * .56), (.022, .015, .022), IRON)
def window(name, h, tris, back=False):
    @piece(name, 2.6, tris, *([(-x, D, z - h / 2, 180) for x, z, q in FRONT if q == h] if back else PLACES[h]), vox=.0026)
    def _(c): casing(c, 1.0, h, cream); sash(c, 1.0, h, 2, y=-.03, t=.07, col=TRIM); c.box((0, -.035, h * .60), (.94, .055, .055), TRIM, .02); (pane if back else curtains)(c, 1.0, h); [shutter(c, g * .83, h) for g in (-1, 1)]; snowcap(c, -.55, .55, -.14, -.03, -.02, .055, .022, .01, 8)
window('win_low', 1.4, 2700); window('win_up', 1.2, 2500); window('back_low', 1.4, 2300, True); window('back_up', 1.2, 2100, True)
@piece('box', 1.8, 3000, *[(x, 0, .62, 0) for x in (-4.4, -2.3, 2.3, 4.4)])
def _(c):
    c.box((0, -.20, -.14), (1.12, .24, .22), green, .025); c.box((0, -.20, .06), (1.18, .28, .035), green, .014)
    for i, x in enumerate(np.linspace(-.48, .48, 9)): sprigs(c, (x, -.20, .12 + .02 * (i % 2)), .062, 26, i + 3, long=(.03, .07)); c.ball((x + .05, -.30, .14 + .02 * (i % 3)), .021, BERRY)
    for x in np.linspace(-.38, .38, 4): c.ball((x, -.19, .19), (.12, .08, .035), snowy, .02)

# ---------------------------------------------------------------- the front door and the back one
@piece('door', 3.4, 6200, (0, 0, FL, 0), hide=lambda x, y, z, n: y > .12)
def _(c):   # two green leaves shut under a transom
    d = wood(0x34503D, 0x223A2B, 9, .5); h = 2.02
    for g in (-1, 1):
        c.box((g * .405, -.01, .01), (.79, .08, h), d, .02); c.box((g * .92, -.05, -.02), (.17, .16, 2.36), cream, .03); c.box((g * .92, -.065, -.02), (.21, .20, .24), cream, .03)
        with c.at((g * .405, -.03, .46)): moulding(c, .50, .52, d, .05)
        with c.at((g * .405, -.03, 1.40)): moulding(c, .50, .80, d, .05); c.box((0, -.005, -.36), (.44, .03, .72), lambda x, y, z: mix(paint(len(x), 0x6E5A3E), 0xB08E58, .6 * ss(np.sin((x + z) * 7), .2, .9)), .006); c.box((0, -.03, -.36), (.03, .03, .72), d, .01); c.box((0, -.03, -.02), (.44, .03, .03), d, .01)
        c.ball((g * .10, -.10, .98), .042, BRASS); c.box((g * .10, -.055, .88), (.07, .018, .20), BRASS, .008); c.box((g * .405, -.055, .05), (.64, .018, .16), BRASS, .008)
        with c.at((g * .405, -.09, 1.62)): leaf_wreath(c, .17, 5 + g)
    c.box((0, -.03, h), (1.70, .13, .09), cream, .02); c.box((0, 0, h + .07), (1.62, .04, .22), lambda x, y, z: mix(paint(len(x), 0x6E5A3E), 0xB08E58, .6 * ss(np.sin(x * 6), .2, .9)), .006); [c.box((x, -.03, h + .07), (.035, .05, .22), cream, .01) for x in (-.42, 0, .42)]
    c.box((0, -.06, h + .28), (2.06, .19, .12), cream, .03); c.box((0, -.10, h + .39), (2.20, .28, .06), cream, .022)
LAMPS = [(g * 1.28, 0, 1.92, 0) for g in (-1, 1)]
@piece('lantern', 1.6, 900, *LAMPS)
def _(c): lantern(c)
@glows('InnFlame', 0xFFC878, 3.0, 1.6, 120, *LAMPS)
def _(c): lantern_flame(c)
@piece('backdoor', 3.6, 5200, (0, D, 0, 180), hide=lambda x, y, z, n: y > .10)
def _(c):   # a green door under a little gabled hood, a stoop of two steps, a boot scraper
    d = wood(0x34503D, 0x223A2B, 9, .5); c.box((0, -.03, FL), (.94, .08, 1.96), d, .02); [c.box((g * .55, -.05, FL - .02), (.16, .15, 2.0), cream, .03) for g in (-1, 1)]; c.box((0, -.05, FL + 1.96), (1.26, .15, .14), cream, .03)
    with c.at((0, -.05, .80)): moulding(c, .62, .56, d, .05)
    with c.at((0, -.05, 1.72)): moulding(c, .58, .66, d, .05); c.box((0, -.005, -.29), (.50, .03, .58), 0x8A7048, .006); c.box((0, -.03, -.29), (.03, .03, .58), d, .01); c.box((0, -.03, -.015), (.50, .03, .03), d, .01)
    c.ball((.36, -.12, 1.22), .04, BRASS)
    for k in range(6): c.box((0, -.10 - k * .186, FL - .07), (1.7, .174, .07), oak(0), .014)
    c.box((0, -1.08, -.1), (1.66, .06, FL + .02), cream, .02); [c.box((g * .82, -.55, -.1), (.06, 1.08, FL + .02), cream, .02) for g in (-1, 1)]; c.box((0, -1.28, -.2), (1.3, .36, .36), stony(STONES[0], STONES[1], 9, .6), .035)
    a = 32
    for g in (-1, 1):
        with c.at((g * .42, -.46, 2.86), ay=g * a): c.box((0, 0, -.05), (1.06, .94, .09), wood(ROOFC[0], ROOFC[1], 6, .5), .03); c.P(lambda x, y, z: smax(np.abs(z - .09) - .05 - .015 * noise(x, y, z * 0, 4), np.maximum(np.abs(x) - .50, np.abs(y) - .44), .05), snowy, (-.52, .52, -.46, .46, 0, .2), .02)
        c.line([(g * .60, -.02, 2.10), (g * .60, -.34, 2.24), (g * .60, -.74, 2.52)], .035, cream)
    c.slab([(-.80, 2.54), (.80, 2.54), (0, 3.04)], .07, cream, (0, -.86, 0), .02); snowcap(c, -.80, -.30, -.9, -.45, FL - .02, .06, .03, .01, 6)
    c.box((1.12, -.5, -.05), (.06, .06, .28), IRON, .01); c.box((1.36, -.5, -.05), (.06, .06, .28), IRON, .01); c.box((1.24, -.5, .16), (.26, .02, .05), IRON, .006)

# ---------------------------------------------------------------- the porch
PD, POSTS = 2.4, (-5.5, -1.7, 1.7, 5.5); PY = -PD + .15
@piece('deck', 9.4, 4600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < -.5)
def _(c):
    for x in np.arange(-5.7 + .10, 5.7, .205): c.box((x, -PD / 2 - .03, FL - .07), (.190, PD + .06, .07), oak(1), .014)
    c.box((0, -PD + .03, -.1), (11.36, .07, FL + .02), cream, .02); [c.box((g * 5.67, -PD / 2, -.1), (.07, PD - .1, FL + .02), cream, .02) for g in (-1, 1)]
    for k in range(3): zt = .22 - k * .1; c.box((0, -PD - .18 - k * .34, -.25), (2.6 + k * .12, .37, zt + .25), stony(STONES[0], STONES[1], 9, .6), .035, .01, .006)
    for x, r in ((-4.9, .5), (-3.0, .3), (4.6, .55), (2.6, .3)): c.ball((x, -PD + .16, FL), (r, .16, .05), snowy, .03)
    doormat(c, -.42, FL - .002, 1.2, 0xA57C48, 0x34503D)
@piece('post', 3, 1500, *[(x, PY, FL, 0) for x in POSTS], vox=.0026)
def _(c):
    c.box((0, 0, 0), (.22, .22, .95), cream, .03); c.box((0, 0, .93), (.27, .27, .07), cream, .025); c.lathe([(0, .98), (.085, .98), (.06, 1.10), (.082, 1.35), (.06, 1.95), (.085, 2.02), (.085, 2.08), (0, 2.08)], cream, r=.01); c.box((0, 0, 2.06), (.20, .20, .50), cream, .025)
    [c.line([(g * .09, 0, 2.02), (g * .14, 0, 2.18), (g * .38, 0, 2.38)], .036, cream) for g in (-1, 1)]; c.box((0, 0, 2.38), (.92, .12, .07), cream, .02)
@piece('rail', 5, 3000, (-3.6, PY, FL, 0), (3.6, PY, FL, 0), vox=.0024)
def _(c):
    c.box((0, 0, .84), (3.62, .12, .07), cream, .025); c.box((0, 0, .12), (3.62, .09, .06), cream, .02)
    for x in np.arange(-1.65, 1.7, .22): c.lathe([(0, .16), (.030, .16), (.022, .30), (.040, .42), (.022, .56), (.030, .80), (0, .86)], cream, (x, 0, 0), .006)
    snowcap(c, -1.6, 1.6, -.05, .05, .90, .055, .022, .01, 5)
@piece('siderail', 3.4, 1300, *[(g * 5.5, -PD / 2 + .05, FL, 90) for g in (-1, 1)], vox=.0026)
def _(c):   # new: the porch closed at its ends too
    c.box((0, 0, .84), (2.05, .12, .07), cream, .025); c.box((0, 0, .12), (2.05, .09, .06), cream, .02); [c.lathe([(0, .16), (.030, .16), (.022, .30), (.040, .42), (.022, .56), (.030, .80), (0, .86)], cream, (x, 0, 0), .006) for x in np.arange(-.88, .95, .22)]
PR = 14
@piece('porchroof', 9.8, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):
    with c.at((0, -PD / 2 - .1, 3.22), ax=PR): slope(c, X2 - .1, PD + .6, .30, ROOFC, .28, .36, .045, .065); c.box((0, 0, -.085), (11.7, PD + .5, .09), lambda x, y, z: mix(cream(x, y, z), 0x8E8470, .7 * (1 - ss(np.abs((y / .16) % 1 - .5), .5, .42))), .02)   # boards under it: the shingles alone are too thin to close
    c.box((0, -PD - .30, 2.72), (11.8, .09, .20), cream, .025); c.box((0, PY, 2.72), (11.3, .17, .16), cream, .03); c.box((0, -.05, 3.52), (11.9, .12, .12), cream, .03)
    icicles(c, -5.8, 5.8, -PD - .33, 2.74, .41, .06, .20, .034, 9)
    for x in np.arange(-5.6, 5.7, .62):   # rafter tails under the roof
        with c.at((x, -PD / 2 - .1, 3.10), ax=PR): c.box((0, 0, -.06), (.09, PD + .3, .09), cream, .02)
def garland(name, span, xs):
    @piece(name, 4, 5600, *[(x, -PD - .38, 2.72, 0) for x in xs], vox=.0022)
    def _(c):
        for i, t in enumerate(np.linspace(0, 1, 57)): sprigs(c, (span * (t - .5), .0, -.24 * abs(math.sin(math.pi * 2 * t))), .062, 30, i, long=(.035, .075))
        c.line([(span * (t - .5), 0, -.24 * abs(math.sin(math.pi * 2 * t))) for t in np.linspace(0, 1, 33)], .040, GREEN, n=1)
        for x in (-span / 2, 0) + ((span / 2,) if len(xs) == 1 else ()): bow_(c, (x, -.085, 0))
garland('garland', 3.8, (-3.6, 3.6)); garland('garland_mid', 3.4, (0,))
piece('bow', 1, 500, (5.5, -PD - .45, 2.72, 0))(lambda c: bow_(c, (0, 0, 0)))
def bow_(c, p):
    x, y, z = p; r = 0xB3282A; c.ball((x, y, z), (.035, .03, .035), r)
    for g in (-1, 1): c.torus((x + g * .068, y, z + .02), .045, .020, r, axis=1); c.line([(x, y, z), (x + g * .05, y - .005, z - .09), (x + g * .075, y, z - .17)], .017, r)
BULB = [(x, -PD - .45, 2.72 - .24 * abs(math.sin(math.pi * 2 * t)) - .075, 0) for a, b in zip(POSTS[:-1], POSTS[1:]) for t in np.linspace(.07, .93, 9) for x in (a + (b - a) * t,)]
for k, (n, q) in enumerate((('Warm', 0xFFC978), ('Red', 0xFF5A4A), ('Green', 0x6FE07A), ('Blue', 0x6FA8FF))):
    glows('InnBulb' + n, q, 2.6, 1, 60, *BULB[k::4])(lambda c: c.ball((0, 0, 0), (.026, .026, .038), 0))
@piece('rocker', 2.2, 2600, (-3.35, -.95, FL, -17), (3.35, -.95, FL, 17))
def _(c):
    for g in (-1, 1):
        c.line([(g * .24, y, .035 + .22 * y ** 2 * 1.4) for y in np.linspace(-.44, .46, 9)], .026, green, n=1); [c.rod((g * .22, y, .05), (g * .22, y, .46), .024, green) for y in (-.19, .19)]; c.rod((g * .22, .20, .44), (g * .22, .36, 1.18), .026, green); c.box((g * .26, -.02, .66), (.085, .52, .035), green, .015); c.rod((g * .25, -.21, .45), (g * .25, -.21, .67), .020, green)
    c.box((0, 0, .43), (.50, .48, .045), green, .018); c.box((0, -.01, .47), (.44, .42, .07), wood(0xB8322E, 0x8E2422, 16, .4), .03)
    for z, h in ((.62, .06), (1.05, .13)): c.box((0, .21 + (z - .44) * .216 + .02, z), (.44, .035, h), green, .014)
    [c.rod((x, .235, .60), (x, .345, 1.10), .014, green) for x in (-.14, -.07, 0, .07, .14)]
@piece('luggage', 1.8, 3400, (1.66, -.42, FL, -8))
def _(c):   # new: someone's old suitcases and a bell for the desk nobody minds yet
    def case(x, z, w, d, h, q, q2, a):
        with c.at((x, 0, z), az=a):
            c.box((0, 0, 0), (w, d, h), wood(q, q2, 9, .4), .035); [c.box((g * w * .30, 0, -.002), (.045, d + .014, h + .010), 0x5A3822, .012) for g in (-1, 1)]; [c.box((g * w * .30, -d / 2 - .012, h * .56), (.05, .016, .045), BRASS, .006) for g in (-1, 1)]; c.line([(-.07, -d / 2, h * .5), (-.05, -d / 2 - .04, h * .55), (.05, -d / 2 - .04, h * .55), (.07, -d / 2, h * .5)], .012, 0x5A3822)
    case(0, 0, .66, .34, .24, 0x9C6A3E, 0x74492A, 0); case(.03, .245, .54, .30, .20, 0x4F6F7F, 0x38525F, 6); c.lathe([(0, .445), (.15, .445), (.155, .47), (.15, .56), (.13, .575), (0, .58)], 0xC9A878, (-.02, 0, 0), .012); c.torus((-.02, 0, .50), .152, .012, 0x5A3822)

# ---------------------------------------------------------------- round the house
@piece('sign', 2.2, 3400, (X2, 1.0, 4.0, 0))
def _(c):   # the inn's sign: a pine on a cream board, hung from an iron arm
    c.box((.03, 0, .10), (.05, .10, .56), IRON, .012); c.rod((.03, 0, .58), (1.12, 0, .58), .022, IRON); c.ball((1.14, 0, .58), .036, IRON); c.line([(.04, 0, .16), (.22, 0, .22), (.42, 0, .56)], .015, IRON); c.torus((.17, 0, .44), .075, .013, IRON, axis=1)
    for x in (.34, .92): c.rod((x, 0, .56), (x, 0, .38), .010, IRON); c.torus((x, 0, .47), .022, .008, IRON, axis=1)
    c.box((.63, 0, -.50), (.86, .09, .88), wood(GREEN_, 0x2C4232, 9, .5), .035); c.box((.63, 0, -.45), (.76, .105, .78), cream, .03)
    for s in (-1, 1):
        y = s * .060; [c.slab([(-w, z), (w, z), (0, z + t)], .02, 0x3E5A3C, (.63, y, 0), .006) for w, z, t in ((.23, -.10, .18), (.18, .0, .17), (.12, .09, .17))]; c.box((.63, y, -.15), (.05, .02, .06), 0x6A4A30, .004)
    c.text('INN', (.63, -.062, -.29), .20, 0xA83A30, .022, 'slab'); snowcap(c, .22, 1.04, -.05, .05, .37, .055, .025, .01, 7)
@piece('sled', 1.8, 1500, (X2 + .10, 4.5, 0, 90))
def _(c):
    with c.at((0, -.10, .04), ax=-11):
        for x in (-.18, 0, .18): c.box((x, 0, .10), (.15, .032, 1.0), wood(0xB07040, 0x84502A, 12, .5) if x else 0xB83A2E, .014)
        [c.line([(g * .25, .06, .0), (g * .25, .06, .96), (g * .25, .0, 1.14), (g * .22, -.10, 1.20)], .018, IRON) for g in (-1, 1)]; [c.box((0, .035, z), (.52, .04, .07), oak(), .012) for z in (.28, .88)]; rope(c, [(-.18, -.03, 1.08), (0, -.08, .78), (.18, -.03, 1.08)], .012)
@piece('woodpile', 4.2, 6400, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (y < D + .10) | (n[:, 2] < -.7))
def _(c):   # split logs end-on under the back windows, snow on top
    rng = np.random.default_rng(31)
    for row in range(4):
        t = 1.62 + (.07 if row % 2 else 0)
        while t < 5.18 - (.3 if row == 3 else 0):
            r = rng.uniform(.066, .080); z = .075 + row * .145; e = D + rng.uniform(.52, .58); c.rod((t, D + .06, z), (t, e, z), r, lambda x, y, z_, e=e, t=t, z=z: mix(mix(wood(0x6A4A36, 0x46301F, 14, .5)(x, y, z_), 0xD6AE78, (y > e - .012).astype(float)), 0xA87A46, .7 * (y > e - .012) * ss(np.sin(np.hypot(x - t, z_ - z) * 190), 0, .9))); t += r * 2 + .004
    for x in (1.50, 5.30): c.rod((x, D + .30, -.1), (x, D + .30, .82), .04, oak(2))
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x - 3.38) - 1.80, np.abs(y - D - .31) - .27), np.abs(z - .655) - .055 - .025 * noise(x, y, z * 0, 4), .05), snowy, (1.5, 5.25, D, D + .62, .55, .80), .03)
@piece('barrel', 1.9, 1900, (-X2 - .62, 1.35, 0, 0), block=True)
def _(c):   # new: a rain barrel iced over at the west corner
    c.lathe([(0, 0), (.24, 0), (.29, .22), (.30, .38), (.28, .58), (.25, .74), (.21, .74), (.22, .66), (0, .66)], lambda x, y, z: mix(paint(len(x), 0x8A5C38), 0x4E321E, .8 * ss(np.cos(np.arctan2(y, x) * 14), .86, 1)), r=.012); [c.torus((0, 0, z), r, .014, IRON) for z, r in ((.12, .268), (.60, .280))]; c.ball((0, 0, .68), (.21, .21, .025), ICE); c.ball((.05, .03, .72), (.17, .15, .035), snowy, .02)
@piece('shrub', 2, 1700, (-2.0, -PD - .55, 0, 0), (2.0, -PD - .55, 0, 80), block=True)
def _(c): boxbush(c)
@piece('drift', 2, 260, *drifts_at(X2, D))
def _(c): drift(c)

VIEWS = {'front': ((0, -14, 4.2), (0, 0, 3.9)), 'right': ((13, -9, 6), (0, 3, 3.6)), 'left': ((-13, -9, 6), (0, 3.5, 4)), 'back': ((8, D + 11, 6), (0, D / 2, 3.6)), 'porch': ((2.6, -6.4, 2.2), (.4, 0, 1.6)), 'roof': ((3.5, -7, 9.2), (0, 3, 7.6)), 'sign': ((8.4, -4.4, 3.2), (5.6, 1.6, 2.6)), 'pile': ((4.2, D + 5, 1.9), (1.6, D, 1.2))}
if __name__ == '__main__': INN.build('clay_inn', views=VIEWS)
