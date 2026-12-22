"""
The record store's inside in clay: the wall of records, the browsing bins, covers on their ledges, the counter with its
turntable. The same layout the plain one had (build_town.py's build_shop keeps the glass, the ceiling's collider and the walls);
see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_records_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

IX, Y0, Y1, FL, CH = 2.8, .2, 4.8, .05, 3.15
SHOP = Shop('RecordsIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-2.6, -1.2, .8, 2.2), (1.2, 2.6, .8, 2.2), (-.6, .6, FL - .3, 2.3)])
PAL = (0xD9534F, 0xE8AE44, 0x34587E, 0x4FA3A5, 0x2A282C, 0xF4E8D4, 0x7B5A80, 0x84A85E, 0xC0392B, 0x3F8C86, 0xE68038, 0x9A7AAC)
WHITE, PURP, PURP2, TEAL, TEAL2, VIN, YEL = 0xF0EADC, 0x8A6AA0, 0x5E4474, 0x4FA3A5, 0x2F7476, 0x1E1C20, 0xF0BE3A
CX, CY, CT = 1.4, 3.3, 1.02
CU0, CU1, CUY = -IX + .7, IX - .02, Y1 - .19; NC, CW = 12, (CU1 - CU0) / 12       # the wall of cubbies: 12 across, 6 up, .38 apart
white, cream = wood(WHITE, 0xD6CEBC, 6, .4), wood(CREAM, 0xDDCFB2, 6, .4)
behind = lambda x, y, z: (y > Y1 - .15) & (x > CU0 + .1) & (x < CU1 - .12) & (z < 2.50)

R.bead(PURP, PURP2, hide=behind); R.plaster(FL + .98, 0xF0E6D0, 0xDCCBA4, hide=behind)
R.rails((FL + 1.02, .032, .055, cream), (FL + .07, .07, .045, wood(PURP2, 0x432F56)), (CH - .08, .06, .09, wood(TEAL, TEAL2)), hide=behind)
R.casings(cream, t=.12); R.ceiling(0xEFE6D4, 0xCDBFA2, .28); R.checker(0xF0E8D6, 0xD6CAB0, TEAL, TEAL2, .33)

# ---------------------------------------------------------------- the wall of records
@piece('cubbies', 5, 9000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: y > Y1 - .012)
def _(c):
    m, w = (CU0 + CU1) / 2, CU1 - CU0; c.box((m, Y1 - .025, FL), (w, .03, 2.55), wood(PURP, PURP2, 6, .5), .008)
    for k in range(7): c.box((m, CUY, max(FL, k * .38 - .004)), (w, .36, .036), white, .012, .005)
    for k in range(NC + 1): c.box((CU0 + min(max(k * CW, .018), w - .018), CUY, FL), (.036, .36, 2.26), white, .012, .005)
    c.box((m, CUY - .01, 2.30), (w + .0, .40, .05), white, .020)
def spine_row(c, w, seed, lean):   # LPs side by side, spines out
    rng = np.random.default_rng(seed); x = -w / 2 + .012; last = None
    while x < w / 2 - (.075 if lean else .022):
        t = rng.uniform(.018, .028); q = [p for p in PAL if p != last][int(rng.integers(11))]; last = q; d, h = rng.uniform(0, .02), rng.uniform(.300, .318)
        c.box((x + t / 2, d, 0), (t - .003, .29, h), q, .004, .001)
        if rng.random() < .6: c.box((x + t / 2, d - .145, h * rng.uniform(.4, .7)), (t * .55, .004, rng.uniform(.03, .09)), CREAM if q != 0xF4E8D4 else VIN, .001)
        x += t
    if lean:
        with c.at((w / 2 - .024, .01, 0), ay=-11): c.box((-.008, 0, .004), (.020, .29, .305), PAL[(seed * 5) % 12], .004)
ROWS = {k: [] for k in range(6)}; rng = np.random.default_rng(9)
for r in range(6):
    for k in range(NC): ROWS[int(rng.integers(6))].append((CU0 + (k + .5) * CW, CUY - .015, r * .38 + (.033 if r else FL + .033), 0))
for k, p in ROWS.items(): piece('spines%d' % k, 1.2, 300, *p, hide=lambda x, y, z, n: (y > .12) | (z < .01))(lambda c, k=k: spine_row(c, CW - .05, k + 1, k % 2))

# ---------------------------------------------------------------- the covers: twelve records somebody in Maplewood loves
S = .31
def sun(c, y): c.ball((0, y, .02), (.085, .008, .085), 0xE8AE44); [c.rod((-.13, y - .003, z), (.13, y - .003, z), .009, 0xD9534F) for z in (-.055, -.030, -.005)]
def pines(c, y): [c.slab([(x - w, -.09), (x + w, -.09), (x, -.09 + 2.6 * w)], .010, g, (0, y, 0), .004) for x, w, g in ((-.07, .055, 0x3F6B4A), (.05, .07, 0x2F5A46), (.115, .035, 0x4E8A5E))]; c.ball((-.06, y, .10), (.022, .006, .022), CREAM)
def cat(c, y): c.ball((0, y, -.05), (.070, .010, .062), VIN); c.ball((0, y, .025), (.048, .010, .042), VIN); [c.slab([(g * .044, .04), (g * .014, .058), (g * .036, .088)], .010, VIN, (0, y, 0), .003) for g in (-1, 1)]; [c.ball((g * .018, y - .010, .030), (.008, .004, .010), YEL) for g in (-1, 1)]; c.line([(.06, y, -.08), (.11, y, -.05), (.10, y, .02)], .010, VIN)
def waves(c, y): [c.line([(x, y, z + .018 * math.sin(x * 40 + k)) for x in np.linspace(-.13, .13, 9)], .011, q) for k, (z, q) in enumerate(((-.09, CREAM), (-.05, 0x4FA3A5), (-.01, CREAM), (.03, 0x4FA3A5)))]; c.ball((.06, y, .095), (.030, .007, .030), 0xE8AE44)
def heart(c, y): c.P(lambda x, yy, z: np.maximum(((x / .085) ** 2 + (z / .085 - .75 * np.sqrt(np.abs(x) / .085)) ** 2 - 1) * .035, np.abs(yy - y) - .007), CREAM, (-.10, .10, y - .01, y + .01, -.10, .15), .003)
def disc(c, y): c.ball((0, y, 0), (.095, .008, .095), VIN); c.ball((0, y - .006, 0), (.034, .006, .034), 0xD9534F); c.ball((0, y - .011, 0), (.006, .004, .006), CREAM)
def guitar(c, y): c.ball((-.035, y, -.045), (.052, .010, .050), 0xC9843E); c.ball((-.005, y, -.010), (.038, .010, .036), 0xC9843E); c.rod((.01, y - .004, .005), (.095, y - .004, .095), .008, 0x5E3A22); c.ball((-.022, y - .010, -.030), (.014, .004, .014), VIN)
def moon(c, y): c.P(lambda x, yy, z: np.maximum(np.maximum(np.hypot(x, z) - .075, .066 - np.hypot(x - .034, z - .018)), np.abs(yy - y) - .007), CREAM, (-.09, .09, y - .01, y + .01, -.09, .09), .003); [c.ball((x, y, z), .008, YEL) for x, z in ((.06, .06), (.09, -.02), (.04, -.04), (-.10, .10))]
def bars(c, y): [c.box((-.10 + k * .04, y, -.11), (.028, .010, h), q, .003) for k, (h, q) in enumerate(((.08, 0xD9534F), (.15, 0xE8AE44), (.11, CREAM), (.20, 0x4FA3A5), (.13, 0xE68038), (.07, CREAM)))]
def boot(c, y): c.slab([(-.05, .10), (.025, .10), (.03, -.02), (.10, -.05), (.10, -.085), (-.05, -.085)], .012, 0x8E5232, (0, y, 0), .006); c.box((.02, y - .003, -.10), (.16, .012, .018), VIN, .004); c.torus((-.012, y - .008, .065), .016, .004, YEL, axis=1)
def bird(c, y): c.ball((0, y, 0), (.060, .010, .045), 0xC2362C); c.ball((.050, y, .040), (.032, .010, .030), 0xC2362C); c.rod((-.05, y, 0), (-.12, y, -.03), .014, 0x8E241E); c.slab([(.078, .045), (.078, .028), (.108, .034)], .010, YEL, (0, y, 0), .003); c.ball((.058, y - .010, .046), .006, VIN); c.rod((-.12, y, -.055), (.12, y, -.055), .007, 0x5E3A22)
def rings(c, y): [c.torus((x, y, z), r, .009, q, axis=1) for x, z, r, q in ((-.045, .02, .060, 0xD9534F), (.045, .02, .060, 0x34587E), (0, -.045, .060, 0xE8AE44))]
ART = ((sun, 0x7B5A80, 'DUSK'), (pines, 0x9CC4D8, 'PINES'), (cat, 0xE68038, 'TOMCAT'), (waves, 0x34587E, 'TIDES'), (heart, 0xC0392B, 'LOVE'), (disc, 0xF4E8D4, 'SPIN'), (guitar, 0x3F8C86, 'PORCH'), (moon, 0x2E3A5E, 'MOON'), (bars, 0x2A282C, 'JAZZ'), (boot, 0xE8AE44, 'BOOTS'), (bird, 0xDCE6E4, 'WINTER'), (rings, 0xF0E6D0, 'TRIO'))
def cover(c, k):   # its foot on the origin, leaning back on the wall
    f, bg, t = ART[k]
    with c.at((0, 0, .003), ax=-8): c.box((0, -.010, 0), (S, .012, S), wood(bg, INK, 12, .12), .004, .001); f_ = c.at((0, 0, S / 2 + .018)); f_.__enter__(); f(c, -.018); f_.__exit__(); c.text(t, (0, -.016, .048), .026, CREAM if sum(rgb(bg)) < 1.35 else INK, .005)
LEDGES, LZ = ((-1, .5, 4.35), (1, .45, 2.75)), (1.25, 1.7, 2.15, 2.6)
@piece('ledge0', 4, 900, *[(-IX, (LEDGES[0][1] + LEDGES[0][2]) / 2, z, 90) for z in LZ])
def _(c): L = LEDGES[0][2] - LEDGES[0][1]; c.box((0, -.05, -.012), (L, .10, .026), white, .010); c.box((0, -.094, .0), (L, .018, .042), white, .008)
@piece('ledge1', 3, 700, *[(IX, (LEDGES[1][1] + LEDGES[1][2]) / 2, z, -90) for z in LZ])
def _(c): L = LEDGES[1][2] - LEDGES[1][1]; c.box((0, -.05, -.012), (L, .10, .026), white, .010); c.box((0, -.094, .0), (L, .018, .042), white, .008)
COV = {k: [] for k in range(12)}; rng = np.random.default_rng(12); i = 0
for g, a, b in LEDGES:
    n = int((b - a) / .345)
    for zi, z in enumerate(LZ):
        for j in range(n):
            if rng.random() < .93: COV[(i * 5 + zi) % 12].append((g * (IX - .072), a + (j + .5) * (b - a) / n, z + .014, -90 * g))
            i += 1
COV[5].append((CX - .98, CY + .16, CT, 8)); 
for k, p in COV.items(): piece('cover%d' % k, 1, 420, *p, hide=lambda x, y, z, n: n[:, 1] > .6)(lambda c, k=k: cover(c, k))

# ---------------------------------------------------------------- the bins
def bin_(c, L, w):
    c.box((0, 0, FL), (L, w, .72), white, .025); c.box((0, 0, FL), (L + .03, w + .03, .10), wood(PURP2, 0x432F56), .02); c.box((0, 0, .755), (L + .05, w + .05, .055), white, .022); n = max(2, round(L / .6))
    for g in (-1, 1): panels(c, -L / 2 + .03, L / 2 - .03, n, g * (w / 2 - .01), FL + .15, .52, TEAL, TEAL2, g, .03)
    for x in (-L / 2 + .012, L / 2 - .012): c.box((x, 0, .80), (.024, w, .13), white, .008)
    for y in (-w / 2 + .012, w / 2 - .012): c.box((0, y, .80), (L, .024, .13), white, .008)
RUNS = ((-IX + .30, 2.4, 90, 3.6, .50, (1,)), (-.75, 2.15, 90, 2.4, .94, (-1, 1)), (1.6, 1.25, 0, 1.5, .80, (-1, 1)))
for k, (x, y, a, L, w, sides) in enumerate(RUNS): piece('bin%d' % k, L * .85, 2400, (x, y, 0, a), vox=.0028)(lambda c, L=L, w=w: bin_(c, L, w))
@piece('split', 3, 500, (-.75, 2.15, .80, 90, 1), (1.6, 1.25, .80, 0, .62))
def _(c): c.box((0, 0, 0), (2.36, .024, .17), white, .008)
SECT = {k: [] for k in range(4)}; rng = np.random.default_rng(5); CARDS = []
for x, y, a, L, w, sides in RUNS:   # a section: sleeves standing one behind the other, leaning back; a card between two of them
    n = int((L - .08) / .37); step = (L - .06) / n
    for sd in sides:
        for j in range(n):
            u = -L / 2 + .03 + (j + .5) * step; v = -sd * 0 if len(sides) == 1 else sd * w / 4   # along the bin, across it
            yaw = (90 if sd > 0 else -90) if a else (180 if sd > 0 else 0)
            p = (x + v, y + u) if a else (x + u, y + v); SECT[int(rng.integers(4))].append((*p, .80, yaw, 1 if w != .80 else .84))
def section(c, seed):   # the browser stands at -Y
    rng = np.random.default_rng(seed + 20); last = None
    for i in range(11):
        q = [p for p in PAL if p != last][int(rng.integers(11))]; last = q
        with c.at((rng.uniform(-.006, .006), -.175 + i * .032, 0), ax=-15 - 3 * math.sin(i * 1.7 + seed)): c.box((0, 0, 0), (S, .011, S - .004 + rng.uniform(-.004, .004)), q, .004, .001); (c.ball((0, -.006, .17), (.09, .006, .09), CREAM if q != 0xF4E8D4 else 0xD9534F) if i == 0 else None)
    with c.at((0, .195, 0), ax=-10): c.box((0, 0, 0), (S + .02, .012, S + .045), YEL, .005)
for k, p in SECT.items(): piece('section%d' % k, 1.2, 560, *p)(lambda c, k=k: section(c, k))
for n, t, at in (('pop', 'POP / ROCK', (-.75, 2.15 - 1.235, .90, 0)), ('jazz', 'JAZZ', (-.75, 2.15 + 1.235, .90, 180)), ('soul', 'SOUL', (1.6 - .785, 1.25, .90, -90)), ('folk', 'FOLK', (-IX + .30, .575, .90, 0))):
    @piece('genre_' + n, 1.2, 520, at)
    def _(c, t=t): c.box((0, 0, 0), (.62 if n != 'folk' else .48, .026, .19), YEL, .010); c.text(t, (0, -.013, .095), .095 if len(t) < 6 else .068, PURP2, .010)

# ---------------------------------------------------------------- the counter
@piece('counter', 2.5, 3400, (CX, CY, 0, 0), vox=.0028)
def _(c):
    c.box((0, 0, FL), (2.2, .60, .50), white, .025); c.box((0, 0, FL), (2.26, .66, .09), wood(PURP2, 0x432F56), .025); panels(c, -1.06, 1.06, 5, -.302, FL + .12, .35, PURP, PURP2); panels(c, -1.06, 1.06, 4, .302, FL + .12, .35, PURP, PURP2, 1); c.box((0, 0, .545), (2.12, .52, .03), wood(0x2F5A5C, 0x1F3E40, 14, .5), .008)
    with c.at((0, 0, .54)): case_frame(c, 2.2, .60, CT - .54, OAK, OAK2)
for k in range(3):
    @piece('single%d' % k, 1, 420, *[(CX - .9 + (i + .5) * .2, CY - .02 + .05 * (i % 2), .578, 0) for i in range(k, 9, 3)])
    def _(c, k=k):   # 45s in the case, half out of their sleeves
        with c.at((0, 0, 0), ax=-20): c.box((0, 0, 0), (.175, .010, .175), PAL[(k * 5 + 1) % 12], .004)
        with c.at((.012, -.008, .10), ax=-20): c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .072, np.abs(y) - .004), lambda x, y, z: np.where((np.hypot(x, z) < .028)[:, None], rgb(PAL[(k * 4 + 1) % 12]), rgb(VIN)), (-.075, .075, -.006, .006, -.075, .075), .001)
piece('register', 1.7, 2200, (CX + .55, CY + .06, CT, 180, .90))(made(DINER, 'register'))
@piece('turntable', 1.5, 2400, (CX - .45, CY + .02, CT, 0))
def _(c):
    c.box((0, 0, .015), (.48, .38, .075), grain(0x8A5C3A, 0x5E3A22, 0, 50, .5), .014); [c.cyl((x, y, 0), .024, .02, INK, .005) for x in (-.19, .19) for y in (-.14, .14)]; c.box((0, 0, .088), (.45, .35, .008), wood(0xC9CDCF, 0x9AA0A4), .004)
    c.cyl((-.055, 0, .092), .152, .020, 0x4A4648, .006); c.P(lambda x, y, z: np.maximum(np.hypot(x + .055, y) - .148, np.abs(z - .117 - .0012 * np.sin(np.hypot(x + .055, y) * 480)) - .005), lambda x, y, z: np.where((np.hypot(x + .055, y) < .048)[:, None], rgb(0xE8AE44), mix(paint(len(x), VIN), 0x6A6670, .5 * ss(np.sin(np.hypot(x + .055, y) * 480), .2, 1))), (-.21, .1, -.15, .15, .108, .126), .001); c.cyl((-.055, 0, .118), .006, .016, STEEL)
    c.cyl((.170, .115, .092), .030, .035, STEEL, .008); c.line([(.170, .115, .135), (.165, .02, .137), (.115, -.065, .132)], .008, CHROME); c.box((.100, -.082, .118), (.028, .045, .020), INK, .006); c.ball((.17, -.12, .105), (.018, .018, .012), CHROME); c.ball((.115, -.145, .103), (.010, .010, .008), 0xD9534F)
@piece('stack', 1.2, 700, (CX - .02, CY + .06, CT, 0))
def _(c):
    rng = np.random.default_rng(3)
    for k in range(7):
        with c.at((rng.uniform(-.008, .008), rng.uniform(-.008, .008), k * .013), az=rng.uniform(-8, 8)): c.box((0, 0, 0), (S, S, .0125), PAL[(k * 5 + 2) % 12], .003)
    with c.at((0, 0, .092), az=6): c.ball((0, 0, 0), (.08, .08, .006), CREAM); c.text('NEW', (0, 0, .004), .055, 0xC0392B, .005, up=True)
@piece('cashier', 1.6, 1500, (CX, CY - .10, 2.40, 0))
def _(c):
    c.box((0, 0, 0), (.94, .045, .31), YEL, .025)
    for f in (0, 180):
        with c.at((0, 0, 0), az=f): c.text('CASHIER', (0, -.022, .155), .122, VIN, .014)
    [c.rod((x, 0, .30), (x, 0, .745), .006, IRON) for x in (-.38, .38)]
@piece('boxes', 1.4, 2200, (IX - .40, .56, FL, 0), (.10, 3.72, FL, 90, .9))
def _(c):   # an open box of records
    w, d, h = .48, .36, .27; q = wood(0xC39A66, 0x9A7444, 12, .4); c.box((0, 0, 0), (w, d, .014), q, .003)
    for y in (-d / 2, d / 2): c.box((0, y, 0), (w, .014, h), q, .004)
    for x in (-w / 2, w / 2): c.box((x, 0, 0), (.014, d, h), q, .004)
    for y in (-1, 1):
        with c.at((0, y * d / 2, h - .004), ax=-y * 35): c.box((0, 0, 0), (w - .01, .012, .12), q, .004)
    for x in (-1, 1):
        with c.at((x * w / 2, 0, h - .004), ay=x * 30): c.box((0, 0, 0), (.012, d - .01, .12), q, .004)
    rng = np.random.default_rng(8)
    for i in range(13):
        with c.at((-w / 2 + .040 + i * .032, 0, .014), ay=5 + 3 * math.sin(i * 2)): c.box((0, 0, 0), (.013, .315, .315), PAL[(i * 7 + 2) % 12], .003)
@piece('rug', 2.2, 1300, (.10, .82, FL, 0))
def _(c): c.P(lambda x, y, z: smax(np.hypot(x, y) - .47, np.abs(z - .008) - .010 - .002 * np.sin(np.hypot(x, y) * 150), .008), lambda x, y, z: np.where((np.hypot(x, y) < .15)[:, None], rgb(0xE68038), np.where((np.hypot(x, y) < .03)[:, None], rgb(CREAM), mix(paint(len(x), 0x2E2A30), 0x5E5866, .8 * ss(np.sin(np.hypot(x, y) * 150), .1, .9)))), (-.48, .48, -.48, .48, -.01, .03), .003)   # new: a rug like a record

# ---------------------------------------------------------------- high on the walls, and overhead
DISCS = [(CU0 + .25 + k * (CU1 - CU0 - .5) / 10, Y1 - .022, 2.72 + .015 * (k % 2), 0) for k in range(11)]
for k, (r, v) in enumerate(((.155, VIN), (.105, 0xC0392B), (.155, YEL))): piece('disc%d' % k, 1, 500, *(DISCS[0::4] if k == 0 else DISCS[1::2] if k == 1 else DISCS[2::4]))(lambda c, r=r, v=v, k=k: record(c, r, PAL[(3, 5, 0)[k]], v))
POST = {k: [] for k in range(3)}
for k in range(9): POST[k % 3].append((-IX + .36 + k * (2 * IX - .72) / 8, Y0 + .022 + .012 * (k % 2), 2.70 + .02 * math.sin(k * 3), 180))
for k, (t, u, bg, f) in enumerate((('LIVE', 'AT THE BARN', 0xD9534F, guitar), ('SNOWED IN', 'WINTER TOUR', 0x34587E, moon), ('LOUD', 'BUT POLITE', 0xE8AE44, disc))):
    @piece('poster%d' % k, 1.2, 1100, *POST[k])
    def _(c, t=t, u=u, bg=bg, f=f, k=k):
        c.box((0, 0, -.29), (.46, .012, .58), wood(bg, INK, 9, .12), .004); g = c.at((0, 0, .035)); g.__enter__(); f(c, -.012); g.__exit__(); c.text(t, (0, -.006, .215), .084 if len(t) < 6 else .050, CREAM if k != 2 else VIN, .008); c.text(u, (0, -.006, -.205), .042, CREAM if k != 2 else VIN, .006); [c.ball((x, -.008, z), .009, CHROME) for x in (-.20, .20) for z in (-.265, .265)]
TUBES = ((-.75, 2.4, CH - .012, 90), (1.4, 2.4, CH - .012, 90))
@piece('tubes', 2.6, 700, *TUBES)
def _(c): c.box((0, 0, -.055), (2.4, .28, .06), white, .02); [c.box((x, 0, -.10), (.05, .24, .07), white, .015) for x in (-1.17, 1.17)]
@glows('FluoroTube', 0xF6F0E2, 2.2, 2.6, 320, *TUBES)
def _(c): [c.rod((-1.14, y, -.082), (1.14, y, -.082), .026, 0) for y in (-.065, .065)]
@piece('mirrorball', 1.2, 1500, (.42, 1.95, CH - .01, 0))
def _(c):   # new: left up since the harvest dance
    c.rod((0, 0, 0), (0, 0, -.22), .006, IRON); c.cyl((0, 0, -.235), .030, .025, CHROME, .006); a = lambda x, y: np.arctan2(y, x) / (tau / 18); b = lambda z: np.arcsin(np.clip((z + .375) / .15, -1, 1)) / (pi / 12)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.375), (.15, .15, .15)) - .004 * np.minimum(ss(.5 - np.abs(a(x, y) % 1 - .5), .04, .16), ss(.5 - np.abs(b(z) % 1 - .5), .04, .16)), lambda x, y, z: pick((0xE4EAEE, 0xB8C6D2, 0xD6C6E0, 0xC6DEDE, 0xF4F4F0), hash2(np.floor(a(x, y)), np.floor(b(z)) + 5)), (-.16, .16, -.16, .16, -.53, -.22), .002)

def glass(): return [boxes('case', panes(CX, CY, .57, 2.2, .60, CT - .582))]
def solids():
    B = [R.floor(), ((CU0 + CU1) / 2, CUY, FL, CU1 - CU0, .36, 2.3), (CX, CY, FL, 2.24, .64, CT - FL), (CX + .55, CY + .06, CT, .40, .38, .48), (CX - .45, CY + .02, CT, .48, .38, .12), (IX - .40, .56, FL, .50, .38, .33), (.10, 3.72, FL, .36, .46, .33)]
    B += [(x, y, FL, *((w, L) if a else (L, w)), 1.0) for x, y, a, L, w, _ in RUNS]
    return boxes('RecordsInside-colonly', B)
VIEWS = {'in': ((.1, .4, 1.9), (.2, 4.5, 1.4)), 'left': ((.7, 2.4, 1.9), (-2.8, 2.3, 1.3)), 'right': ((-1.3, 1.6, 1.9), (2.8, 1.6, 1.4)), 'counter': ((.9, 2.2, 1.8), (1.3, 3.4, 1.0)), 'wall': ((.9, 3.9, 1.7), (.6, 4.8, 1.4)), 'bins': ((-.1, 1.3, 1.8), (-.9, 2.3, .9)), 'covers': ((-1.7, 2.2, 1.8), (-2.8, 2.6, 1.75)), 'front': ((-.2, 3.9, 2.0), (-.2, 0, 1.8)), 'behind': ((.3, 4.2, 2.0), (2.2, 2.6, 1.0)), 'floor': ((1.7, 2.3, 1.9), (2.0, .6, .6))}
if __name__ == '__main__': SHOP.build('clay_records_in', glass, solids, views=VIEWS)
