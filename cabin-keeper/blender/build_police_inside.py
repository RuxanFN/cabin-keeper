"""
Inside the police station in clay: pine panelling, the front desk with its bell, two desks, a map of the valley, the notice board (MISSING: one moose),
filing cabinets, coffee and doughnuts, and a cell nobody has slept in but the sergeant. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_police_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from build_burger import moosehead

E, SHOP, R = inside('police'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
KN, KN2, NAVY, NAVY2 = 0xB07A48, 0x84552E, 0x2F4A72, 0x203454; panel_ = grain(KN, KN2, 2, 34, .5)
R.checker(0xD8CDB4, 0xC2B596, 0x7E8C7A, 0x68766A, .60); room_walls(R, KN, KN2, 0xE6DCC0, 0xD2C49E, h=1.25, board=.22); R.casings(wood(0x9A4630, 0x6E2E1E)); R.ceiling(0xF0E8D4, 0xDDD2B8); R.beams((1.9, 4.5, 7.1), 0x7A5234, 0x4E3320)
tube_lights(SHOP, E, 'PoliceTube', [(x, y, CH, 0) for x in (-3.3, 3.3) for y in (3.2, 5.8)] + [(0, 5.8, CH, 0)], power=1.9)
# ---------------------------------------------------------------- the front desk
CX, CY = -.4, 3.15
piece('counter', 4.2, 5200, (CX, CY, FL, 0))(lambda c: (counter(c, 3.7, .70, 1.08, OAK, OAK2, grain(0x6A4228, 0x41261A, 0, 26, .5), 5), c.box((0, -.40, .97), (3.72, .03, .05), BRASS, .01)))
@piece('desksign', 1.8, 1400, (CX, CY - .20, FL + 1.09, 0))
def _(c): c.box((0, .03, 0), (.94, .09, .03), OAK2, .01); c.box((0, .02, .02), (.90, .05, .17), NAVY, .02); c.text('FRONT DESK', (0, -.008, .105), .088, CREAM, .008)
@piece('deskthings', 2, 3600, (CX, CY, FL + 1.085, 0))
def _(c):
    with c.at((1.25, .02, 0), az=180): telephone(c, BLACK)
    c.cyl((-.85, -.12, 0), .07, .02, OAK2, .006); c.lathe([(0, .02), (.058, .02), (.05, .05), (.028, .07), (0, .074)], BRASS, (-.85, -.12, 0), .004); c.ball((-.85, -.12, .082), .010, BRASS)
    with c.at((-1.35, .05, 0), az=12): paperstack(c, 2)
    c.box((.75, .05, 0), (.42, .30, .03), 0x6E2E26, .008); c.box((.75, .05, .025), (.38, .27, .025), 0xF6F0E0, .008); [c.box((.75 + g * .09, .14 - k * .035, .049), (.13, .007, .003), 0x4A5470, .001) for g in (-1, 1) for k in range(6)]
piece('mug', .9, 350, (CX + 1.55, CY - .10, FL + 1.085, 40), (-4.35, 5.30, FL + .75, 0), (-1.65, 7.02, FL + .75, 90))(lambda c: mug(c, NAVY))
piece('flag', 2.6, 2200, (-2.95, Y1 - .55, FL, 0), (2.02, 3.10, FL, 0))(lambda c: flag(c, 2.25, (0x2F6B45, 0xF1EDE2, 0x2F6B45)))
piece('waiting', 1.5, 1300, *[(IX - .42, y, FL, -90) for y in (.85, 1.50, 2.15)])(lambda c: side_chair(c, 0x7A3B2A))
# ---------------------------------------------------------------- the desks
DK = [(-3.75, 5.35), (-1.05, 7.05)]
piece('desk', 1.8, 2600, *[(x, y, FL, 0) for x, y in DK])(lambda c: desk(c, 1.55, .74)); piece('chair', 1.4, 1500, *[(x, y + .72, FL, a) for (x, y), a in zip(DK, (14, -20))])(lambda c: office_chair(c, 0x4A5A48))
piece('type', 1.1, 1700, *[(x - .05, y + .02, FL + .75, 180) for x, y in DK])(typewriter); piece('dlamp', 1, 900, *[(x + .60, y - .12, FL + .75, 180) for x, y in DK])(desk_lamp)
glows('PoliceDesk', 0xFFD890, 2.0, 1, 60, *[(x + .60, y - .12, FL + .75, 180) for x, y in DK])(lambda c: c.ball((0, -.03, .285), (.035, .035, .030), 0))
piece('phone', 1, 800, (DK[0][0] - .55, DK[0][1] + .08, FL + .75, 170), (DK[1][0] - .18 - .42, DK[1][1] - .20, FL + .75, 200))(lambda c: telephone(c, 0x7E231F)); piece('stack', 1, 500, (DK[0][0] + .42, DK[0][1] + .17, FL + .75, 10), (DK[1][0] + .38, DK[1][1] + .16, FL + .75, -8))(lambda c: paperstack(c, 3))
piece('files', 1.5, 1500, *[(x, Y1 - .34, FL, 0) for x in (-5.35, -4.85, -4.35, -3.85)])(lambda c: cabinet(c))
@piece('radio', 1.4, 1700, (-4.85, Y1 - .34, FL + 1.325, 0))
def _(c): c.box((0, 0, 0), (.72, .36, .36), wood(0x5A6A5C, 0x424E44), .03); c.box((-.16, -.185, .06), (.30, .02, .24), BLACK, .01); [c.box((-.16, -.198, .085 + k * .04), (.26, .01, .012), STEEL2, .003) for k in range(5)]; [c.ball((.12 + .13 * i, -.19, .11), (.035, .025, .035), CREAM) for i in range(2)]; c.box((.185, -.185, .20), (.24, .02, .09), 0xF2D27A, .008); c.rod((.30, .1, .34), (.34, .1, .95), .007, CHROME); c.box((-.48, -.05, 0), (.09, .09, .15), BLACK, .02)
# ---------------------------------------------------------------- the walls
@piece('map', 2.8, 4200, (-1.05, Y1 - .04, FL + 2.12, 0))
def _(c):
    def land(x, y, z): q = mix(paint(len(x), 0xCFDCB0), 0x9EBB86, ss(noise(x, y * 0, z, 5), -.2, .6)); q = mix(q, 0xF4F4F0, ss(noise(x + 2, y * 0, z, 6.1), .45, .7)); q = np.where((np.abs(z - .25 * np.sin(x * 3.2) - .02) < .020)[:, None], rgb(0x5A9AC8), q); return np.where((np.abs(z + .5 * x - .10 * np.sin(x * 7)) < .011)[:, None], rgb(0xC8463A), q)
    frame(c, 2.3, 1.30, land); [c.ball((x, -.030, z), .022, q) for x, z, q in ((-.6, .30, RED), (.1, -.05, RED), (.55, .1, 0x2F5C8A), (.75, -.35, YEL), (-.3, -.3, YEL))]; c.box((0, -.03, .70), (1.3, .04, .17), NAVY, .02); c.text('THE VALLEY', (0, -.056, .785), .10, CREAM, .008)
@piece('notice', 2.2, 4600, (-IX + .04, 3.1, FL + 1.98, 90))
def _(c):
    frame(c, 1.8, 1.15, lumpy(0xC99A62, 0x9A6E3C, .5, 40)); c.box((-.50, -.030, -.36), (.56, .012, .76), 0xF3E9CC, .004); c.text('MISSING', (-.50, -.040, .31), .075, RED, .005); c.text('ONE MOOSE', (-.50, -.040, -.24), .050, BLACK, .005); c.text('LARGE', (-.50, -.040, -.315), .040, BLACK, .004)
    for x, z, w, h, q in ((.18, .20, .42, .52, 0xF6F0E0), (.62, .24, .34, .42, 0xE8D8A8), (.20, -.30, .36, .40, 0xCFE0E8), (.62, -.26, .38, .46, 0xF6F0E0)): c.box((x, -.028, z - h / 2), (w, .010, h), q, .003); c.ball((x, -.036, z + h / 2 - .03), .014, RED); [c.box((x, -.034, z + h / 2 - .10 - k * .055), (w - .08, .006, .014), 0x6A6A74, .002) for k in range(5)]
    c.ball((-.50, -.036, .385), .014, 0x2F5C8A)
piece('moose', 1, 1700, (-IX + .088, 3.1 - .50, FL + 2.02, 90, .55))(lambda c: moosehead(c, .02))
piece('clock', 1.2, 800, (2.0, Y1 - .04, FL + 2.35, 0))(lambda c: clock(c, .19, wood(OAK, OAK2)))
@piece('fish', 1.5, 1900, (IX - .045, 3.55, FL + 2.0, -90))
def _(c): c.box((0, -.01, -.20), (1.10, .05, .40), wood(OAK, OAK2), .05); f = lambda x, y, z: mix(mix(paint(len(x), 0x7A9A8A), 0xE8DCC0, ss(-z, .0, .07)), 0x3E5448, .7 * ss(noise(x, y, z, 45), .3, .7) * (z > 0)); c.ball((0, -.07, 0), (.36, .055, .105), f, .01); c.slab([(0, 0), (.14, .13), (.10, 0), (.14, -.13)], .02, 0x5E7E6E, (.32, -.06, 0), .01); c.slab([(-.08, .08), (.10, .16), (.12, .07)], .016, 0x5E7E6E, (0, -.06, 0), .008); c.ball((-.26, -.112, .025), .014, BLACK); c.box((0, -.04, -.165), (.42, .02, .05), BRASS, .006)
piece('sheriff', 1.2, 900, (1.05, Y1 - .05, FL + 2.0, 0))(lambda c: (frame(c, .62, .80, 0xD8E2E4), c.ball((0, -.03, -.05), (.12, .03, .15), 0xE8B892), c.box((0, -.035, .06), (.34, .03, .035), 0x8A6A3E, .012), c.ball((0, -.035, .13), (.12, .03, .08), 0x8A6A3E), c.ball((0, -.025, -.32), (.24, .025, .14), 0x6A5A3A), c.ball((0, -.052, -.09), (.055, .015, .020), 0x6A4A32), [c.ball((g * .04, -.058, -.02), .010, BLACK) for g in (-1, 1)]))
# ---------------------------------------------------------------- coffee
piece('coffeetable', 1.8, 1500, (-IX + .38, 7.0, FL, 90))(lambda c: counter(c, 1.3, .56, .84, 0x6E7B6E, 0x55604F, wood(0xE2DCCB, 0xC2BAA6), 2))
again(SHOP, DINER, 'brewer', 1.6, 1900, (-IX + .36, 7.35, FL + .845, 90)); piece('donuts', 1, 1700, (-IX + .42, 6.72, FL + .845, 82))(donuts)
piece('bin', 1.4, 900, (-IX + .30, 6.05, FL, 0, .8), (IX - .32, 2.80, FL, 0, .8))(lambda c: bin_(c, 0x5A6A5C)); piece('plant', 1.5, 1500, (-IX + .42, .70, FL, 10, 1.35), (IX - .4, 5.0, FL, 60, 1.2))(lambda c: pot_plant(c, 9, .16))
# ---------------------------------------------------------------- the cell
X0, YC = 2.55, 5.75   # its corner; its door stands open
BARS = [(x, YC) for x in np.arange(X0, 3.35, .125)] + [(x, YC) for x in np.arange(4.35, IX, .125)] + [(X0, y) for y in np.arange(YC + .125, Y1, .125)]
@piece('bars', 3.6, 6400, (0, 0, FL, 0), vox=.0022)
def _(c):
    q = wood(0x4A4E54, 0x34373C, 9, .3); [c.rod((x, y, 0), (x, y, 2.45), .017, q) for x, y in BARS]
    for z in (.03, 1.15, 2.42): c.box(((X0 + 3.35) / 2, YC, z), (.86, .05, .06), q, .01); c.box(((4.35 + IX) / 2, YC, z), (IX - 4.35, .05, .06), q, .01); c.box((X0, (YC + Y1) / 2, z), (.05, Y1 - YC, .06), q, .01)
    for x in (3.35, 4.35): c.box((x, YC, 0), (.07, .07, 2.48), q, .012)
    c.box((3.85, YC, 2.42), (1.0, .05, .06), q, .01)
    with c.at((4.33, YC - .02, 0), az=-105): [c.rod((-x, 0, .06), (-x, 0, 2.36), .017, q) for x in np.linspace(.06, .92, 8)]; [c.box((-.49, 0, z), (.92, .045, .06), q, .01) for z in (.05, 1.12, 2.33)]; c.box((-.86, 0, 1.0), (.14, .07, .22), BRASS, .02)
piece('cot', 2.2, 1900, (IX - .40, 7.65, FL, 90))(lambda c: cot(c)); piece('pillowcat', 1, 1500, (IX - .38, 7.35, FL + .55, -60, .8))(lambda c: creature(c, 0x8A8E96, None, ears='point', s=.7, collar=NAVY, muzzle=.026))
@piece('cellthings', 1.3, 1400, (3.0, Y1 - .30, FL, 0))
def _(c): c.box((0, .08, .42), (.44, .36, .10), 0xF1EDE2, .04); c.box((0, .22, .46), (.44, .06, .20), 0xF1EDE2, .02); c.rod((0, .10, 0), (0, .10, .45), .06, 0xE2DCCE); c.line([(0, .20, .56), (0, .14, .68), (0, .05, .62)], .014, CHROME)
@piece('tally', 1.3, 900, (4.2, Y1 - .045, FL + 1.75, 0))
def _(c): [(c.rod((-.3 + k * .3 + j * .045, -.004, 0), (-.3 + k * .3 + j * .045 + .005, -.004, .16), .007, 0x6A5A48), c.rod((-.32 + k * .3, -.005, .03), (-.12 + k * .3, -.005, .13), .007, 0x6A5A48) if j == 0 else None) for k in range(3) for j in range(4)]
piece('mat', 1.8, 400, (0, .80, FL + .002, 0))(lambda c: (c.box((0, 0, 0), (1.30, .74, .018), NAVY2, .008), c.text('WIPE BOOTS', (0, 0, .018), .11, 0xC9B26A, .003, up=True)))
def solids():
    return boxes('PoliceInside-colonly', [R.floor(), (CX, CY, FL, 3.78, .80, 1.3), (IX - .42, 1.5, FL, .56, 1.9, .95), (-4.6, Y1 - .34, FL, 2.0, .62, 1.9), (-IX + .38, 7.0, FL, .64, 1.36, 1.4), (-IX + .30, 6.05, FL, .4, .4, .7), (IX - .32, 2.80, FL, .4, .4, .7), (-IX + .42, .70, FL, .42, .42, .9), (IX - .4, 5.0, FL, .42, .42, .9), (-2.95, Y1 - .55, FL, .3, .3, 2.2), (2.02, 3.1, FL, .3, .3, 2.2),
        ((X0 + 3.35) / 2, YC, FL, .86, .08, 2.5), ((4.35 + IX) / 2, YC, FL, IX - 4.35, .08, 2.5), (X0, (YC + Y1) / 2, FL, .08, Y1 - YC, 2.5), (IX - .40, 7.65, FL, .74, 1.96, .55), (3.0, Y1 - .25, FL, .46, .5, .7), (4.46, YC - .49, FL, .28, .92, 2.4)] + [(x, y, FL, 1.6, .78, .9) for x, y in DK] + [(x, y + .74, FL, .5, .5, .9) for x, y in DK])
VIEWS = {'in': ((.1, .45, 2.05), (-.6, 6, 1.5)), 'left': ((.9, 1.9, 2.0), (-5.6, 5.0, 1.3)), 'cell': ((2.4, 3.9, 2.0), (4.6, 7.6, 1.2)), 'desks': ((-2.2, 4.0, 2.0), (-3.6, 8.4, 1.3)), 'notice': ((-4.0, 3.0, 2.0), (-5.8, 3.0, 2.2)), 'back': ((1.6, 8.0, 2.1), (-2.5, 2.5, 1.2))}
if __name__ == '__main__': SHOP.build('clay_police_in', None, solids, views=VIEWS, size=2048)
