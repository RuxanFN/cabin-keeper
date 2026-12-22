"""
Hollis Oil & Gas's service bay in clay: the lift's runners, the tyre rack, the bench under its board of tools. The same layout the
plain one had (gas_station.py's _garage keeps the walls, the lamps' and the mechanic's markers). Its own model and its own map;
its x 0 is the bay's middle, 6.95 m left of the shop's door (gas_station.tscn puts it there). See clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_garage_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from build_hardware_inside import SHOP as HARDWARE, pegboard

IX, Y0, Y1, FL, CH = 2.65, .20, 6.80, .1034, 4.15
CX, X1 = -.75, IX                                          # the car's middle; the bench's wall
SHOP = Shop('GarageIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-2.4, .9, FL - .4, 3.15)])
RED, RED2, CRM, CRM2, BLUE, GRN, GRN2, YEL, STL, STL2, RUB, RUB2, BLACK, WD, WD2 = 0xC63B31, 0x93261F, 0xF0E8D4, 0xD4C8AC, 0x3A6EA8, 0x4A7A58, 0x2F5A40, 0xE8BA44, 0xAEB6BC, 0x737C84, 0x36343A, 0x57545A, 0x2C2A2E, 0xA8763F, 0x6E4826
cream, red, steel, rub = wood(CRM, CRM2, 6, .4), wood(RED, RED2, 7, .45), wood(STL, STL2, 12, .5), wood(RUB, RUB2, 14, .5)
R.brick('dado', FL, FL + 1.26, GRN, GRN2, .42, .21, 0x28503A); R.brick('blocks', FL + 1.26, CH, 0xE9DFC6, 0xD2C5A4, .42, .2065, 0xB5A98C, 10500)
R.rails((FL + 1.27, .04, .05, cream), (FL + .05, .05, .045, wood(BLACK, 0x1C1A1E))); R.ceiling(0xD9CDB2, 0xB3A687, .34)
@piece('doorframe', 3.4, 800, (0, 0, 0, 0))
def _(c): [c.box((x, Y0 + .02, FL), (.12, .07, 3.10), wood(YEL, 0xB98A24, 8), .025) for x in (-2.43, .93)]; c.box((-.75, Y0 + .02, 3.15), (3.48, .07, .12), wood(YEL, 0xB98A24, 8), .025)

# ---------------------------------------------------------------- the floor
STAINS = ((CX + .1, 4.5, .30, .7), (CX - .25, 4.1, .12, 1.2), (CX + .4, 3.4, .17, .8))
def slabcol(x, y, z):
    c = mix(paint(len(x), 0xA9A49B), 0x857F76, .7 * ss(noise(x, y, z, 2.6), -.2, 1)); w = .012 * noise(x, y, z, 9)
    line = np.minimum(np.where(y < 6.1, np.abs(np.abs(x - CX) - 1.3), 9), np.where(np.abs(x - CX) < 1.335, np.abs(y - 6.07), 9)); c = mix(c, 0xE3B43A, ss(.040 + w - line, 0, .006) * (.9 - .4 * ss(noise(x, y, z, 14), .1, .7)))
    for ox, oy, r, q in STAINS: d = np.hypot(x - ox, (y - oy) / q); c = mix(c, 0x3B3833, .85 * ss(r * (1 + .18 * noise(x, y, z, 7)) - d, 0, .05))
    return c
@piece('slab', 6.2, 5200, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: n[:, 2] < .3)
def _(c): c.P(lambda x, y, z: np.maximum(-R.inn(x, y), np.abs(z - FL + .02) - .020 + .010 * np.maximum(bump(np.abs((x + .1) / 2.2 % 1 - .5) * 2.2, 0, .014), bump(np.abs((y - .3) / 2.2 % 1 - .5) * 2.2, 0, .014)) - .002 * noise(x, y, z, 7)), slabcol, R.box(FL - .05, FL + .02), .004)
@piece('runner', 3.2, 2600, *[(CX + g * .72, 3.35, FL, 0) for g in (-1, 1)])
def _(c): c.box((0, 0, -.004), (.36, 3.5, .026), steel, .010); [c.box((0, -1.6 + k * .2, .014), (.29, .035, .016), wood(STL2, 0x565E66, 14), .007) for k in range(17)]
@piece('ram', 1.2, 500, (CX, 3.35, FL, 0))
def _(c): c.cyl((0, 0, -.004), .21, .022, steel, .008); c.torus((0, 0, .016), .155, .008, STL2)
@piece('drain', 1.2, 600, (1.45, 2.6, FL, 0))
def _(c): c.box((0, 0, -.006), (.34, .34, .016), steel, .006); c.box((0, 0, 0), (.27, .27, .012), BLACK, .003); [c.box((0, -.10 + k * .05, .004), (.27, .020, .012), steel, .005) for k in range(5)]

# ---------------------------------------------------------------- the bench and its tools (the wall is behind it: a piece's own +Y)
BY, BL, BT = 5.15, 2.5, .935
g = lambda ax: grain(WD, WD2, ax, 34, .5)
@piece('bench', 2.7, 3600, (X1, BY, FL, -90), vox=.0027)
def _(c):
    c.box((0, -.36, .855), (BL, .70, .08), g(0), .022, .006); c.box((0, -.36, .23), (BL - .12, .60, .04), g(0), .012); c.box((0, -.64, .76), (BL - .1, .05, .10), g(0), .015)
    for x in (-BL / 2 + .09, BL / 2 - .09): [c.box((x, y, 0), (.10, .10, .87), g(2), .02) for y in (-.62, -.09)]
    for x in (.75, .13): c.box((x, -.40, .68), (.56, .56, .18), g(0), .015); c.box((x, -.685, .695), (.50, .03, .145), red, .014); c.rod((x - .09, -.722, .77), (x + .09, -.722, .77), .012, steel); [c.rod((x + s * .08, -.722, .77), (x + s * .08, -.69, .77), .009, steel) for s in (-1, 1)]
for k, (y, h) in enumerate(((4.3, RED), (4.62, BLUE), (4.95, YEL))):
    @piece('tin%d' % k, 1.1, 420, (X1 - .35, y, FL + .27, -90))
    def _(c, h=h): c.cyl((0, 0, 0), .100, .235, wood(CRM, CRM2, 14), .008); c.P(lambda x, y, z: smax(np.hypot(x, y) - .104, np.maximum(.055 - z, z - .155 - .045 * np.maximum(0, np.sin(np.arctan2(y, x) * 5 + 2)) ** 2), .004), h, (-.11, .11, -.11, .11, .05, .22), .004); [c.torus((0, 0, z), .100, .009, STL) for z in (.008, .232)]; c.cyl((0, 0, .225), .084, .014, steel, .004)
for k, (y, h) in enumerate(((5.50, WD), (5.88, 0x9A5A34))):
    @piece('box%d' % k, 1.2, 700, (X1 - .35, y, FL + .27, -90))
    def _(c, h=h, k=k): crate(c, .32, .30, .19, h, WD2, 2); [c.ball((x, y, .19 + .02 * math.sin(i * 3)), (.062, .055, .045), (STL2, BLACK, RED2, STL)[(i + k) % 4]) for i, (x, y) in enumerate(((-.07, -.06), (.07, -.05), (0, .07)))]; c.torus((.06, .05, .235), .042, .014, STL)
@piece('vise', 1.4, 1400, (X1 - .52, 4.22, FL + BT, -90))
def _(c):
    i = wood(0x4A6A8A, 0x30485E, 12); c.cyl((0, 0, 0), .095, .035, i, .012); c.box((0, .03, .03), (.12, .13, .085), i, .025); c.box((0, .05, .10), (.20, .075, .10), i, .022); c.box((0, -.075, .10), (.20, .06, .10), i, .022); [c.box((0, y, .165), (.19, .016, .036), steel, .005) for y in (.010, -.044)]
    c.rod((0, -.09, .115), (0, -.24, .115), .018, steel); c.box((0, -.10, .045), (.055, .20, .05), i, .012); c.rod((-.11, -.235, .115), (.11, -.235, .115), .009, steel); [c.ball((s * .112, -.235, .115), .016, STL) for s in (-1, 1)]
PZ, PH = FL + BT + .82, 1.05
piece('peg', 2.7, 2600, (X1, BY, PZ, -90), hide=lambda x, y, z, n: y > -.002)(lambda c: pegboard(c, BL - .04, PH))
def hung(name, *P): S, tris = HARDWARE.pieces[name][1:3]; piece('t_' + name, S, tris, *[(X1 - .080, y, PZ + z, -90, k) for y, z, k in P])(made(HARDWARE, name))
hung('wrench', *[(4.10 + k * .115, .22 - .012 * k, .85 + k * .10) for k in range(6)]); hung('hammer', *[(5.02 + k * .17, .24, 1.05 - .07 * k) for k in range(3)]); hung('saw', (5.78, .33, 1.05)); hung('driver0', *[(4.12 + k * .17, -.22, 1.1) for k in range(3)]); hung('driver1', *[(4.205 + k * .17, -.22, 1) for k in range(3)]); hung('pliers1', (4.86, -.24, 1.1), (5.04, -.24, 1.1)); hung('level', (5.52, -.28, 1.05)); hung('snips', (5.26, -.10, 1.0))
@piece('belts', 1.3, 900, (X1 - .07, 6.10, PZ + .02, -90))
def _(c):
    c.rod((0, .04, .02), (0, -.06, .035), .012, steel)
    for k, (w, h) in enumerate(((.10, .24), (.125, .30), (.15, .37))): t = np.linspace(0, tau, 11); c.line([(w * math.sin(a) * (1 - .35 * math.cos(a)), -.006 - .018 * k, .035 - h / 2 + h / 2 * math.cos(a)) for a in t], .010, rub)
@piece('rag', 1.1, 700, (X1 - .42, 5.22, FL + BT, -70))
def _(c): c.P(lambda x, y, z: soft([np.abs(x) - .10, np.abs(y) - .075, np.abs(z - .020 - .012 * np.sin(x * 40 + y * 18) - .008 * np.cos(y * 50)) - .003], .010), check(RED, CRM, .035, (0, 1)), (-.13, .13, -.10, .10, -.01, .06), .004)
@piece('mug', 1, 500, (X1 - .44, 5.45, FL + BT, 200))
def _(c): c.cup((0, 0, 0), .042, .092, YEL, .007, .038, CRM, 0x3A2416); c.torus((.052, 0, .048), .024, .008, YEL, axis=1)
@piece('radio', 1.3, 1100, (X1 - .22, 6.12, FL + BT, -90))
def _(c): c.box((0, 0, .01), (.34, .15, .21), wood(0x4FA3A5, 0x2F7476, 8), .045); [c.cyl((x, 0, 0), .018, .02, BLACK, .005) for x in (-.11, .11)]; c.P(lambda x, y, z: np.maximum(np.hypot(x + .075, z - .115) - .070, np.abs(y + .075) - .008 - .003 * np.sin(x * 260)), CRM, (-.15, 0, -.09, -.06, .04, .19), .003); c.box((.085, -.075, .125), (.12, .012, .045), CRM, .006); c.rod((.10, -.083, .13), (.10, -.083, .165), .003, RED); [c.ball((x, -.080, .075), (.018, .014, .018), CRM) for x in (.05, .12)]; c.rod((.13, .03, .20), (.20, .03, .50), .005, steel); c.ball((.20, .03, .505), .009, STL)

# ---------------------------------------------------------------- the back wall
TX, TY = 1.30, Y1 - .32
@piece('chest', 1.8, 2400, (TX, TY, FL, 0))
def _(c):   # the red tool chest; the trophy stands on it
    c.box((0, 0, .125), (.82, .46, .79), red, .03); c.box((0, 0, .90), (.86, .50, .04), wood(BLACK, 0x1C1A1E, 12), .015); c.box((0, .01, .93), (.72, .40, .33), red, .03)
    for z, h, w, y in ((.17, .16, .74, -.232), (.35, .16, .74, -.232), (.53, .15, .74, -.232), (.70, .15, .74, -.232), (.96, .12, .64, -.192), (1.10, .12, .64, -.192)): c.box((0, y, z), (w, .022, h), wood(0xD2463A, RED, 8), .012); c.box((0, y - .018, z + h - .040), (w - .10, .026, .020), steel, .008)
    for x in (-.33, .33): [(c.box((x, y, .085), (.05, .05, .06), steel, .01), c.rod((x - .02, y, .055), (x + .02, y, .055), .054, rub, k=.006)) for y in (-.16, .16)]
RX0, RX1, RY = CX - 1.15, CX + .95, Y1 - .40
@piece('rack', 2.6, 2000, ((RX0 + RX1) / 2, RY, FL, 0))
def _(c):
    W = RX1 - RX0; i = wood(0x4A6A8A, 0x30485E, 10)
    for x in (-W / 2, W / 2): [c.box((x, y, 0), (.05, .05, 1.80), i, .014) for y in (-.2, .2)]; [c.box((x, 0, z), (.04, .42, .04), i, .010) for z in (.10, 1.02, 1.72)]
    for z in (.20, 1.12): [c.box((0, y, z), (W, .045, .045), i, .012) for y in (-.2, .2)]
TYRES = [(RX0 + .15 + k * .225, RY, FL + z + .35, 0, 1 - .02 * (k % 2)) for z in (.20, 1.12) for k in range(9)]
@piece('tyre', 1.6, 560, *TYRES)
def _(c):
    r = lambda y, z: np.hypot(y, z); a = lambda y, z: np.arctan2(y, z)
    c.P(lambda x, y, z: smax(smax(r(y, z) - .355 + .016 * np.maximum(bump(np.abs(x), .035, .008), ss(np.sin(a(y, z) * 34 + np.sign(x) * x * 40), .75, .95)), np.abs(x) - .092, .035), .205 - r(y, z), .02), lambda x, y, z: np.where(((np.abs(r(y, z) - .268) < .011) & (np.abs(x) > .07))[:, None], rgb(0xE4DCC8), rub(x, y, z)), (-.10, .10, -.37, .37, -.37, .37), .004)
for k, (h, h2, P) in enumerate(((BLUE, 0x264C7A, (-IX + .36, Y1 - .38)), (RED, RED2, (X1 - .38, Y0 + .44)), (GRN, GRN2, (X1 - .42, Y0 + 1.08)))):
    @piece('drum%d' % k, 1.5, 700, (*P, FL, 20 * k))
    def _(c, h=h, h2=h2): c.cyl((0, 0, 0), .280, .86, wood(h, h2, 7, .5), .02); [c.torus((0, 0, z), .280, .016, h2) for z in (.02, .29, .57, .85)]; c.cyl((.13, 0, .845), .034, .032, steel, .008); c.box((0, -.278, .36), (.26, .02, .15), CRM, .02); c.text('OIL', (0, -.288, .435), .095, h, .010)
@piece('funnel', 1.1, 500, (X1 - .38, Y0 + .44, FL + .855, 0))
def _(c): c.lathe([(.006, 0), (.020, 0), (.022, .06), (.105, .16), (.112, .185), (.098, .185), (.012, .065)], steel, r=.003)
@piece('letters', 3.4, 2600, (0, Y1, FL + 3.06, 0))
def _(c): c.box((0, -.02, -.24), (4.1, .06, .48), red, .04); [c.box((0, -.05, z), (3.96, .016, .022), CRM, .007) for z in (-.205, .185)]; c.text('REPAIRS - PAINT - TIRES', (0, -.050, 0), .190, CRM, .022, 'slab')

# ---------------------------------------------------------------- the side walls
@piece('reel', 1.6, 1500, (-IX, 2.2, FL + 1.90, 90))
def _(c): c.box((0, -.03, -.09), (.12, .07, .18), steel, .02); [c.torus((0, -.09 - .035 * j, 0), .15 + .012 * (j % 2) + .035 * i, .022, rub, axis=1) for j in range(3) for i in range(2)]; [c.P(lambda x, y, z, q=q: np.maximum(np.maximum(np.hypot(x, z) - .235, np.abs(y - q) - .008), .11 - np.abs(np.hypot(x, z) - .0) - 9 * (np.hypot(x, z) < .125)), red, (-.24, .24, q - .012, q + .012, -.24, .24), .004) for q in (-.055, -.200)]; c.ball((0, -.205, 0), (.055, .025, .055), YEL); c.line([(.17, -.12, -.10), (.19, -.12, -.35), (.16, -.12, -.62), (.17, -.12, -.70)], .018, rub); c.rod((.17, -.12, -.70), (.17, -.12, -.80), .016, 0xC9A050, .010)
for k, h in enumerate((RED, CRM, BLUE, YEL)):
    @piece('hubcap%d' % k, 1.1, 700, (-IX, 3.4 + k * .52, FL + 1.88, 90))
    def _(c, h=h, k=k): c.P(lambda x, y, z: soft([np.hypot(x, z) - .185, np.abs(y + .03) - .010 - .022 * np.sqrt(np.clip(1 - (np.hypot(x, z) / .19) ** 2, 0, 1)) - .006 * np.sin(np.arctan2(z, x) * (12 + 4 * k)) * bump(np.hypot(x, z), .13, .03)], .008), steel, (-.20, .20, -.08, .005, -.20, .20), .003); c.torus((0, -.040, 0), .172, .010, STL, axis=1); c.ball((0, -.066, 0), (.062, .024, .062), h)
@piece('pipes', 4.4, 1200, (-IX, (Y0 + Y1) / 2, 0, 90))
def _(c):
    p = wood(0x9AA0A3, 0x6E757A, 9, .5); L = Y1 - Y0
    for z in (3.62, 3.76): c.rod((-L / 2, -.05, z), (L / 2, -.05, z), .028, p); [c.box((x, -.035, z - .045), (.05, .07, .09), STL2, .012) for x in (-2.4, -.8, .8, 2.4)]
    c.rod((-1.3, -.05, 3.62), (-1.3, -.05, 2.12), .026, p); c.ball((-1.3, -.05, 3.62), .045, STL2); c.torus((-1.3, -.09, 2.55), .05, .012, RED, axis=1); c.rod((-1.3, -.05, 2.55), (-1.3, -.10, 2.55), .012, STL2)
@piece('extinguisher', 1.3, 800, (-IX, 1.05, FL + 1.0, 90))
def _(c): c.box((0, -.02, -.02), (.12, .04, .40), wood(CRM, CRM2), .01); c.cyl((0, -.10, -.02), .068, .34, red, .03); c.cyl((0, -.10, .32), .024, .04, STL2, .006); c.box((0, -.13, .355), (.03, .11, .025), BLACK, .008); c.line([(.03, -.10, .34), (.11, -.10, .28), (.10, -.10, .10), (.085, -.10, .02)], .012, BLACK); c.box((0, -.165, .10), (.08, .01, .10), CRM, .004)
@piece('board', 1.7, 2400, (X1 - .032, 2.9, FL + 1.98, -90))
def _(c): hungboard(c, .82, 1.02, (('LABOR', 0, .37, .150, YEL), ('DENTS', 0, .18, .095, CREAM), ('BUMPERS', 0, .04, .095, CREAM), ('GLASS', 0, -.10, .095, CREAM), ('LAMPS', 0, -.24, .095, CREAM), ('ADVICE FREE', 0, -.39, .072, 0xE79A8E)), 0x2E3A34)
@piece('clock', 1.3, 800, (X1, 2.0, FL + 2.62, -90))
def _(c): clock(c, .20, RED, at=(8, 20))
@piece('calendar', 1.1, 900, (-IX, 5.65, FL + 1.78, 90))
def _(c):   # new: from the parts man, a wagon in the snow
    c.box((0, -.036, -.28), (.40, .014, .56), CREAM, .005); c.box((0, -.044, .02), (.36, .010, .23), 0x9CC4D8, .004); c.box((0, -.049, .02), (.36, .008, .06), 0xF4F2EC, .003); c.box((0, -.056, .075), (.22, .012, .050), RED, .014); c.box((-.02, -.056, .115), (.13, .012, .045), RED, .014); [c.ball((x, -.062, .075), (.024, .010, .024), BLACK) for x in (-.065, .065)]; c.text('PARTS', (0, -.043, -.035), .046, RED, .005); [c.box((-.145 + i * .048, -.043, -.12 - j * .040), (.030, .006, .022), 0x8A8478 if i < 6 else RED, .002) for i in range(7) for j in range(4)]; c.rod((0, .0, .27), (0, -.05, .27), .010, STL)

# ---------------------------------------------------------------- about the floor, and overhead
@piece('creeper', 1.6, 1200, (1.60, 1.75, FL, 0))
def _(c): [c.box((-.17 + k * .085, 0, .070), (.076, 1.0, .028), g(1), .010) for k in range(5)]; [c.box((0, y, .050), (.43, .06, .026), g(0), .008) for y in (-.40, .40)]; c.box((0, .37, .094), (.36, .22, .055), red, .025, .006, .006); [(c.rod((x - .016, y, .030), (x + .016, y, .030), .030, rub, k=.005)) for x in (-.18, .18) for y in (-.42, .42)]
@piece('sparetyre', 1.6, 900, (-IX + .42, 1.55, FL + .092, 0))
def _(c):   # new: two flat on the floor, waiting for a patch
    for k in range(2):
        with c.at((.02 * k, .03 * k, .184 * k), ay=90): made(SHOP, 'tyre')(c)
@piece('tracks', 3.6, 1400, *[(CX + s * 1.69, 0, 0, 0) for s in (-1, 1)])
def _(c): c.box((0, Y0 + .055, FL), (.055, .07, 3.12), steel, .012); c.box((0, Y0 + 1.68, FL + 3.24), (.055, 3.25, .075), steel, .012); c.line([(0, Y0 + .055, FL + 3.05), (0, Y0 + .08, FL + 3.20), (0, Y0 + .20, FL + 3.28)], .034, steel); [c.box((0, y, FL + 3.30), (.032, .032, CH - FL - 3.30), steel, .006) for y in (1.2, 3.2)]
LAMPS = ((CX, 4.7, 1.0), (1.75, 5.1, 1.15), (1.75, 1.9, .9))
for k, (x, y, d) in enumerate(LAMPS): piece('lamp%d' % k, 1.6, 800, (x, y, CH - .012, 0, 1.15))(lambda c, d=d: pendant(c, d / 1.15 - .10, 0x3F7A52))
glows('GarageBulb', 0xFFE8C0, 3.0, 1.4, 160, *[(x, y, CH - .012 - d - .012, 0) for x, y, d in LAMPS])(lambda c: c.ball((0, 0, 0), (.062, .062, .070), 0))

def solids():
    B = [(X1 - .35, BY, FL, .70, BL, BT), (TX, TY, FL, .84, .48, 1.26), ((RX0 + RX1) / 2, RY, FL, RX1 - RX0 + .05, .70, 1.85), (-IX + .36, Y1 - .38, FL, .56, .56, .87), (X1 - .38, Y0 + .44, FL, .56, .56, .87), (X1 - .42, Y0 + 1.08, FL, .56, .56, .87), (X1 - .22, 6.12, FL + BT, .15, .34, .21), (-IX + .43, 1.56, FL, .66, .66, .36)]
    return boxes('GarageInside-colonly', B)
VIEWS = {'in': ((-.6, .5, 2.0), (.2, 6.5, 1.4)), 'bench': ((.6, 4.6, 1.9), (2.6, 5.2, 1.3)), 'tools': ((1.4, 5.0, 1.9), (2.6, 5.1, 1.75)), 'left': ((.9, 3.4, 1.9), (-2.6, 3.3, 1.6)), 'right': ((-.5, 1.6, 1.9), (2.6, 2.2, 1.4)), 'back': ((-.4, 4.2, 1.9), (-.4, 6.8, 1.6)), 'floor': ((1.6, .7, 2.6), (-.6, 3.6, .1)), 'front': ((.4, 5.2, 2.2), (0, 0, 2.0)), 'up': ((-.6, 1.4, 1.6), (.4, 5.5, 3.6)), 'chest': ((.6, 5.0, 1.8), (1.4, 6.6, .9))}
if __name__ == '__main__': SHOP.build('clay_garage_in', None, solids, views=VIEWS)
