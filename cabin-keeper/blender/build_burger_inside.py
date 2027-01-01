"""
Inside Burger Moose in clay: booths by the windows, the counter with two tills under the lit menu, the kitchen behind it, the drinks, the bins and the
moose himself on the wall. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_burger_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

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
@piece('till', 1.3, 2800, *[(x, CY + .10, FL + 1.055, 180) for x in (-1.75, .15)], vox=.0022)
def _(c):   # 1974's finest: beige, humming, wrong on Tuesdays
    b, d = wood(0xE6D6B4, 0xBFA97E, 8, .4), wood(BRN, BRN2); c.box((0, 0, 0), (.46, .42, .11), d, .02); c.box((0, -.214, .03), (.40, .012, .06), BRN2, .006); c.ball((0, -.224, .06), (.030, .010, .008), CHROME)
    with c.at((0, -.01, .125), ax=16):
        c.box((0, 0, -.03), (.44, .36, .10), b, .03)
        for i in range(5):
            for j in range(4): c.box((-.165 + i * .058, -.125 + j * .058, .066), (.044, .044, .022), (CREAM, CREAM, OCHR, CREAM)[j] if i < 4 else (0xC23A2E, ORANGE, 0x4E8A6A, 0x4E8A6A)[j], .008)
        c.box((.165, -.04, .066), (.065, .20, .012), BRN2, .006); [c.box((.165, -.11 + k * .046, .074), (.045, .026, .010), ORANGE, .004) for k in range(4)]
    c.box((0, .14, .20), (.40, .13, .16), b, .03); c.box((-.03, .072, .245), (.27, .012, .080), 0x2A2A26, .006); c.text('7.50', (-.02, .064, .285), .055, 0xFF9A4A, .004); c.box((.145, .13, .355), (.06, .04, .10), 0xFBF8EE, .006); c.box((-.12, .14, .36), (.05, .05, .03), OCHR, .01)

piece('fountain', 1.4, 1700, (2.45, CY + .08, FL + 1.055, 0))(fountain)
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
for k in range(3): piece('items%d' % k, 2.4, 3600, BRD[k])(lambda c, k=k: (c.text(('BURGERS', 'SIDES', 'DRINKS')[k], (0, -.112, .66), .125, 0xC23A2E, .010, wall=-.105), [(c.text(t, (-.22, -.112, .47 - j * .165), .088, BLACK, .008, wall=-.105), c.text(p, (.92, -.112, .47 - j * .165), .092, 0xC23A2E, .008, wall=-.105)) for j, (t, p) in enumerate(ITEMS[k])]))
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
@piece('moosewall', 1.7, 5200, (-IX + .06, 4.50, FL + 2.02, 90), vox=.0022)
def _(c):   # the one on the sign
    c.slab([(-.20, -.26), (.20, -.26), (.27, .14), (0, .26), (-.27, .14)], .05, wood(OAK, OAK2), (0, -.02, 0), .02); s = Sitter(c, 0, .03, 1.85)
    with c.at((0, -.16, .06), ax=-6): s.moose()
    plate(c, .30, -.215, 'MORRIS', .042, -.050)
def stack(c, r):   # one Big Antler, r across the middle, its bottom on z 0
    b, m = wood(0xDB9A4C, 0xB26E2A, 6 / r, .5), wood(0x6E3E26, 0x4A2614, 14 / r, .7); L = lambda z, h, q, w=1.0, k=.2: c.ball((0, 0, z * r), (w * r, w * r, h * r), q, k * r * .1)
    wavy = lambda z, h, q, n, w, amp: c.P(lambda x, y, Z: np.maximum(np.hypot(x, y) - r * (w + amp * np.sin(np.arctan2(y, x) * n)), np.abs(Z - r * (z + amp * 1.2 * np.sin(np.arctan2(y, x) * n + 1) * np.clip(np.hypot(x, y) / r - .5, 0, 1))) - h * r) * .7, q, (-1.2 * r, 1.2 * r, -1.2 * r, 1.2 * r, (z - .15) * r, (z + .15) * r), .004)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .16 * r), (1.0 * r, 1.0 * r, .24 * r)), z - .24 * r, .05 * r), b, (-r, r, -r, r, -.1 * r, .26 * r), .003)
    wavy(.29, .030, 0x7AB04A, 11, 1.04, .06); L(.42, .13, m, 1.02); c.box((0, 0, .53 * r), (1.62 * r, 1.62 * r, .035 * r), 0xF2BE3C, .02 * r); [c.ball((x * r * .84, y * r * .84, .46 * r), (.10 * r, .10 * r, .10 * r), 0xF2BE3C, .02 * r) for x, y in ((-1, -1), (1, -1), (0, -1.12))]
    L(.64, .05, 0xD0402E, .96); L(.76, .13, m, 1.0); wavy(.88, .028, 0x7AB04A, 13, 1.03, .06)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .90 * r), (1.05 * r, 1.05 * r, .62 * r)), .92 * r - z, .06 * r), b, (-1.1 * r, 1.1 * r, -1.1 * r, 1.1 * r, .85 * r, 1.55 * r), .003); rng = np.random.default_rng(4)
    for a, e in zip(rng.uniform(0, tau, 46), rng.uniform(.30, 1.4, 46)): c.ball((1.03 * r * math.cos(a) * math.cos(e), 1.03 * r * math.sin(a) * math.cos(e), .90 * r + .63 * r * math.sin(e)), (.045 * r, .045 * r, .035 * r), 0xF6E6BC, .001)
@piece('poster', 1.3, 2600, (-IX + .045, 2.45, FL + 2.0, 90))
def _(c):
    def ground(p):
        a = np.arctan2(p.z + .10, p.x); p.col = mix(paint(len(p.x), OCHR), 0xF2CE78, ss(np.sin(a * 18), -.2, .2)); p.lay(p.z + .26 - .03 * np.sin(p.x * 6), 0xB4603A); p.lay(blob(p.x, p.z, 0, -.255, .42, .035), 0x7E3A20, a=.6)
    with painted(c, 1.24, .92, -.012, .6):
        canvas(c, 1.24, .92, ground, .9)
        with c.at((0, .30, -.245), ax=9): stack(c, .285)
        c.text('THE BIG ANTLER', (0, -.40, -.385), .098, CREAM, .006); c.text('BRING A FRIEND', (.0, -.40, .405), .046, 0x8E241C, .004)
    moulded(c, 1.24, .92, 0xC23A2E, 0x92261E, .055, carved=False)
@piece('statue', 1.9, 7000, (1.42, .66, FL, 180), vox=.0022)
def _(c):   # by the door, so nobody forgets
    w = wood(0xC23A2E, 0x92261E); c.cyl((0, 0, 0), .30, .10, BRN, .02); c.cyl((0, 0, .09), .25, .55, w, .02); [c.torus((0, 0, z), .255, .018, OCHR) for z in (.14, .60)]; c.box((0, -.235, .22), (.42, .05, .32), BRN, .015); c.text('SEEN IT.', (0, -.262, .452), .056, CREAM, .008); c.text('EATEN IT?', (0, -.262, .312), .046, CREAM, .008)
    with c.at((0, 0, .65)): stack(c, .29)
    for g in (-1, 1):
        A = np.array([(.020, .0), (.085, .050), (.130, .045), (.205, .045), (.262, .075), (.226, .088), (.275, .125), (.230, .124), (.262, .172), (.212, .156), (.222, .210), (.180, .172), (.168, .218), (.142, .166), (.116, .166), (.108, .115), (.060, .085), (.010, .040)]) * (g * 1.25, 1.25); c.P(lambda x, y, z, A=A: smax(poly2(x, z - 1.03, A) - .006, np.abs(y) - .016, .012), wood(0xE6D2A2, 0xB89A62, 14, .5), (min(0, g * .36), max(0, g * .36), -.03, .03, 1.0, 1.32), .012)
def nora(c, turn=0, k=1.2, z=.03):
    s = Sitter(c, 0, z, k, turn=turn)
    with s.head():
        s.face('tan', .97, brow=0x6A3A1E, lip=0x8A2C26); s.hair(0x8A4A26, 'bun')
        c.box((0, -.010 * k, .088 * k), (.205 * k, .13 * k, .070 * k), 0xF6F2E8, .012 * k); c.box((0, -.078 * k, .090 * k), (.17 * k, .02 * k, .024 * k), 0xC23A2E, .003)
    with s.body(): s.dressed(ORANGE, ORANGE2, neck='tan', lapels=False); s.on([(.060, -.200), (.135, -.200), (.135, -.232), (.060, -.232)], .010, CREAM)
for k, (y, n) in enumerate(((3.22, 'MAY'), (2.56, 'APRIL'), (2.12, 'MARCH'), (1.68, 'FEB'), (1.24, 'JAN'))):   # there is only one employee
    piece('month%d' % k, .85 if k == 0 else .6, 2200 if k == 0 else 1200, (IX - .040, y, FL + (1.98 if k == 0 else 1.92), -90))(lambda c, k=k, n=n: portrait(c, .50, .58, lambda c: nora(c, -6), (0xD9A544, 0x8E6420, 0xF2D898), name='NORA, ' + n, plate_w=.34) if k == 0 else portrait(c, .29, .33, lambda c: nora(c, (0, 6, -4, 9, -10)[k], .68, .015), ((0x8FB6A0, 0x4E7A66, 0xC6E0CC), (0xC98A6A, 0x7E4A34, 0xE8BE9E))[k % 2], (OAK, OAK2), n, .035, plate_w=.17, carved=False))
piece('monthsign', 1.7, 1700, (IX - .045, 2.35, FL + 2.52, -90))(lambda c: label(c, 2.0, .20, BRN, [('EMPLOYEE OF THE MONTH', 0, 0, .105, CREAM)], ORANGE, .04))
@piece('challenge', 1.2, 4200, (IX - .045, 4.62, FL + 1.98, -90), vox=.0022)
def _(c):
    frame(c, 1.00, 1.10, lambda x, y, z: mix(paint(len(x), 0x303634), 0x8A8A80, .18 * ss(noise(x, y, z, 8), 0, 1)), 0xC23A2E, 0x92261E)
    for w, z, s_, q in (('BIG ANTLER', .42, .095, 0xF2CE5A), ('CHALLENGE', .32, .086, 0xF2CE5A), ('EAT SIX.  GET A HAT.', .215, .044, CREAM), ('TRIED  212', -.375, .060, CREAM), ('FINISHED  3', -.460, .060, 0xF2CE5A)): c.text(w, (0, -.022, z), s_, q, .005)
    def won(i):
        def f(c):
            s = Sitter(c, 0, .010, .54, turn=(8, -8, 0)[i])
            with s.head():
                s.face(('fair', 'dark', 'fair')[i], (1.15, .95, 1.1)[i], brow=(0x7A4A2A, 0x1C130F, 0xB9B2A4)[i], old=i == 2); s.hair((0x7A4A2A, 0x2A1D18, 0xCFCDC8)[i], ('short', 'curly', 'bun')[i]); (s.beard(0x7A4A2A, .5), s.tache(0x7A4A2A)) if i == 0 else s.glasses() if i == 2 else None
            with s.body(): s.dressed((0x4E7A4E, 0x4E8FB8, 0x8E5AA8)[i], neck=('fair', 'dark', 'fair')[i], lapels=False, open_=False)
        return f
    for i in range(3): snap(c, -.30 + .30 * i, -.07, won(i), (0xE8D8A8, 0xB9C8B0, 0x9CC4D8)[i], (-4, 3, -2)[i], .26, -.022)
@piece('condiments', .9, 1900, *[(x + g * .30, y + .10, TB, 90 if g < 0 else -90) for x, y, g in BO], vox=.0022)
def _(c):
    for x, q in ((-.075, 0xC0281E), (0, 0xE2AE2C)): c.lathe([(0, 0), (.030, 0), (.032, .105), (.018, .125), (0, .125)], q, (x, 0, 0), .005); c.lathe([(0, .120), (.018, .120), (.005, .165), (0, .165)], q, (x, 0, 0), .002)
    c.box((.095, 0, 0), (.095, .085, .125), wood(STEEL, STEEL2), .012); c.box((.095, -.040, .020), (.066, .012, .085), 0xFBF8EE, .003); c.box((.095, -.046, .040), (.020, .006, .045), 0xE6DFCF, .002)
@piece('rack', 1.4, 3200, (.10, Y1 - .05, FL + 1.98, 0), vox=.0022)
def _(c):   # over the fryer
    c.box((0, -.02, 0), (1.10, .035, .06), wood(STEEL, STEEL2), .008)
    for x, kind in ((-.42, 'pan'), (-.18, 'flip'), (.0, 'ladle'), (.17, 'flip'), (.40, 'pan')):
        c.rod((x, -.02, .02), (x, -.065, .035), .008, CHROME)
        if kind == 'pan': c.rod((x, -.055, .02), (x, -.055, -.16), .014, BLACK); c.P(lambda X, Y, Z, x=x: smax(np.hypot(X - x, Z + .29) - .135, np.abs(Y + .055) - .020, .008) , wood(0x4A4E54, 0x2E3236), (x - .14, x + .14, -.08, -.03, -.43, -.15), .003); c.torus((x, -.078, -.29), .125, .010, 0x5A6066, 1)
        elif kind == 'flip': c.rod((x, -.055, .02), (x, -.055, -.20), .011, OAK2); c.box((x, -.055, -.36), (.085, .012, .17), STEEL, .005); [c.box((x - .022 + j * .022, -.062, -.33), (.008, .006, .09), STEEL2, .002) for j in range(3)]
        else: c.rod((x, -.055, .02), (x, -.055, -.27), .009, STEEL); c.ball((x, -.070, -.305), (.050, .045, .045), STEEL)
@piece('radio', .9, 1700, (-2.98, Y1 - .30, FL + .925, 8), vox=.0022)
def _(c): c.box((0, 0, 0), (.30, .13, .18), wood(0x4E9A8E, 0x2F6A62), .03); c.box((-.055, -.066, .035), (.15, .010, .115), CREAM, .008); [c.box((-.055, -.073, .050 + j * .018), (.13, .006, .006), BRN2, .001) for j in range(5)]; [c.ball((.085, -.070, z), (.024, .016, .024), CREAM) for z in (.055, .120)]; c.line([(-.11, 0, .175), (-.09, 0, .225), (.09, 0, .225), (.11, 0, .175)], .009, CHROME); c.rod((.12, .03, .17), (.20, .03, .42), .004, CHROME)
@piece('grill', 1.4, 1900, (-1.6, Y1 - .46, FL + .968, 0), vox=.0022)
def _(c): m = wood(0x6E3E26, 0x4A2614, 40, .7); [c.ball((x, y, .012), (.060, .060, .016), m) for x in (-.42, -.27, -.12) for y in (-.10, .06)]; [c.box((x, .06, .022), (.085, .085, .007), 0xF2BE3C, .003) for x in (-.42, -.12)]; [c.ball((.10 + .035 * math.cos(a) * (1 + a % 1), .02 + .055 * math.sin(a * 1.7), .008), (.020, .008, .008), 0xF0DEB0) for a in np.arange(14) * .9]; c.box((.33, -.02, .003), (.075, .11, .006), STEEL, .003); c.rod((.33, -.07, .012), (.35, -.30, .045), .010, BLACK)
@piece('toys', 1.0, 4200, (1.62, CY - .06, FL + 1.055, 0), vox=.0021)
def _(c):   # little wooden cars, one with every Lil Antler
    c.box((0, .06, 0), (.62, .22, .035), wood(BRN, BRN2), .008); c.box((0, .115, .03), (.62, .11, .075), wood(BRN, BRN2), .008); c.box((0, .175, .03), (.62, .02, .36), 0xC23A2E, .008); c.text('COLLECT', (0, .163, .315), .062, CREAM, .005); c.text('ALL FOUR', (0, .163, .235), .062, 0xF6D67A, .005)
    for x, y, z, q, kind in ((-.17, 0, .037, 0xC23A2E, 0), (.14, 0, .037, 0x4E8FB8, 1), (-.13, .110, .107, 0xE9B53E, 2), (.17, .110, .107, 0x5C8A62, 3)):
        c.box((x, y, z + .018), (.135, .058, .035), q, .012); c.box((x + (.022 if kind in (1, 2) else 0), y, z + .045), (.060 + .03 * (kind == 0), .050, .034), CREAM if kind in (1, 3) else mixhex(q, .8), .010); [c.rod((x + u, y - .033, z + .017), (x + u, y + .033, z + .017), .017, BLACK) for u in (-.042, .042)]; [c.ball((x + u, y - .035, z + .017), .008, CREAM) for u in (-.042, .042)]
cardbacks(SHOP, ((-3.65, 1.35, 'SEE YOU SOON', 0xC23A2E), (3.65, 1.35, 'SAUCE ON CHIN?', 0xE8772C), (1.75, 1.35, 'WRAP UP WARM', 0x4E8A6A)), .92, .50, .100)
@piece('bins', 1.8, 1800, (-1.25, .52, FL, 180))
def _(c): c.box((0, 0, 0), (.95, .50, 1.12), wood(BRN, BRN2), .04); [(c.box((g * .23, -.25, .62), (.36, .03, .26), BLACK, .02), c.box((g * .23, -.262, .66), (.32, .02, .18), wood(ORANGE, ORANGE2), .01)) for g in (-1, 1)]; c.text('THANK YOU', (0, -.258, .99), .075, CREAM, .008); [c.box((0, 0, 1.12 + .016 * k), (.44, .32, .014), BRN2 if k % 2 else ORANGE, .005) for k in range(6)]
piece('mat', 1.8, 300, (0, .80, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.25, .70, .018), checks(BRN, BRN2, .14, OCHR, .010), .008))
piece('plant', 1.5, 1500, (3.72, 5.62, FL, 50, 1.25))(lambda c: pot_plant(c, 13, .16))
def solids():
    return boxes('BurgerInside-colonly', [R.floor(), (CX, CY, FL, CL + .1, .84, 1.35), (-1.6, Y1 - .42, FL, 1.95, .84, 1.0), (.35, Y1 - .42, FL, 1.1, .76, 1.2), (2.0, Y1 - .38, FL, 1.9, .72, 1.2), (IX - .46, Y1 - .44, FL, .84, .80, 2.1), (-3.55, Y1 - .38, FL, 1.6, .72, 1.2), (-1.25, .52, FL, 1.0, .55, 1.2), (1.42, .66, FL, .62, .62, 1.3), (3.72, 5.62, FL, .42, .42, .9)] + [(x, y, FL, 1.12, .70, .8) for x, y, g in BO] + [(x, y + s * .74, FL, 1.28, .50, 1.1) for x, y, g in BO for s in (-1, 1)])
VIEWS = {'in': ((0, .5, 1.75), (-.4, 6, 1.5)), 'left': ((-.6, 4.4, 1.75), (-4.6, 2.2, 1.0)), 'counter': ((.4, 3.9, 1.75), (-.8, 6.2, 1.5)), 'kitchen': ((2.6, 6.4, 1.8), (-1.2, 8.7, 1.1)), 'right': ((.4, 4.6, 1.75), (4.8, 2.2, 1.0)), 'months': ((2.6, 2.6, 1.8), (4.8, 2.5, 2.0)), 'morris': ((-2.7, 3.6, 1.8), (-4.8, 4.0, 2.0)), 'big': ((3.2, 4.4, 1.8), (4.8, 4.7, 2.0)), 'statue': ((.6, 2.6, 1.7), (1.5, .6, .9)), 'hob': ((-.9, 7.3, 1.8), (-1.4, 9.0, .8)), 'toys': ((1.3, 4.8, 1.7), (1.6, 5.7, 1.2)), 'front': ((1.6, 4.7, 1.8), (-.8, 0, 1.0))}
if __name__ == '__main__': SHOP.build('clay_burger_in', None, solids, views=VIEWS, size=2048)
