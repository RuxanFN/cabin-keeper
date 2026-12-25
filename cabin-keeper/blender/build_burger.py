"""
Burger Moose, the fast food joint, outside, in clay: white painted brick under a brown shingled mansard with a red band and ochre eaves, orange
letters on the roof, and the pole sign with the moose, BREAKFAST and a letter board. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_burger.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('burger'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
ORANGE, ORANGE2, OCH, BRONZE = 0xE8772C, 0xB85418, wood(0xD9A544, 0xAE7C28, 5, .4), wood(0x5A4636, 0x3E2F24, 6, .4); orange = wood(ORANGE, ORANGE2, 5, .4)
BUN, BUN2, PATTY, LETT, CHEESE, MOOSE, MOOSE2 = 0xDB9A4C, 0xB26E2A, 0x5A3222, 0x6FA544, 0xF2BE3C, 0x7A5234, 0x54361F
@piece('brick', 10, 10000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c): WALL.skin(c, *coursed((0xF0EBDD, 0xE4DDCB, 0xF4F0E4, 0xE9E2D1), 0xCFC7B4, .34, .13), -.25, lambda x, y: 2.75 + 0 * x, 2.8)
Z0, Z1, OUT, INN = 2.62, 4.20, .78, -.55   # the mansard: from its eaves in and up
pr = lambda z: OUT + (INN - OUT) * np.clip((z - Z0) / (Z1 - Z0), 0, 1); kk = 1 / math.hypot(1, (OUT - INN) / (Z1 - Z0)); ro, wi = .21, .24
@piece('mansard', 11.6, 16000, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: (WALL.off(x, y) < pr(z) - .2) & (z < Z1 - .05))
def _(c):
    def cell(x, y, z): r = np.floor((z - Z0) / ro); u = WALL.run(x, y) / wi + .5 * (r % 2); return u, r, hash2(np.floor(u), r + 3)
    def d(x, y, z): u, r, h = cell(x, y, z); return np.maximum((WALL.off(x, y) - pr(z)) * kk - .036 * (1 - ((z - Z0) / ro) % 1) - .012 * h + .02 * (1 - ss((.5 - np.abs(u % 1 - .5)) * wi, .003, .018)), np.maximum(Z0 - z, z - Z1))
    red = lambda z: (z > 3.66) & (z < 3.92)
    c.P(d, of(lambda x, y, z: np.where(red(z)[:, None], mix(paint(len(x), 0xC23A2E), 0x92261E, .4 * cell(x, y, z)[2]), pick((0x6E4A32, 0x5C3C28, 0x7C563C, 0x644430), cell(x, y, z)[2])), 'wood', None), (-X2 - .9, X2 + .9, -.9, D + .9, Z0, Z1), .006)
    c.box((0, D / 2, Z0 - .10), (E.w + 2 * OUT + .08, D + 2 * OUT + .08, .13), OCH, .03); c.box((0, D / 2, Z1 - .06), (E.w + 2 * INN + .1, D + 2 * INN + .1, .13), BRONZE, .03)
    snowcap(c, -X2 + .62, X2 - .62, .62, D - .62, Z1 + .05, .20, .09, .04, 1.5); snowcap(c, -X2 - OUT + .02, X2 + OUT - .02, -OUT + .0, -OUT + .22, Z0 + .03, .08, .04, .02, 3.4); icicles(c, -X2 - .5, X2 + .6, -OUT - .01, Z0 - .08, .43, .08, .26, .030, 12)
@piece('roofwords', 6.6, 6200, (0, -.42, 3.46, 0))
def _(c): c.text('BURGER MOOSE', (0, 0, 0), .78, orange, .07); [c.rod((x, .02, -.30), (x, .55, -.42), .028, IRON) for x in np.linspace(-2.7, 2.7, 6)]; [c.rod((x, .05, .20), (x, .75, .10), .024, IRON) for x in np.linspace(-2.7, 2.7, 6)]
glows('BurgerSign', 0xFF9A40, 1.3, 6.6, 5600, (0, -.42, 3.46, 0))(lambda c: c.text('BURGER MOOSE', (0, -.075, 0), .78, 0, .008))
@piece('windows', 9.6, 5200, (0, 0, 0, 0), vox=.0024)
def _(c):
    frames(c, [*E.panes, E.door], BRONZE, .09, .06, .26); [c.box((g * 2.70, .06, .90), (.14, .28, 1.55), BRONZE, .02) for g in (-1, 1)]; [c.box((g * 2.70, -.05, .80), (3.9, .22, .10), stony(0xD8D0BE, 0xB8AE98), .025) for g in (-1, 1)]; [snowcap(c, *sorted((g * .80, g * 4.6)), -.14, .02, .89, .06, .03, .012, 6) for g in (-1, 1)]
    [c.box(((a + b) / 2, .06, 1.95), (b - a, .10, .05), BRONZE, .012) for a, b, _, _ in E.panes]; c.box((0, -.03, .0), (1.5, .30, .055), stony(0x9A968E, 0x7C7870), .02)
door(SHOP, E, BRONZE, 0x3E2F24)
CARDS = ((-3.65, 1.35, 'BIG ANTLER', '5 COINS', 0xC23A2E), (3.65, 1.35, 'HOT FRIES', '2 COINS', 0xE8772C), (1.75, 1.35, 'SHAKES', 'YES, IN WINTER', 0x4E8A6A))
for k, (x, z, t, u, q) in enumerate(CARDS): piece('card%d' % k, 1.2, 800, (x, .055, z, 0))(lambda c, t=t, u=u, q=q: label(c, .86, .44, q, [(t, 0, .08, (.088 if len(t) > 9 else .11) if len(t) > 7 else .13, CREAM), (u, 0, -.10, .055, 0xF6D67A)], CREAM, .02))
def moosehead(c, y=0):   # a friendly moose, his middle on the origin
    m = wood(MOOSE, MOOSE2, 12, .4); c.ball((0, y, .02), (.17, .07, .17), m); c.ball((0, y - .035, -.17), (.145, .075, .145), wood(0x96694A, MOOSE), .03)
    for g in (-1, 1):
        c.ball((g * .065, y - .070, .055), (.024, .012, .032), BLACK); c.ball((g * .058, y - .082, .066), (.008, .005, .009), 0xFFFFFF); c.ball((g * .055, y - .105, -.13), (.020, .010, .014), MOOSE2); c.ball((g * .19, y, .09), (.075, .03, .035), m, .02)
        c.line([(g * .09, y, .15), (g * .20, y, .22), (g * .31, y, .24)], .030, 0xE9D6A8, k=.01); c.ball((g * .37, y, .30), (.115, .028, .085), 0xE9D6A8, .03); [c.rod((g * (.30 + k * .065), y, .33), (g * (.29 + k * .085), y, .46 - abs(k - 1) * .02), .022, 0xE9D6A8, .012, k=.015) for k in range(4)]
    c.line([(-.06, y - .105, -.215), (0, y - .112, -.24), (.06, y - .105, -.215)], .008, BLACK)
def burgerlogo(c, y=0):   # bun, cheese, leaf, patty, bun
    c.box((0, y, -.30), (.98, .10, .15), wood(BUN, BUN2), .06); c.box((0, y - .01, -.17), (1.04, .10, .12), PATTY, .05); c.box((0, y - .015, -.075), (1.08, .10, .055), LETT, .025); c.box((0, y - .015, -.03), (1.02, .10, .045), CHEESE, .02)
    c.P(lambda x, yy, z: smax(np.maximum(np.hypot(x / .50, np.maximum(z - .01, 0) / .36) - 1, 0) * .4 - .001 + np.maximum(.01 - z, 0), np.abs(yy - y) - .05, .03), wood(BUN, BUN2), (-.52, .52, y - .06, y + .06, .0, .40), .01)
@piece('polesign', 3.6, 7800, (-7.05, -.6, 0, 0), vox=.0023)
def _(c):
    c.box((0, 0, -.1), (.40, .40, .20), stony(STONES[0], STONES[1]), .03); [c.box((x, 0, 0), (.13, .13, 4.5), BRONZE, .02) for x in (-.13, .13)]
    c.box((0, 0, 3.22), (2.10, .26, 1.62), BRONZE, .06); c.box((0, 0, 2.72), (2.04, .24, .36), wood(0xC23A2E, 0x92261E), .03); c.box((0, 0, 1.84), (2.04, .24, .80), BRONZE, .03); snowcap(c, -1.0, 1.0, -.12, .12, 4.84, .13, .06, .02, 4)
    for a in (0, 180):
        with c.at((0, 0, 0), az=a): c.text('BREAKFAST', (0, -.125, 2.90), .20, CREAM, .014)
glows('BurgerBoard', 0xFFF1D2, .7, 3.6, 120, (-7.05, -.6, 0, 0))(lambda c: (c.box((0, 0, 3.34), (1.94, .285, 1.38), 0, .03), c.box((0, 0, 1.91), (1.92, .265, .66), 0, .02)))
@piece('logo', 1.9, 4600, (-7.05, -.6 - .150, 4.02, 0, 1.0), (-7.05, -.6 + .150, 4.02, 180, 1.0))
def _(c):
    with c.at((0, 0, .14)): burgerlogo(c)
    with c.at((0, -.05, .24)): moosehead(c)
    c.text('HOME OF THE BIG ANTLER', (0, 0, -.45), .088, 0x9A2A20, .012)
@piece('reader', 2.0, 2200, (-7.05, -.6 - .135, 2.24, 0), (-7.05, -.6 + .135, 2.24, 180))
def _(c): c.text('NOW HIRING', (0, 0, .15), .15, BLACK, .012); c.text('NO MOOSE', (0, 0, -.09), .15, BLACK, .012); [c.box((0, 0, z), (1.86, .010, .010), 0x8E8A80, .003) for z in (.03, -.21)]
glows('BurgerSoffit', 0xFFE2B0, 2.0, 1, 60, *[(x, -.40, Z0 - .105, 0) for x in (-3.8, -1.9, 0, 1.9, 3.8)])(lambda c: c.cyl((0, 0, -.02), .085, .03, 0))
piece('bush', 1.2, 900, *[(x, -.50, 0, 50 * i) for i, x in enumerate((-4.6, -3.9, -3.2, -2.5, 2.4, 3.1, 3.8, 4.5))], (-7.65, -.35, 0, 20), (-6.45, -.30, 0, 80))(boxbush)
piece('bin', 1.5, 900, (1.25, -.52, 0, 0), block=True)(lambda c: (bin_(c, wood(0x7A4A2E, 0x54321E), ORANGE), c.ball((0, 0, .83), (.15, .15, .05), snowy, .02)))
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((-1.2, -12, 2.4), (-1.0, 0, 2.5)), 'left': ((-10, -7, 2.4), (-2.2, 0, 2.3)), 'door': ((.8, -4.4, 1.7), (.4, 0, 1.7)), 'sign': ((-6.0, -4.4, 2.2), (-7.05, -.6, 3.1)), 'back': ((12, D + 9, 8), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_burger', solids=lambda: drift_solids('BurgerDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
