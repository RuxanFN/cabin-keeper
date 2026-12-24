"""
Inside Burger Moose in clay: booths by the windows, the counter with two tills under the lit menu, the kitchen behind it, the drinks, the bins and the
moose himself on the wall. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_burger_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from build_burger import moosehead, burgerlogo

E, SHOP, R = inside('burger'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
ORANGE, ORANGE2, BRN, BRN2, OCHR = 0xE8772C, 0xB85418, 0x6E4A32, 0x4E3322, 0xD9A544; orange = wood(ORANGE, ORANGE2, 5, .4)
R.checker(0xF0E6D0, 0xDDD0B2, 0xB4603A, 0x96492A, .50); room_walls(R, BRN, BRN2, 0xF4DDA8, 0xE6C684, rail=orange); R.casings(wood(BRN, BRN2), sill=False); R.ceiling(0xF4ECD8, 0xE0D4B6)
GL = [(x, 2.6, CH, 0) for x in (-3.55, 3.55)] + [(x, 4.4, CH, 0) for x in (-3.55, 3.55)] + [(x, 3.4, CH, 0) for x in (-1.2, 1.2)]; globes(SHOP, 'BurgerGlobe', GL, .42, 0xFFD08A, 1.9, wood(ORANGE, ORANGE2)); tube_lights(SHOP, E, 'BurgerTube', [(x, 7.4, CH, 0) for x in (-2.6, 1.6)], power=2.0)
# ---------------------------------------------------------------- the booths, along both side walls
BY = [1.45, 3.45]; BO = [(g * (IX - .66), y, g) for g in (-1, 1) for y in BY]; TB = FL + .7825
again(SHOP, DINER, 'table', 2.4, 1100, *[(x, y, FL, 90) for x, y, g in BO]); again(SHOP, DINER, 'bench', 2.4, 2200, *[(x, y + s * .70, FL, 90 * s) for x, y, g in BO for s in (-1, 1)])
@piece('tray', 1.2, 900, *[(x - g * .12, y - .08, TB, a) for (x, y, g), a in zip(BO[:3], (8, -12, 95))], (.95, 5.50, FL + 1.055, 0))
def _(c): c.box((0, 0, 0), (.42, .30, .014), BRN, .006); [c.box((0, y, .010), (.42, .016, .014), BRN2, .004) for y in (-.145, .145)]; [c.box((x, 0, .010), (.016, .30, .014), BRN2, .004) for x in (-.205, .205)]; c.box((0, 0, .013), (.36, .25, .004), CREAM, .001)
M = [(x - g * .12, y - .08, TB + .016) for x, y, g in BO[:3]] + [(.95, 5.50, FL + 1.071)]
again(SHOP, DINER, 'burger', 1.1, 1200, *[(x - .08, y + .02, z, 20 * i) for i, (x, y, z) in enumerate(M)])
@piece('fries', .7, 1000, *[(x + .09, y + .05, z, 30 * i) for i, (x, y, z) in enumerate(M)], *[(-2.55 + .16 * k, 5.95, FL + 1.055, 0) for k in range(3)])
def _(c): c.lathe([(0, 0), (.036, 0), (.052, .085), (0, .085)], wood(ORANGE, ORANGE2), r=.004); rng = np.random.default_rng(3); [c.rod((r * math.cos(a), r * math.sin(a), .06), (r * 1.5 * math.cos(a), r * 1.5 * math.sin(a), .13 + rng.uniform(0, .035)), .0075, 0xF2C95A) for i in range(18) for a, r in ((rng.uniform(0, tau), rng.uniform(0, .034)),)]
@piece('soda', .8, 420, *[(x + .10, y - .08, z, 0) for x, y, z in M], *[(3.05 + .13 * k, 5.95, FL + 1.055, 0) for k in range(2)])
def _(c): c.lathe([(0, 0), (.034, 0), (.046, .14), (0, .14)], lambda x, y, z: np.where((np.abs(z - .07) < .022)[:, None], rgb(0xC23A2E), rgb(CREAM)), r=.003); c.cyl((0, 0, .14), .048, .010, 0xF4F0E6, .003); c.rod((0, .01, .14), (.015, .015, .22), .005, 0xC23A2E)
# ---------------------------------------------------------------- the counter, the tills, the drinks
CY = 5.70; CL = 7.6; CX = -.60
@piece('counter', 7.8, 7600, (CX, CY, FL, 0), vox=.0024)
def _(c): counter(c, CL, .72, 1.05, ORANGE, ORANGE2, wood(0xEDE0C4, 0xCBBB96), 9); c.box((0, -.42, .97), (CL + .06, .04, .06), wood(0xC23A2E, 0x92261E), .012)
again(SHOP, DINER, 'register', 1.7, 2200, *[(x, CY + .10, FL + 1.05, 0) for x in (-1.75, .15)]); piece('fountain', 1.4, 1700, (2.45, CY + .08, FL + 1.055, 0))(fountain)
@piece('hut', 2.4, 1900, (-3.35, CY + .02, FL + 1.055, 0))
def _(c):   # the warm shelf where the burgers wait
    c.box((0, .05, 0), (1.25, .40, .04), wood(STEEL, STEEL2), .01); [c.box((x, .05 + y, 0), (.03, .03, .52), STEEL2, .006) for x in (-.61, .61) for y in (-.18, .18)]; c.box((0, .05, .50), (1.30, .44, .08), wood(0xC23A2E, 0x92261E), .02)
again(SHOP, DINER, 'burger', 1.1, 1200, *[(-3.80 + .30 * k, CY + .07, FL + 1.10, 40 * k) for k in range(4)], as_='waiting')
glows('BurgerHeat', 0xFF9A50, 1.8, 2, 40, (-3.35, CY + .02, FL + 1.055, 0))(lambda c: c.box((0, .05, .482), (1.12, .26, .016), 0, .005))
@piece('straws', 1.0, 900, (3.05 - .22, CY - .12, FL + 1.055, 0))
def _(c): c.cyl((0, 0, 0), .045, .10, STEEL, .006); rng = np.random.default_rng(2); [c.rod((x, y, .05), (x * 1.6, y * 1.6, .21), .005, (CREAM, 0xC23A2E)[i % 2]) for i, (x, y) in enumerate(rng.uniform(-.024, .024, (12, 2)))]
BRD = [(x, CY + .28, FL + 2.02, 0) for x in (-3.0, -.60, 1.80)]
ITEMS = ((('BIG ANTLER', '5'), ('LIL ANTLER', '3'), ('VEGGIE HOOF', '4')), (('FRIES', '2'), ('ONION RINGS', '2'), ('CORN DOG', '3')), (('COLA', '1'), ('SHAKE', '3'), ('COCOA', '2')))
@piece('menu', 7.6, 3600, (0, CY + .28, FL + 2.02, 0), vox=.0023)
def _(c): c.box((-.60, 0, 0), (7.35, .16, .82), wood(BRN, BRN2), .04); [c.rod((x, 0, .80), (x, 0, CH - FL - 2.02), .016, IRON) for x in (-3.9, -1.8, .6, 2.7)]
for k in range(3): piece('items%d' % k, 2.4, 3600, BRD[k])(lambda c, k=k: (c.text(('BURGERS', 'SIDES', 'DRINKS')[k], (0, -.112, .66), .125, 0xC23A2E, .010), [(c.text(t, (-.22, -.112, .47 - j * .165), .088, BLACK, .008), c.text(p, (.92, -.112, .47 - j * .165), .092, 0xC23A2E, .008)) for j, (t, p) in enumerate(ITEMS[k])]))
glows('BurgerBoard', 0xFFF0CC, .7, 2.4, 60, *BRD)(lambda c: c.box((0, -.085, .05), (2.28, .04, .72), 0, .010))
# ---------------------------------------------------------------- the kitchen
again(SHOP, DINER, 'range', 2.8, 3000, (-1.6, Y1 - .42, FL, 0)); again(SHOP, DINER, 'hood', 3.4, 1500, (-1.6, Y1 - .40, CH - .42, 0))
@piece('fryer', 1.6, 2400, (.35, Y1 - .42, FL, 0))
def _(c):
    q = wood(STEEL, STEEL2); c.box((0, 0, 0), (1.05, .70, .90), q, .03); c.box((0, .30, .88), (1.05, .08, .32), q, .02); c.box((0, -.36, .20), (.95, .03, .50), wood(0xC8CED2, STEEL2), .02); [c.box((g * .25, -.02, .885), (.40, .48, .03), 0x8E5A1E, .01) for g in (-1, 1)]
    for g in (-1, 1): c.box((g * .25, .0, .90), (.32, .34, .09), STEEL2, .02); c.rod((g * .25, -.17, .97), (g * .25, -.46, 1.03), .016, BLACK); rng = np.random.default_rng(5 + g); [c.rod((g * .25 + x, y, .97), (g * .25 + x + .05, y + .02, .995), .010, 0xF2C95A) for x, y in rng.uniform(-.12, .11, (16, 2))]; c.ball((g * .25, -.38, .78), (.03, .02, .03), 0xC23A2E)
@piece('prep', 2.4, 2600, (2.0, Y1 - .38, FL, 0))
def _(c): counter(c, 1.8, .66, .92, 0xC8CED2, 0x9AA4AA, wood(STEEL, STEEL2), 3); [c.box((-.62 + k * .30, .04, .925), (.26, .30, .08), STEEL2, .015) for k in range(4)]; [c.ball((-.62 + k * .30, .04, .99), (.11, .13, .05), q, .02, lump=.01) for k, q in enumerate((0x6FA544, 0xC8402E, 0xF2BE3C, 0xE8D9C8))]; c.box((.66, 0, .925), (.36, .26, .03), PINE, .01)
@piece('buns', 2.4, 2600, (2.0, Y1 - .14, FL + 1.55, 0))
def _(c): c.box((0, -.10, 0), (1.8, .28, .04), wood(STEEL, STEEL2), .01); [c.box((x, -.02, -.16), (.03, .10, .18), STEEL2, .006) for x in (-.75, .75)]; [c.ball((-.75 + k * .165, -.10 + .05 * (j - .5), .075 + j * .075), (.080, .080, .052), wood(0xDB9A4C, 0xB26E2A), .01) for j in range(2) for k in range(10 - j)]
@piece('fridge', 2.4, 1500, (IX - .46, Y1 - .44, FL, 0))
def _(c): q = wood(0xD6DBDE, 0xACB4B8); c.box((0, 0, 0), (.80, .74, 2.05), q, .05); [c.box((0, -.37, z), (.74, .05, h), q, .03) for z, h in ((.10, 1.05), (1.20, .78))]; [c.rod((-.29, -.42, z), (-.29, -.42, z + .35), .016, CHROME) for z in (.70, 1.28)]
@piece('sauce', 1.2, 1500, (-3.55, Y1 - .34, FL + .925, 0))
def _(c): [(c.cyl((-.42 + k * .17, 0, 0), .055, .24, q, .015), c.lathe([(0, .24), (.04, .24), (.012, .32), (0, .32)], CREAM, (-.42 + k * .17, 0, 0), .004)) for k, q in enumerate((0xC0281E, 0xE2AE2C, 0xF1EDE2, 0xC0281E, 0xE2AE2C, 0x5A3222))]
piece('prep2', 2.0, 2000, (-3.55, Y1 - .38, FL, 0))(lambda c: counter(c, 1.5, .66, .92, 0xC8CED2, 0x9AA4AA, wood(STEEL, STEEL2), 3))
# ---------------------------------------------------------------- the front of the house
@piece('moosewall', 2.2, 4200, (-IX + .06, 4.95 - .45, FL + 2.18, 90, 1.25), (IX - .06, 2.45, FL + 2.10, -90, 1.25))
def _(c): c.slab([(-.20, -.30), (.20, -.30), (.27, .12), (0, .24), (-.27, .12)], .05, wood(OAK, OAK2), (0, -.02, 0), .02); moosehead(c, -.13)
@piece('poster', 1.6, 2600, (-IX + .045, 2.45, FL + 2.0, 90))
def _(c):
    label(c, 1.3, .95, OCHR, [('THE BIG ANTLER', 0, -.32, .105, 0x8E241C)], wood(0xC23A2E, 0x92261E), .05, .03)
    with c.at((0, -.05, .08)): burgerlogo(c)
@piece('bins', 1.8, 1800, (-1.25, .52, FL, 180))
def _(c): c.box((0, 0, 0), (.95, .50, 1.12), wood(BRN, BRN2), .04); [(c.box((g * .23, -.25, .62), (.36, .03, .26), BLACK, .02), c.box((g * .23, -.262, .66), (.32, .02, .18), wood(ORANGE, ORANGE2), .01)) for g in (-1, 1)]; c.text('THANK YOU', (0, -.258, .99), .075, CREAM, .008); [c.box((0, 0, 1.12 + .016 * k), (.44, .32, .014), BRN2 if k % 2 else ORANGE, .005) for k in range(6)]
piece('mat', 1.8, 300, (0, .80, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.25, .70, .018), checks(BRN, BRN2, .14, OCHR, .010), .008))
piece('plant', 1.5, 1500, (1.30, .50, FL, 0, 1.3), (3.72, 5.62, FL, 50, 1.25))(lambda c: pot_plant(c, 13, .16))
def solids():
    return boxes('BurgerInside-colonly', [R.floor(), (CX, CY, FL, CL + .1, .84, 1.35), (-1.6, Y1 - .42, FL, 1.95, .84, 1.0), (.35, Y1 - .42, FL, 1.1, .76, 1.2), (2.0, Y1 - .38, FL, 1.9, .72, 1.2), (IX - .46, Y1 - .44, FL, .84, .80, 2.1), (-3.55, Y1 - .38, FL, 1.6, .72, 1.2), (-1.25, .52, FL, 1.0, .55, 1.2), (1.30, .50, FL, .42, .42, .9), (3.72, 5.62, FL, .42, .42, .9)] + [(x, y, FL, 1.12, .70, .8) for x, y, g in BO] + [(x, y + s * .74, FL, 1.28, .50, 1.1) for x, y, g in BO for s in (-1, 1)])
VIEWS = {'in': ((0, .5, 1.75), (-.4, 6, 1.5)), 'left': ((-.6, 4.4, 1.75), (-4.6, 2.2, 1.0)), 'counter': ((.4, 3.9, 1.75), (-.8, 6.2, 1.5)), 'kitchen': ((2.6, 6.4, 1.8), (-1.2, 8.7, 1.1)), 'right': ((.4, 4.6, 1.75), (4.8, 2.2, 1.0)), 'front': ((1.6, 4.7, 1.8), (-.8, 0, 1.0))}
if __name__ == '__main__': SHOP.build('clay_burger_in', None, solids, views=VIEWS, size=2048)
