"""
The hardware store's inside in clay: shelves to the ceiling, boards of hand tools, the glass counter of bolts, the nail table and
what hangs from the beam. The same layout the plain one had (build_town.py's build_shop keeps the glass, the ceiling's collider
and the walls); see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_hardware_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

IX, Y0, Y1, FL, CH = 2.8, .2, 4.8, .05, 3.15
SHOP = Shop('HardwareIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-2.6, -1.2, .8, 2.2), (1.2, 2.6, .8, 2.2), (-.6, .6, FL - .3, 2.3)])
RED, RED2, STL, STL2, HND, HND2, YEL, GRN, SLATE, SLATE2, KRAFT = 0xC23A30, 0x8E241E, 0xB9C0C5, 0x7E868D, 0xCB9A5E, 0x94652F, 0xE6B63C, 0x3F7F4A, 0x6F8CA2, 0x4C667A, 0xC39A66
LEV, LYS, BXS = (.12, .62, 1.12, 1.62, 2.12), (.55, Y1), (-IX + .44, .1)
CX, CY, CT, NX, NY, HX = 1.4, 3.3, 1.02, -.85, 2.25, -.25
PEGB, PEGR = (1.84, 1.82, 1.6, 1.5), (1.4, 1.6, 1.55, 1.4)      # along the wall, width, middle's height, height
LAMPS = ((-1.2, 1.4), (1.2, 1.4), (0, 3.2))
cream, steel, hand = wood(CREAM, 0xDDCFB2, 6, .4), wood(STL, STL2, 12, .5), lambda ax=2: grain(HND, HND2, ax, 60, .5)
def behind(x, y, z): return (z < 2.55) & ((x < -IX + .15) & (y > .75) | (y > Y1 - .15) & (x < 0))

R.bead(SLATE, SLATE2, hide=behind); R.plaster(FL + .98, 0xEEE2C6, 0xD8C59A, hide=behind)
R.rails((FL + 1.02, .032, .055, cream), (FL + .07, .07, .045, stony(SLATE2, 0x3A5060)), (CH - .08, .06, .09, cream), hide=behind)
R.casings(cream, t=.12); R.ceiling(0xE9DBBA, 0xC2AE84, .28); R.planks((0x9A6E46, 0x8A5F3A, 0xA87C52), 0x5E3E24)

# ---------------------------------------------------------------- the shelves and what is on them
@piece('shelf_left', 4.4, 5200, (-IX + .22, sum(LYS) / 2, 0, 90), vox=.0026, hide=lambda x, y, z, n: y > .195)
def _(c): L = LYS[1] - LYS[0]; shelves(c, L, .42, LEV, 2.62, list(np.linspace(-L / 2 + .025, L / 2 - .025, 5)), 0xA87648, 0x6E4826, back=wood(0x7A5234, 0x4E3320, 6, .5))
@piece('shelf_back', 3, 3600, (sum(BXS) / 2, Y1 - .22, 0, 0), vox=.0028, hide=lambda x, y, z, n: y > .195)
def _(c): shelves(c, BXS[1] - BXS[0], .42, LEV, 2.62, 3, 0xA87648, 0x6E4826, back=wood(0x7A5234, 0x4E3320, 6, .5))
GOODS = {}
def good(name, w, h, tris, S=1.2):
    def reg(f): GOODS[name] = (w, h, S, tris, f); return f
    return reg
PAINT = (0xC8442E, 0x3A6EA8, 0xE8BA44, 0x4E8E5A, 0x8A5C8E, 0xE07A3A)
for k, h in enumerate(PAINT):
    @good('paint%d' % k, .17, .20, 300)
    def _(c, h=h):   # a paint can, a run down its side
        c.cyl((0, 0, 0), .076, .18, wood(CREAM, 0xD9CCB0, 20, .4), .006); c.P(lambda x, y, z: smax(np.hypot(x, y) - .080, np.maximum(.045 - z, z - .118 - .035 * np.maximum(0, np.sin(np.arctan2(y, x) * 5 + 2)) ** 2), .004), h, (-.085, .085, -.085, .085, .04, .165), .003); [c.torus((0, 0, z), .076, .007, STL) for z in (.005, .178)]; c.cyl((0, 0, .172), .066, .012, wood(h, STL2, 20, .2), .004); c.line([(-.078, 0, .150), (-.066, -.052, .105), (0, -.086, .085), (.066, -.052, .105), (.078, 0, .150)], .0042, STL2)
for k, (h, t) in enumerate(((RED, 'BOLTS'), (0x3A6EA8, 'WASHERS'), (YEL, 'TACKS'), (GRN, 'HOOKS'))):
    @good('small%d' % k, .135, .10, 90)
    def _(c, h=h, t=t): c.box((0, 0, 0), (.13, .22, .098), wood(h, INK, 14, .15), .008); c.box((0, -.110, .018), (.10, .008, .062), CREAM, .004); c.text(t, (0, -.115, .050), .0125 if len(t) > 5 else .018, INK, .004)
for k, (w, h, m) in enumerate(((.30, .26, 0), (.24, .18, 0), (.27, .22, RED), (.22, .28, 0x3A6EA8))):
    @good('carton%d' % k, w, h, 120, 1.4)
    def _(c, w=w, h=h, m=m): carton(c, w, .28, h, (KRAFT, 0xB88A52, 0xD8C8A8, 0xE0C890)[int(w * 100) % 4], mark=m)
@good('oil', .11, .27, 200)
def _(c): c.lathe([(0, 0), (.050, 0), (.050, .13), (.012, .19), (.007, .255), (0, .255)], lambda x, y, z: np.where(((z > .035) & (z < .10))[:, None], rgb(YEL), rgb(RED)), r=.004); c.torus((.050, 0, .085), .030, .007, RED, axis=1)
for k, h in enumerate((0x8A8E92, 0xC9A050, 0x6E7378)):
    @good('jar%d' % k, .12, .16, 220)
    def _(c, h=h): c.cyl((0, 0, 0), .050, .11, lambda x, y, z, h=h: mix(paint(len(x), h), 0x3A3632, .7 * ss(noise(x, y, z, 130), .0, .5)), .010); c.cyl((0, 0, .108), .044, .030, (RED, GRN, 0x3A6EA8)[k], .006); c.box((0, -.050, .035), (.055, .008, .040), CREAM, .003)
@good('tin_grease', .12, .11, 160)
def _(c): c.cyl((0, 0, 0), .054, .10, GRN, .006); c.lathe([(0, .025), (.056, .025), (.056, .075), (0, .075)], CREAM, r=.003); c.text('WAX', (0, -.054, .050), .022, RED, .005); c.torus((0, 0, .098), .052, .005, STL)
PL, rng = {}, np.random.default_rng(11); G = {k: v[:2] for k, v in GOODS.items()}; up = np.linspace(LYS[0] + .025, LYS[1] - .025, 5); ux = np.linspace(BXS[0] + .025, BXS[1] - .025, 3)
for i, z in enumerate(LEV):
    like = (('carton', 'paint'), None, ('small', 'jar', 'tin', 'oil'), ('paint',), ('carton', 'oil'))[i]
    for j in range(4): fill(PL, G, rng, (-IX + .25, up[j] + .035, z + .001), (0, 1), (up[j + 1] - up[j] - .07) if j < 3 else .46, 90, .44, ('paint',) if i in (2, 3) and j == 2 else like)
    for j in range(2): fill(PL, G, rng, (ux[j] + .035, Y1 - .24, z + .001), (1, 0), ux[j + 1] - ux[j] - .07, 0, .44, like)
for n, p in PL.items(): piece(n, GOODS[n][2], GOODS[n][3], *p)(GOODS[n][4])

# ---------------------------------------------------------------- the boards of tools
def pegboard(c, w, h):   # its holes are paint: carved ones tore when the board was thinned to its triangles
    c.P(lambda x, y, z: soft([np.abs(x) - w / 2 + .015, np.abs(y + .062) - .004, np.abs(z) - h / 2 + .015], .012), lambda x, y, z: mix(wood(0xB98E5E, 0x94683C, 5, .4)(x, y, z), 0x4A3220, 1 - ss(np.hypot(np.abs((x / .1) % 1 - .5) * .1, np.abs((z / .1) % 1 - .5) * .1), .007, .011)), (-w / 2, w / 2, -.08, -.045, -h / 2, h / 2), .002); g = grain(0x8A5C38, 0x5E3A20, 0, 40, .5)
    for z in (-h / 2 - .02, h / 2 - .03): c.box((0, -.043, z), (w + .06, .086, .05), g, .015)
    for x in (-w / 2, w / 2): c.box((x, -.043, -h / 2), (.05, .086, h), g, .015)
piece('peg_back', 2.2, 2400, (PEGB[0], Y1, PEGB[2], 0), hide=lambda x, y, z, n: y > -.002)(lambda c: pegboard(c, *PEGB[1::2])); piece('peg_right', 2.2, 2200, (IX, PEGR[0], PEGR[2], -90), hide=lambda x, y, z, n: y > -.002)(lambda c: pegboard(c, *PEGR[1::2]))
TOOL = {}
def hung(name, u, z, k=1.0, side='b'): TOOL.setdefault(name, []).append((PEGB[0] + u, Y1 - .080, PEGB[2] + z, 0, k) if side == 'b' else (IX - .080, PEGR[0] - u, PEGR[2] + z, -90, k))
for sd, w in (('b', PEGB[1]), ('r', PEGR[1])):
    a = -w / 2 + .16
    for k in range(4): hung('hammer', a + k * .15, .42, .92 + .06 * (k % 2), sd)
    for k in range(6): hung('wrench', a + .64 + k * .075, .42 + k * .008, .62 + k * .075, sd)
    if sd == 'b': hung('saw', w / 2 - .26, .44, 1, sd)
    for k in range(7): hung('driver%d' % (k % 2), a - .02 + k * .072, -.04, .85 + .05 * (k % 3), sd)
    hung('level', a + .92, -.05, 1, sd)
    for k in range(3): hung('pliers%d' % (k % 2), a + .62 + k * .17, -.38, 1, sd)
    hung('tape', a + .06, -.42, 1, sd); hung('snips', a + .30, -.40, 1, sd)
def hook(c, z=0): c.rod((0, .012, z), (0, -.035, z), .006, STL2); c.ball((0, -.035, z + .006), .008, STL2)
@piece('hammer', 1, 420, *TOOL['hammer'])
def _(c): c.rod((0, -.018, -.17), (0, -.018, .13), .014, hand(), .011); c.rod((0, -.018, -.20), (0, -.018, -.10), .018, RED, .017); c.box((0, -.020, .115), (.055, .036, .042), STL, .010); c.cyl((0, -.020, .136), .001, .001, STL); c.rod((-.02, -.020, .137), (-.068, -.020, .137), .019, STL2); c.line([(.02, -.020, .140), (.050, -.020, .140), (.078, -.020, .118)], .014, STL2, .007)
@piece('wrench', 1, 320, *TOOL['wrench'])
def _(c):
    c.box((0, -.012, -.13), (.026, .014, .26), steel, .006)
    for g in (-1, 1): c.P(lambda x, y, z, g=g: smax(smax(np.hypot(x, z - g * .145) - .034, np.abs(y + .012) - .009, .004), .014 - np.maximum(np.abs(x), -g * (z - g * .150)), .003), steel, (-.04, .04, -.024, 0, g * .145 - .04, g * .145 + .04), .003)
@piece('saw', 1.2, 700, *TOOL['saw'])
def _(c):
    c.P(lambda x, y, z: smax(poly2(x, z, [(-.26, -.10), (-.26, -.155), (.16, -.17), (.16, .0)]) + .004 * ss(-z, .13, .16) * np.sin(x * 260), np.abs(y + .012) - .004, .002), steel, (-.27, .17, -.018, -.006, -.18, .01), .002)
    with c.at((.20, -.014, -.08)): c.P(lambda x, y, z: smax(np.maximum(rbox(x, y, z, (0, 0, 0), (.062, .014, .090), .03), .030 - np.maximum(np.abs(x) - .0, np.abs(z) - .030)), -9 + 0 * x, .001), hand(), (-.07, .07, -.016, .016, -.095, .095), .006)
    hook(c, -.01)
for k in (0, 1):
    @piece('driver%d' % k, 1, 200, *TOOL['driver%d' % k])
    def _(c, h=(RED, YEL)[k]): c.lathe([(0, 0), (.014, 0), (.019, .02), (.017, .085), (0, .095)], h, (0, -.018, 0), .005, ribs=6, rib=.004); c.rod((0, -.018, 0), (0, -.018, -.115), .0055, STL); c.box((0, -.018, -.135), (.016, .006, .025), STL2, .003)
@piece('level', 1.2, 340, *TOOL['level'])
def _(c): c.box((0, -.016, -.032), (.56, .026, .064), wood(YEL, 0xB98A24, 12, .4), .008); [c.box((x, -.026, -.014), (.060, .010, .028), 0x9ED8A8, .008) for x in (-.18, 0, .18)]; [c.ball((x, -.032, 0), (.010, .004, .008), CREAM) for x in (-.18, .004, .18)]; [c.box((x, -.017, -.036), (.020, .030, .072), INK, .006) for x in (-.275, .275)]
for k in (0, 1):
    @piece('pliers%d' % k, 1, 420, *TOOL['pliers%d' % k])
    def _(c, h=(0x3A6EA8, RED)[k]):
        for g in (-1, 1): c.line([(g * .006, -.016, .03), (g * .030, -.016, -.03), (g * .036, -.016, -.09), (g * .024, -.016, -.14)], .011, h, .012); c.line([(g * .012, -.016, .02), (g * .016, -.016, .06), (g * .005, -.016, .105)], .011, STL2, .006)
        c.cyl((0, -.016, 0), .001, .001, STL); c.ball((0, -.020, .030), (.018, .012, .018), STL)
@piece('tape', 1, 300, *TOOL['tape'])
def _(c): c.box((0, -.024, -.045), (.085, .042, .085), YEL, .018); c.ball((0, -.045, 0), (.026, .006, .026), RED); c.box((.050, -.024, -.043), (.05, .022, .007), STL, .002); hook(c, .05)
@piece('snips', 1, 420, *TOOL['snips'])
def _(c):
    for g in (-1, 1): c.torus((g * .034, -.016, -.075), .026, .009, 0xE07A3A, axis=1); c.line([(g * .020, -.016, -.050), (0, -.016, 0), (-g * .010, -.016, .085)], .010, STL2, .004)
    c.ball((0, -.022, 0), .010, STL)

# ---------------------------------------------------------------- the counter
@piece('counter', 2.5, 3600, (CX, CY, 0, 0), vox=.0028)
def _(c):
    c.box((0, 0, FL), (2.2, .60, .50), grain(OAK, OAK2, 0, 34, .45), .025); c.box((0, 0, FL), (2.26, .66, .09), OAK2, .025); panels(c, -1.06, 1.06, 5, -.302, FL + .12, .35, SLATE, SLATE2); panels(c, -1.06, 1.06, 4, .302, FL + .12, .35, OAK, OAK2, 1); c.box((0, 0, .545), (2.12, .52, .03), wood(0x2F5A46, 0x1F3E30, 14, .5), .008)
    with c.at((0, 0, .54)): case_frame(c, 2.2, .60, CT - .54, OAK, OAK2)
@piece('tray', 1, 420, *[(CX - .91 + k * .26, CY - .04, .575, 0) for k in range(8)])
def _(c):
    crate(c, .225, .36, .05, PINE, PINE2, 1); rng = np.random.default_rng(4)
    for i in range(12):
        x, y, a = rng.uniform(-.075, .075), rng.uniform(-.13, .13), rng.uniform(0, 180)
        with c.at((x, y, .042), az=a): c.rod((-.022, 0, 0), (.020, 0, 0), .0065, STL2); c.ball((.024, 0, 0), .012, STL)
piece('register', 1.7, 2200, (CX + .55, CY + .06, CT, 180, .94))(made(DINER, 'register'))
@piece('bell', 1, 260, (CX - .30, CY - .12, CT, 0))
def _(c): c.cyl((0, 0, 0), .044, .012, OAK2, .004); c.lathe([(0, .012), (.038, .012), (.032, .036), (0, .050)], BRASS, r=.004); c.ball((0, 0, .054), .007, BRASS)
@piece('candy', 1, 700, (CX - .75, CY + .05, CT, 0))
def _(c): c.torus((0, 0, .008), .055, .008, STL); [c.rod((.022 * math.cos(a), .022 * math.sin(a), .012), (.036 * math.cos(a), .036 * math.sin(a), .20 + .01 * (i % 3)), .008, stripes((RED, GRN, 0xE07A3A)[i % 3], CREAM, .022, 2)) for i, a in enumerate(np.arange(0, 6.2, .8))]
@piece('keys', 1.3, 900, (CX - .43, CY + .13, CT, 0))
def _(c):   # new: a card of cut keys
    c.box((0, 0, 0), (.24, .12, .03), OAK, .01)
    with c.at((0, .01, .025), ax=-12):
        c.box((0, 0, 0), (.25, .022, .24), wood(CREAM, 0xD9CCB0), .008); c.text('KEYS', (0, -.012, .205), .040, RED, .006)
        for i in range(4):
            for j in range(2): x, z = (i - 1.5) * .056, .145 - j * .075; c.torus((x, -.016, z), .012, .0045, BRASS, axis=1); c.box((x, -.016, z - .048), (.008, .006, .038), BRASS, .002)
@piece('calendar', 1.1, 1000, (.52, Y1 - .022, 1.62, 0))
def _(c):
    c.box((0, -.008, -.27), (.40, .014, .54), CREAM, .005); c.box((0, -.016, .03), (.37, .010, .22), 0x9CC4D8, .004); c.slab([(-.18, .04), (-.09, .16), (-.03, .09), (.06, .20), (.18, .04)], .010, 0xF4F2EC, (0, -.022, 0), .004); c.box((0, -.026, .035), (.36, .008, .03), GRN, .004); c.text('DECEMBER', (0, -.016, -.02), .038, RED, .005)
    [c.box((-.145 + i * .048, -.015, -.09 - j * .042), (.030, .006, .022), RED if i == 6 else 0x8A8478, .002) for i in range(7) for j in range(4)]; c.torus((0, -.012, .285), .016, .004, STL2, axis=1)

# ---------------------------------------------------------------- the floor of the shop
@piece('nailtable', 2, 1700, (NX, NY, 0, 0))
def _(c): g = lambda ax: grain(0xA87648, 0x6E4826, ax, 40, .5); [c.box((x, y, FL), (.08, .08, .60), g(2), .02) for x in (-.68, .68) for y in (-.34, .34)]; c.box((0, 0, .635), (1.52, .84, .05), g(0), .018); c.box((0, 0, .20), (1.36, .64, .035), g(0), .012); [c.box((0, y, .56), (1.40, .035, .08), g(0), .010) for y in (-.36, .36)]
BINS = [(NX - .54 + k * .36, NY + r * .2, .684 + (.05 if r > 0 else 0), 0) for r in (-1, 1) for k in range(4)]
piece('bin', 1.2, 420, *BINS)(lambda c: (crate(c, .335, .355, .14, PINE, PINE2, 1), c.box((0, 0, -.05), (.33, .35, .05), 0x6E4826, .004)))
for k, h in enumerate((0x9AA0A6, 0x6E7378, 0xBFA05A)):
    @piece('nails%d' % k, 1.1, 1500, *BINS[k::3])
    def _(c, h=h, k=k):
        c.P(lambda x, y, z: smax(z - .055 - .035 * np.cos(x * 9) * np.cos(y * 9) - .008 * noise(x, y, z, 40), np.maximum(np.maximum(np.abs(x), np.abs(y)) - .150, .02 - z), .01), wood(h, 0x3A3632, 50, .9), (-.155, .155, -.155, .155, .02, .10), .004); rng = np.random.default_rng(k)
        for _ in range(26):
            x, y = rng.uniform(-.115, .115, 2)
            with c.at((x, y, .064 + .035 * math.cos(x * 9) * math.cos(y * 9)), az=rng.uniform(0, 360), ay=rng.uniform(-14, 14)): c.rod((-.030, 0, 0), (.028, 0, 0), .0052, h, .003); c.ball((-.030, 0, 0), (.004, .010, .010), h)
@piece('nailcard', 1, 500, (NX - .36, NY - .435, .73, 0), (NX + .36, NY - .435, .73, 0))
def _(c):
    with c.at((0, 0, 0), ax=-14): c.box((0, 0, 0), (.30, .014, .14), CREAM, .006); c.text('NAILS', (0, -.007, .096), .048, RED, .006); c.text('1 COIN A LB', (0, -.007, .042), .030, INK, .005)
for i, (x, h, h2) in enumerate(((-2.0, RED, RED2), (-1.45, GRN, 0x285A34))):
    @piece('toolbox%d' % i, 1.4, 900, (x, .55, FL, 180))
    def _(c, h=h, h2=h2): c.box((0, 0, 0), (.48, .24, .20), wood(h, h2, 10, .4), .02); c.slab([(-.245, .19), (.245, .19), (.20, .255), (-.20, .255)], .25, wood(h, h2, 10, .4), (0, 0, 0), .012); c.line([(-.10, 0, .255), (-.09, 0, .30), (.09, 0, .30), (.10, 0, .255)], .013, INK); [c.box((x, -.125, .155), (.05, .02, .06), STL, .006) for x in (-.13, .13)]
@piece('ladder', 2.6, 1500, (0, 0, 0, 0))
def _(c):
    g = grain(0xC08E54, 0x8A5C2C, 2, 40, .5); a, b = np.array((IX - .58, 0, FL + .01)), np.array((IX - .075, 0, 2.36))
    for y in (2.43, 2.81): c.rod((a[0], y, a[2] + .02), (b[0], y, b[2]), .030, g)
    for k in range(1, 9): p = a + (b - a) * k / 9; c.rod((p[0], 2.43, p[2]), (p[0], 2.81, p[2]), .020, g)
@piece('runner', 2.2, 800, (0, .98, FL, 0))
def _(c): c.box((0, 0, 0), (1.0, 1.42, .020), wood(0x9A3A30, 0x6E2620, 14, .6), .009); c.P(lambda x, y, z: np.maximum(np.abs(np.maximum(np.abs(x) - .41, np.abs(y) - .62)) - .014, np.abs(z - .018) - .006), YEL, (-.45, .45, -.66, .66, .01, .026), .002)

# ---------------------------------------------------------------- overhead and on the walls
@piece('beam', 2.2, 700, (HX, 2.05, CH - .16, 90))
def _(c): c.box((0, 0, 0), (1.66, .11, .13), grain(0x7A5234, 0x4E3320, 0, 30, .6), .03); [c.rod((x, 0, .10), (x, 0, .17), .014, IRON) for x in (-.7, .7)]
@piece('pail', 1.4, 1100, *[(HX, y, CH - .16, a) for y, a in ((1.4, 20), (1.75, 75), (2.1, -15))])
def _(c): c.line([(0, 0, .02), (0, 0, -.12), (.02, 0, -.15), (0, 0, -.17)], .008, IRON); c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .098 - .032 * (z + .50) / .22) - .009, np.maximum(-.50 - z, z + .28), .005), steel, (-.15, .15, -.15, .15, -.51, -.27), .003); c.cyl((0, 0, -.50), .098, .016, steel); [c.torus((0, 0, z), r, .009, STL) for z, r in ((-.28, .131), (-.40, .113))]; c.line([(-.130, 0, -.29), (-.09, 0, -.19), (0, 0, -.155), (.09, 0, -.19), (.130, 0, -.29)], .006, IRON)
@piece('ropecoil', 1.4, 1600, (HX, 2.52, CH - .16, 90))
def _(c):
    c.line([(0, 0, .02), (0, 0, -.12), (.02, 0, -.14), (0, 0, -.155)], .009, IRON)
    for k in range(5): rope(c, [(.155 * math.sin(t) * (1 + .03 * (k % 2)), (k - 2) * .024, -.315 - .165 * math.cos(t)) for t in np.linspace(0, tau, 13)], .016)
    c.box((0, 0, -.205), (.05, .13, .07), 0xC9A66A, .015)
def sign(c, w, h, t, ink, size): c.box((0, -.014, -h / 2), (w, .036, h), wood(0xF1E4C6, 0xD9C496), .018); c.text(t, (0, -.030, 0), size, ink, .014); [c.ball((g * (w / 2 - .06), -.032, 0), (.016, .008, .016), STL2) for g in (-1, 1)]
for n, t, ink, w, h, s, at in (('paint', 'PAINT', RED, 1.0, .26, .145, (-IX + .015, 3.5, 2.84, 90)), ('plumb', 'PLUMBING', 0x2E4A74, 1.3, .26, .145, (-IX + .015, 1.6, 2.84, 90)), ('tools', 'HAND TOOLS', INK, 1.5, .26, .140, (1.58, Y1 - .015, 2.62, 0)), ('name', 'MAPLEWOOD HARDWARE', RED, 2.6, .34, .150, (-1.35, Y1 - .015, 2.86, 0))): piece('sign_' + n, 1.8, 1700, at)(lambda c, a=(w, h, t, ink, s): sign(c, *a))
piece('lamp', 1.4, 500, *[(x, y, CH - .012, 0) for x, y in LAMPS])(lambda c: (c.lathe([(0, -.045), (.05, -.045), (.065, 0), (0, 0)], BRASS, r=.008), c.rod((0, 0, -.03), (0, 0, -.27), .013, IRON), c.lathe([(0, -.33), (.078, -.33), (.058, -.275), (0, -.255)], BRASS, r=.008)))
@glows('SchoolGlobe', 0xFFE2B0, 1.6, 1.4, 260, *[(x, y, CH - .012, 0) for x, y in LAMPS])
def _(c): c.ball((0, 0, -.45), (.135, .135, .142), 0)

def glass():
    n = 16; at = (CX - .75, CY + .05, CT); V = [(at[0] + r * math.cos(i * tau / n), at[1] + r * math.sin(i * tau / n), at[2] + z) for r, z in ((.060, .002), (.062, .16)) for i in range(n)]
    return [boxes('case', panes(CX, CY, .57, 2.2, .60, CT - .582)), mesh_of('jar', V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])]
def solids():
    B = [R.floor(), (-IX + .22, sum(LYS) / 2, FL, .44, LYS[1] - LYS[0], 2.6), (sum(BXS) / 2, Y1 - .22, FL, BXS[1] - BXS[0], .44, 2.6), (CX, CY, FL, 2.24, .64, CT - FL), (CX + .55, CY + .06, CT, .42, .40, .5), (NX, NY, FL, 1.52, .84, .82), (-2.0, .55, FL, .5, .26, .30), (-1.45, .55, FL, .5, .26, .30), (IX - .40, 2.62, FL, .30, .44, .9), (IX - .18, 2.62, FL + .9, .26, .44, 1.4)]
    return boxes('HardwareInside-colonly', B)
VIEWS = {'in': ((0, .5, 1.9), (-.2, 4.5, 1.4)), 'left': ((1.2, 2.2, 1.9), (-2.8, 2.6, 1.3)), 'right': ((-1.0, 1.6, 1.9), (2.8, 1.6, 1.4)), 'counter': ((.9, 2.2, 1.7), (1.4, 3.4, .95)), 'tools': ((1.7, 3.6, 1.8), (1.8, 4.8, 1.6)), 'nails': ((-.9, 1.3, 1.6), (-.85, 2.3, .75)), 'behind': ((.4, 4.3, 1.9), (2.2, 2.6, 1.0)), 'front': ((-.2, 3.9, 2.0), (-.2, 0, 1.3)), 'stock': ((-1.6, 3.3, 1.7), (-2.6, 4.0, 1.4)), 'up': ((.9, .8, 1.5), (-.4, 2.2, 2.6))}
if __name__ == '__main__': SHOP.build('clay_hardware_in', glass, solids, views=VIEWS)
