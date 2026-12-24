"""
Tall Pines Pet Super Center, outside, in clay: a deep white fascia with orange bars and a pine tree over a glass front, a brick pier and wing,
and a barrel of yellow flowers. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pets.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('pets'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
ORANGE, ORANGE2, ALU = 0xE27A34, 0xB85A22, wood(0xC9CDCE, 0x9BA1A4, 8, .3); orange = wood(ORANGE, ORANGE2, 5, .4); BR = ((0x9C5A42, 0x874A36, 0xAE6A4E, 0x92523C), 0xBFB09A); brick = coursed(*BR, .34, .13)
@piece('brick', 12, 11000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c): WALL.skin(c, *brick, -.25, lambda x, y: RF + .15 + 0 * x, RF + .2)
flat_roof(SHOP, E, wood(0x8E8A84, 0x6E6A64), .30)
Y0 = -1.30   # the fascia hangs out this far
@piece('fascia', 12, 9000, (0, 0, 0, 0), vox=.0025)
def _(c):
    g = lambda x: np.abs((x / .42) % 1 - .5) * .42; c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - X2 - .06, np.maximum(Y0 + .022 * (1 - ss(.21 - g(x), .004, .03)) - y, y - .12)), np.maximum(2.92 - z, z - 4.72)), lambda x, y, z: mix(paint(len(x), 0xF1EEE4), 0xC9C4B6, .75 * (1 - ss(.21 - g(x), .003, .018))), (-X2 - .07, X2 + .07, Y0 - .02, .12, 2.92, 4.72), .006)
    for z, h in ((2.86, .15), (3.06, .07), (4.52, .07), (4.64, .15)): c.box((0, Y0 / 2 + .05, z), (2 * X2 + .22, -Y0 + .24, h), orange, .02)
    c.box((0, Y0 / 2 + .05, 4.78), (2 * X2 + .10, -Y0 + .12, .30), of(lambda x, y, z: brick[1](x, z), 'stone'), .02); snowcap(c, -X2, X2, Y0 + .02, .4, 5.06, .15, .06, .03, 2)
    icicles(c, -X2 + .3, X2 - .2, Y0 - .02, 2.88, .47, .08, .24, .030, 4)
PINE = np.array([(0, 1.0), (.26, .60), (.13, .60), (.42, .20), (.20, .20), (.56, -.26), (.09, -.26), (.09, -.50)]); PINE = np.vstack([PINE, PINE[::-1] * (-1, 1)])
@piece('tree', 2.0, 1800, (-4.35, Y0 - .01, 3.72, 0))
def _(c): c.slab(PINE * .74, .06, 0x2F6B45, (0, -.02, 0), .02); c.slab(PINE * .60 + (0, .02), .04, 0xF1EEE4, (0, -.06, 0), .01); c.slab(PINE * .42 + (0, .05), .04, 0x3F8558, (0, -.085, 0), .01)
@piece('words', 5.5, 5200, (0, Y0, 0, 0))
def _(c):
    c.text('TALL PINES', (-1.72, -.035, 4.26), .27, 0x2F6B45, .035); c.text('PET', (-2.45, -.05, 3.62), .74, wood(0xC8322A, 0x9A241E), .06); c.text('SUPER CENTER', (1.45, -.045, 3.60), .44, wood(0xC8322A, 0x9A241E), .05)
glows('PetsSign', 0xFF5A44, .9, 5.5, 4200, (0, Y0, 0, 0))(lambda c: (c.text('PET', (-2.45, -.115, 3.62), .74, 0, .008), c.text('SUPER CENTER', (1.45, -.10, 3.60), .44, 0, .008)))
@piece('paws', 1, 700, *[(x, Y0 - .02, z, 0, s) for x, z, s in ((4.0, 4.24, 1.0), (4.55, 4.12, 1.0), (5.1, 4.26, 1.0))])
def _(c): c.ball((0, 0, -.03), (.11, .03, .09), ORANGE); [c.ball((x, 0, z), (.042, .03, .055), ORANGE) for x, z in ((-.13, .06), (-.048, .125), (.048, .125), (.13, .06))]
@piece('pier', 3.2, 2600, (1.55, -1.02, 0, 0))
def _(c): bricks(c, (0, 0, -.1), (.44, .44, 3.0), *BR, .24, .12); c.box((0, 0, 0), (.54, .54, .16), stony(STONES[1], STONES[0]), .03)
@piece('front', 9, 5200, (0, 0, 0, 0), vox=.0024)
def _(c):
    frames(c, [*E.panes, E.door], ALU, .085, .09, .24); [c.box((x, .06, -.05), (.17, .30, 2.85), ALU, .02) for x in (-4.65, -3.55, -1.50, .55)]
    for a, b, z0, z1 in E.panes[1:]: c.box(((a + b) / 2, .09, 2.12), (b - a, .12, .06), ALU, .015)
    c.box((-4.1, .09, 2.72), (1.15, .2, .10), ALU, .02); c.box((-4.1, .06, 2.45), (1.08, .06, .30), orange, .02); c.box((-.475, -.03, -.05), (6.2, .10, .30), stony(STONES[1], STONES[0]), .03)
door(SHOP, E, ALU, 0x9BA1A4)
CARDS = ((-2.55, 1.10, 'PUPPIES', 0xE27A34), (-.45, 1.62, 'FISH 1 COIN', 0x4E8FB8), (1.35, 1.10, 'KITTENS', 0x8E5AA8))
for k, (x, z, t, q) in enumerate(CARDS): piece('card%d' % k, 1.2, 500, (x, .075, z, 0))(lambda c, t=t, q=q: label(c, .80, .30, q, [(t, 0, 0, .11 if len(t) < 9 else .085, CREAM)], CREAM, .02))
glows('PetsSoffit', 0xFFF0D0, 2.2, 1, 60, *[(x, -.66, 2.855, 0) for x in np.linspace(-5.2, 5.2, 7)])(lambda c: c.cyl((0, 0, -.02), .10, .03, 0))
@piece('barrel', 1.7, 3600, (4.35, -.62, 0, 0), (-5.35, -.60, 0, 60, .85), block=True)
def _(c):
    c.lathe([(0, 0), (.27, 0), (.33, .25), (.29, .50), (0, .50)], grain(0xA8764A, 0x70482A, 2, 40, .6), r=.012, ribs=20, rib=.008); [c.torus((0, 0, z), r, .014, IRON) for z, r in ((.10, .305), (.40, .322))]; rng = np.random.default_rng(6)
    for i in range(90): a, r = rng.uniform(0, tau), .26 * math.sqrt(rng.uniform(0, 1)); c.rod((r * .8 * math.cos(a), r * .8 * math.sin(a), .48), (r * 1.4 * math.cos(a), r * 1.4 * math.sin(a), .58 + rng.uniform(0, .12)), .018, (GREEN, GREEN2, GREEN3)[i % 3], .007, k=.005)
    for i in range(34): a, r = rng.uniform(0, tau), .32 * math.sqrt(rng.uniform(0, 1)); z = .70 + rng.uniform(-.05, .06) - r * .35; p = (r * math.cos(a), r * math.sin(a), z); c.ball(p, (.044, .044, .026), 0xF2C53A, .006); c.ball((p[0], p[1], z + .022), .015, 0x9A5A20)
@piece('kibble', 1.5, 1200, (3.45, -.42, 0, 8), (3.55, -.46, .20, -6), block=True)
def _(c): c.box((0, 0, 0), (.62, .40, .21), wood(0x4E8FB8, 0x35688A), .07, sag=.006); c.box((0, -.10, .185), (.34, .16, .035), CREAM, .02); c.text('CHOW', (0, -.195, .10), .075, CREAM, .010)
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((-1.0, -11, 2.4), (-.3, 0, 2.3)), 'left': ((-8.5, -7, 2.4), (-1, 0, 2.2)), 'door': ((-3.0, -4.4, 1.7), (-3.4, 0, 1.6)), 'right': ((5.6, -4.4, 1.9), (2.6, 0, 1.6)), 'back': ((12, D + 9, 7), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_pets', solids=lambda: drift_solids('PetsDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
