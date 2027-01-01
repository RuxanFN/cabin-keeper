"""
The ten houses' front rooms in clay, as you see them through their windows and open doors: planks, wainscot, plaster, the
furniture people sit in (data/town_homes.gd says where, and has the layout and wall colour of each house), curtains, and on the
back wall something of whoever lives there. Origin: the middle of the front wall at the room's floor.
    blender -b --factory-startup --python blender/build_homes_inside.py -- house01 [--out dir] [--preview prefix --only a,b --views in]
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from town_houses import HOUSES
from clay_room import *
import build_library_inside as LIB
from build_records_inside import SHOP as RECORDS

KEY = next(a for a in sys.argv if a in HOUSES); W = HOUSES[KEY].w
GD = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/data/town_homes.gd'), encoding='utf8').read()
KIND, WALL = re.search(r'"%s": \["(\w+)", Color\("#(\w+)"\)' % KEY, GD).groups(); WALL = int(WALL, 16)
FABRIC, CURTAIN, PICTURE = {'house01': (0x3F5E7A, 0xC9822E, 'lake'), 'house02': (0x4F6B5A, 0x8E3B35, 'dusk'), 'house03': (0x3F5E7A, 0x5B4A7A, 'lake'), 'house04': (0x4F6B5A, 0x3E5A4A, 'dusk'),
    'house06': (0x8A5A2A, 0xB86A7A, 'lake'), 'house08': (0x6B4A32, 0x5A4632, 'dusk'), 'house09': (0x9A3A2E, 0x33507A, 'dusk'), 'house12': (0x8E3B35, 0x8E3B35, 'lake'),
    'house14': (0x7A4A6A, 0x7A4A6A, 'dusk'), 'house15': (0x2F6F73, 0x2E3A5A, 'lake')}[KEY]
def tone(c, t): return sum(int(max(0, min(255, ((c >> q) & 255) * t))) << q for q in (16, 8, 0))
SEED = sum(map(ord, KEY)); IX, Y0, Y1, FL, CH = W / 2 - .16, .16, 3.59, .014, 2.63
WX, WW, WZ, AX, DW = min(2.4, W / 2 - 1.15), 1.5 if W >= 7.5 else 1.3, .85, W / 2 - 1.4, 1.05   # town_map.py bld()'s
SHOP = Shop(KEY.capitalize() + 'In'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(g * WX - WW / 2, g * WX + WW / 2, WZ, WZ + 1.3) for g in (-1, 1)] + [(-DW / 2, DW / 2, -.3, 2.15)])
oak, dk, brass = lambda ax=0: grain(0x94643C, 0x66421F, ax, 30, .5), lambda ax=0: grain(0x6A4428, 0x452B18, ax, 30, .5), wood(BRASS, 0x96692A, 14, .5)
trim, cloth = wood(0xEFE3C8, 0xD5C5A2, 5, .35), wood(FABRIC, tone(FABRIC, .72), 9, .45)
def fit(x, rigid=False): return x if abs(x) <= 1.2 else x - math.copysign((8 - W) / 2 if rigid or abs(x) > 3 else 2.4 - WX, x)   # town_homes.gd's
def hall(x, y, z): return (y > Y1 - .13) & (np.abs(x - AX) < .47) & (z < 2.06)

# ---------------------------------------------------------------- the room
R.bead(tone(WALL, .74), tone(WALL, .52), .82, w=.17, tris=5200, hide=hall); R.plaster(FL + .80, WALL, tone(WALL, .86), 4200, hide=hall)
R.rails((FL + .83, .035, .055, trim), (FL + .07, .07, .045, trim), (CH - .05, .05, .06, trim), hide=hall); R.casings(trim); R.ceiling(0xEADDC3, 0xCDBB97); R.beams((1.2, 2.45), h=.12, w=.14)
R.planks((0x8E6238, 0x7E5430, 0x9C7044), 0x4E321C, n=2)
@piece('halldoor', 2.4, 900, (AX, Y1 - .02, FL, 0), hide=lambda x, y, z, n: y > .06)
def _(c): [c.box((g * .515, 0, 0), (.11, .085, 2.10), trim, .025) for g in (-1, 1)]; c.box((0, -.005, 2.04), (1.18, .10, .13), trim, .03)
@piece('inner', 2.2, 1300, (AX - .46, 3.62, 0, 0))
def _(c):   # hangs on bld()'s HomeInner hinge
    c.box((.46, 0, .022), (.90, .05, 2.0), oak(2), .018)
    for z, h in ((.20, .62), (1.0, .82)):
        for x in (.27, .65): c.box((x, -.022, z), (.27, .035, h), dk(2), .018)
    c.ball((.80, -.055, .98), .034, brass); c.box((.80, -.026, .90), (.06, .015, .17), brass, .006)

# ---------------------------------------------------------------- curtains: a pair at each window; town_home.gd draws them by their width
PX_, PW = .87 * WW / 1.3, .86 * WW / 1.3
@piece('rail', 2.4, 1300, *[(g * WX, Y0 + .06, 2.17, 180) for g in (-1, 1)])
def _(c):
    c.rod((-PX_ - .04, 0, .02), (PX_ + .04, 0, .02), .017, dk(0)); [c.ball((g * (PX_ + .06), 0, .02), .034, brass) for g in (-1, 1)]; [c.rod((g * (PX_ - .06), 0, .02), (g * (PX_ - .06), .06, .02), .014, IRON) for g in (-1, 1)]
    c.P(lambda x, y, z: smax(np.abs(y + .045 + .012 * np.sin(x * 44)) - .013, np.maximum(np.abs(x) - PX_ - .02, np.maximum(-.17 - .03 * np.abs(np.sin(x * 11)) - z, z - .06)), .008), stripes(CURTAIN, tone(CURTAIN, .8), .143, 0, .5), (-PX_ - .04, PX_ + .04, -.08, -.01, -.21, .07), .004)
for i, (g, s) in enumerate([(g, s) for g in (-1, 1) for s in (-1, 1)]):
    @piece('curtain%d' % i, 1.7, 900, (g * WX + s * PX_, Y0 + .10, 2.17, 0))
    def _(c, s=s):   # from its hinge toward the window's middle
        a, b = sorted((0, -s * PW)); c.P(lambda x, y, z: smax(np.abs(y + .026 * np.sin(x * 40)) - .012, np.maximum(np.maximum(a - x, x - b), np.maximum(-1.33 - z, z - .01)), .008), lambda x, y, z: mix(mix(paint(len(x), CURTAIN), tone(CURTAIN, .7), .6 * ss(np.sin(x * 40), -.4, 1)), 0xEADFC6, ((z < -1.22) & (z > -1.27)).astype(float)), (a - .01, b + .01, -.05, .05, -1.35, .02), .004)

# ---------------------------------------------------------------- furniture
def armchair(c):
    c.box((0, .02, .11), (.80, .72, .18), cloth, .06); c.box((0, -.04, .27), (.56, .62, .155), wood(tone(FABRIC, 1.14), FABRIC, 9, .4), .06); c.box((0, .31, .22), (.76, .19, .84), cloth, .085)
    for g in (-1, 1): c.box((g * .36, 0, .2), (.17, .66, .30), cloth, .07); c.rod((g * .36, -.31, .52), (g * .36, .24, .52), .088, cloth, k=.03); c.torus((g * .36, -.392, .52), .035, .010, tone(FABRIC, .7), axis=1); [c.lathe([(0, 0), (.022, 0), (.036, .13), (0, .13)], dk(2), (g * .32, y, 0), .008) for y in (-.28, .30)]
    c.P(lambda x, y, z: smax(np.maximum(np.abs(y - .20 - .10 * ss(z, .95, 1.06)) - .018, np.abs(x) - .24), np.maximum(.74 - z, z - 1.075), .02), check(CREAM, 0xB9493E, .09, (0, 2)), (-.27, .27, .15, .34, .72, 1.10), .008)   # a crocheted square over its back
def rocker(c):
    w = dk(2); c.box((0, -.01, .405), (.48, .46, .045), oak(1), .02); c.ball((0, -.02, .447), (.20, .19, .026), cloth, .01)
    for x in (-.20, .20):
        c.line([(x, -.48 + .16 * k, .022 + .10 * ((k - 3) / 3) ** 2) for k in range(7)], .022, w); [c.rod((x, y0, .03), (x, y1, .42), .021, w) for y0, y1 in ((-.18, -.17), (.20, .18))]
        c.rod((x, .19, .42), (x * 1.06, .30, 1.10), .021, w); c.rod((x * 1.12, -.19, .64), (x * 1.08, .23, .66), .026, oak(1)); c.rod((x * 1.05, -.18, .43), (x * 1.1, -.18, .64), .017, w)
    c.box((0, .30, 1.02), (.50, .045, .15), oak(0), .022); [c.rod((x, .20, .43), (x, .30, 1.04), .012, w) for x in (-.12, -.04, .04, .12)]
def stove(c):   # a small cast range on a stone hearth, its pipe through the ceiling
    c.box((0, .02, 0), (.92, .60, .045), wood(0x9A948C, 0x77716A, 6, .5), .02); k = wood(0x34322F, 0x23211F, 8, .5)
    [c.lathe([(0, .04), (.045, .04), (.03, .18), (0, .18)], k, (g * .22, y, 0), .008) for g in (-1, 1) for y in (-.12, .17)]; c.box((0, .03, .16), (.56, .42, .52), k, .035); c.box((0, .02, .67), (.64, .50, .045), k, .018)
    c.box((0, -.185, .25), (.36, .03, .29), wood(0x44413D, 0x2B2927, 8, .4), .018); c.box((0, -.19, .57), (.30, .025, .055), k, .01); c.ball((.14, -.215, .60), .018, brass); c.rod((.155, -.225, .34), (.155, -.225, .46), .012, brass)
    c.rod((0, .10, .70), (0, .10, CH + .02), .075, k); [c.torus((0, .10, z), .080, .012, brass if z > 2 else k) for z in (.74, 1.45, 2.05)]
    c.lathe([(0, .715), (.085, .715), (.10, .76), (.07, .83), (.02, .845), (0, .85)], 0x3E6FA8, (-.17, -.04, 0), .008); c.ball((-.17, -.04, .86), .018, INK); c.line([(-.255, -.04, .80), (-.24, -.04, .92), (-.10, -.04, .92), (-.085, -.04, .80)], .008, IRON); c.rod((-.09, -.06, .775), (-.02, -.09, .83), .014, 0x3E6FA8)   # a kettle
def lamp(c): c.lathe([(0, 0), (.16, 0), (.17, .03), (.05, .06), (0, .07)], brass, r=.008); c.rod((0, 0, .04), (0, 0, 1.20), .017, brass); c.ball((0, 0, .62), .032, brass); c.lathe([(.12, 1.16), (.20, 1.16), (.13, 1.45), (.10, 1.45), (.09, 1.42), (.0, 1.42), (.0, 1.40), (.10, 1.40), (.17, 1.18)], lambda x, y, z: mix(mix(paint(len(x), 0xF0DDB4), 0xD9BC84, .4 * ss(np.sin(np.arctan2(y, x) * 18), 0, 1)), CURTAIN, ((z < 1.185) | (z > 1.43)).astype(float)), r=.006)
def rug(c):   # braided
    e = lambda x, y: np.hypot(x / 1.18, y / .98); q = [0xC4AC82, FABRIC, tone(CURTAIN, .85), tone(FABRIC, .8), 0xC4AC82, tone(CURTAIN, .7)]; P = np.array([rgb(v) for v in q])
    c.P(lambda x, y, z: smax((e(x, y) - 1) * .98, np.abs(z - .006) - .010 - .004 * np.abs(np.sin(e(x, y) * 56)), .006), lambda x, y, z: mix(P[(np.floor(e(x, y) * 13.4).astype(int)) % 6], 0x3A2A1E, .30 * ss(np.sin(np.arctan2(y, x) * 90 + np.floor(e(x, y) * 17.8) * 1.6), .1, 1)), (-1.2, 1.2, -1.0, 1.0, -.01, .025), .002)
SHX = [.10, .56, 1.00, 1.44]
def bookcase(c):   # along X, open to -Y: turned to its wall
    shelves(c, 1.52, .36, SHX, 1.96, 3, 0x94643C, 0x66421F); rng = np.random.default_rng(SEED)
    for k, z in enumerate(SHX):
        for b, x in enumerate((-.71, .04)):
            if (k + b) % 3 != 2:
                with c.at((x, -.03, z)): LIB.stand(c, LIB.run_(SEED + 7 * k + b, .64 if (k + b) % 2 else .44, .36), .30)
            else:   # crocks and a jar or two
                for j in range(3):
                    r, t = rng.uniform(.06, .085), rng.uniform(.14, .25); q = (0xB4663E, CREAM, 0x5E86A0, 0x6E8A5A, 0xD0A24A)[int(rng.integers(5))]; c.lathe([(0, 0), (r * .8, 0), (r, t * .4), (r * .7, t * .85), (r * .78, t), (0, t)], wood(q, tone(q, .78), 12, .4), (x + .12 + j * .21, -.02, z), .010)
    c.lathe([(0, 1.99), (.08, 1.99), (.11, 2.08), (.07, 2.22), (.085, 2.25), (0, 2.25)], wood(0x5E86A0, 0x456A84, 12, .4), (-.45, 0, 0), .010); c.box((.32, 0, 1.99), (.42, .27, .17), wood(0xB98A52, 0x84592E, 40, .6), .02)
def bench(c, L=1.2, col=0x94643C): c.box((0, 0, .47), (L, .38, .055), grain(col, tone(col, .68), 0, 30, .5), .022); [c.box((g * (L / 2 - .12), 0, 0), (.05, .32, .48), dk(2), .016) for g in (-1, 1)]; c.box((0, 0, .20), (L - .26, .05, .07), dk(0), .014)
def land(dusk):   # hills by a lake, or at dusk
    a, b, d, s = (0xB0805E, 0x6A5A7A, 0x3E5E74, 0xF0C48A) if dusk else (0x7E8FA0, 0x4E6B5A, 0x9CC0D4, 0xC8DCE6); return LIB.land(a, b, d, s)
def picture(c): frame(c, .74, .56, land(PICTURE == 'dusk'))
def logs(c):   # new: split logs in a basket
    c.lathe([(0, 0), (.19, 0), (.235, .24), (.21, .24), (.17, .03), (0, .03)], lambda x, y, z: mix(paint(len(x), 0xB98A52), 0x7A5228, .7 * ss(np.sin(z * 170) * np.sin(np.arctan2(y, x) * 18), 0, .6)), r=.008)
    for x, y, a in ((-.09, .02, 8), (.08, .05, -10), (0, -.07, 2), (.01, .09, -4)):
        with c.at((x, y, .06), ay=a): c.cyl((0, 0, 0), .062, .34, lambda X, Y, Z: mix(mix(paint(len(X), 0x7A583A), 0x54381F, .5 * ss(np.sin(np.arctan2(Y, X) * 9), 0, 1)), 0xE2C090, (Z > .325).astype(float)), .012)
def plant(c):   # a tall rubber plant in a pot
    c.lathe([(0, 0), (.14, 0), (.18, .27), (.20, .27), (.20, .32), (.165, .32), (.15, .28), (0, .28)], wood(0xB4663E, 0x8E4A2C, 12, .5), r=.010); c.ball((0, 0, .28), (.155, .155, .03), 0x4A3426); c.line([(0, 0, .28), (.02, .01, .6), (-.01, 0, .98)], .017, 0x6A4A2C)
    for i in range(15):
        a, z = i * 2.4, .40 + .042 * i; r = .27 - .010 * i
        with c.at((0, 0, z), az=math.degrees(a)):
            with c.at((r * .62, 0, .05), ay=-28): c.ball((0, 0, 0), (r * .55, r * .27, .014), wood((0x3F7048, 0x4E8450, 0x5E9458)[i % 3], 0x2E5638, 14, .4)); c.rod((-r * .8, 0, -.01), (-r * .4, 0, 0), .009, 0x5E8A4A)
def at(name, f, S, tris, x, y, z=0, yaw=0, **k): piece(name, S, tris, (x, y, FL + z, yaw), **k)(f)
back, wallhide = Y1 - .022, dict(hide=lambda x, y, z, n: y > .006)
def common(x): at('picture', picture, 1.5, 900, x, back, 1.72, **wallhide); at('lamp', lamp, 1.9, 1100, fit(3.35), .8)
RUG = dict(vox=.0022, hide=lambda x, y, z, n: n[:, 2] < -.5)
deg = math.degrees
if KIND == 'hearth':
    piece('armchair', 2, 2600, (fit(-2.35), 1.8, FL, deg(.55)), (fit(2.35), 1.8, FL, -deg(.55)))(armchair); at('stove', stove, 2.7, 3400, 0, 3.28); at('rug', rug, 2.6, 1800, 0, 2.1, **RUG); common(fit(-1.5))
    at('clock', lambda c: clock(c, .19, brass, at=(5, 10)), 1.3, 1100, fit(-2.6), back, 1.80, **wallhide); at('bookcase', bookcase, 2.6, 6500, -IX + .22, 2.72, 0, 90, hide=lambda x, y, z, n: y > .17); at('plant', plant, 1.6, 2400, fit(-3.4), .62); at('logs', logs, 1.3, 1500, -.72, 3.26, 0, 10)
elif KIND == 'table':
    TX = fit(-2.5, True); common(TX - .1)
    @piece('table', 2.4, 3000, (TX, 1.9, FL, 0))
    def _(c):
        c.box((0, 0, .715), (1.34, .86, .045), oak(0), .02); c.box((0, 0, .63), (1.16, .70, .09), dk(0), .014); [c.lathe([(0, 0), (.030, 0), (.045, .10), (.028, .18), (.044, .45), (.034, .56), (.052, .60), (.052, .72), (0, .72)], dk(2), (g * .56, y, 0), .008) for g in (-1, 1) for y in (-.33, .33)]
        c.box((0, 0, .758), (.40, .88, .010), check(CREAM, CURTAIN, .10), .004); c.lathe([(0, .768), (.09, .768), (.18, .84), (.165, .845), (.08, .785), (0, .785)], wood(0x5E86A0, 0x456A84, 12, .4), r=.008); rng = np.random.default_rng(SEED)
        for i in range(7): a = i * 2.4; c.ball((.075 * math.cos(a) * (i > 0), .075 * math.sin(a) * (i > 0), .845 + .035 * (i < 3)), .047, (0xB8352A, 0xE0912E, 0x9AA83E)[i % 3])
        for g in (-1, 1): c.lathe([(0, .762), (.10, .762), (.125, .778), (.118, .782), (.09, .77), (0, .77)], CREAM, (g * .44, .06, 0), .004)
    piece('chair', 1.8, 1300, *[(TX + g * .9, 1.9, FL, -90 * g) for g in (-1, 1)])(LIB.SHOP.pieces['chair'][0]); at('stove', stove, 2.7, 3400, 0, 3.28); at('bookcase', bookcase, 2.6, 6500, IX - .22, 1.95, 0, -90, hide=lambda x, y, z, n: y > .17)
    at('rug', rug, 2.6, 1800, fit(1.6), 2.0, **RUG); BX_ = fit(2.6); at('logs', logs, 1.3, 1500, -.72, 3.26, 0, 10)
    @piece('bench', 2, 3200, (BX_, .56, FL, 180))
    def _(c):   # a kitchen bench under the window: the stew pot, bread in a basket
        bench(c, 1.1); c.lathe([(0, .525), (.15, .525), (.175, .56), (.175, .72), (.185, .73), (.12, .775), (0, .79)], wood(0xA8382E, 0x7E2822, 9, .4), (.26, 0, 0), .010); c.ball((.26, 0, .80), .024, INK); [c.torus((.26 + g * .185, 0, .67), .032, .011, INK, axis=1) for g in (-1, 1)]
        c.lathe([(0, .525), (.14, .525), (.18, .61), (.165, .61), (.12, .54), (0, .54)], lambda x, y, z: mix(paint(len(x), 0xC39A5E), 0x8A6232, .7 * ss(np.sin(z * 200), 0, .6)), (-.27, 0, 0), .006); [c.ball((-.27 + x, y, .62), (.085, .055, .048), wood(0xCB8A42, 0x8E5226, 18, .5)) for x, y in ((-.05, .04), (.05, -.04))]
    @piece('spices', 1.3, 1700, (fit(-1.6, True) if W > 7 else -.86, back, 1.42, 0), **wallhide)
    def _(c):   # two little shelves of jars
        for z in (0, .24):
            c.box((0, -.06, z), (.58, .12, .024), oak(0), .008)
            for i, x in enumerate(np.linspace(-.23, .23, 5)): q = (0xB4552E, 0xD0A24A, 0x6E8A5A, 0x7A4A32, 0xC9B07A)[(i + int(z * 9)) % 5]; c.cyl((x, -.06, z + .024), .036, .095, q, .010); c.cyl((x, -.06, z + .118), .038, .022, 0xD5C5A2, .006)
        [c.box((g * .295, -.06, -.02), (.026, .13, .42), oak(2), .010) for g in (-1, 1)]
else:
    at('rocker', rocker, 2, 2000, fit(-2.35), 1.75, 0, deg(.6)); at('armchair', armchair, 2, 2600, fit(2.35), 1.75, 0, -deg(.6)); at('rug', rug, 2.6, 1800, 0, 2.0, **RUG); common(fit(-1.6))
    at('clock', lambda c: clock(c, .19, brass, at=(5, 10)), 1.3, 1100, fit(-2.6), back, 1.80, **wallhide); at('bookcase', bookcase, 2.6, 6500, -IX + .22, 2.68, 0, 90, hide=lambda x, y, z, n: y > .17)
    @piece('bench', 2, 3000, (fit(-1.9) + .1, 3.34, FL, 0))
    def _(c):   # books and a candle on it
        bench(c, 1.0)
        for k, (a, q) in enumerate(((4, 0x2F4F78), (-8, 0x8A302A), (12, 0x94713C))):
            with c.at((-.22, 0, .525 + .045 * k), az=a): c.box((0, 0, 0), (.27, .20, .042), q, .008)
        c.lathe([(0, .525), (.06, .525), (.065, .54), (.022, .55), (0, .55)], brass, (.26, 0, 0), .005); c.cyl((.26, 0, .54), .022, .14, 0xF2E8D0, .008); c.rod((.26, 0, .67), (.26, 0, .70), .004, INK)
    @piece('player', 2, 2600, (-.1, 3.32, FL, 0))
    def _(c):   # the record player on its cabinet, a few records under it
        c.box((0, 0, .10), (.62, .42, .52), oak(0), .025); c.box((0, -.20, .15), (.54, .05, .38), 0x3A281A, .01); [c.box((-.22 + .035 * i, -.215, .16), (.026, .05, .33), LIB.BOOKC[i % 10], .004) for i in range(13)]; [c.rod((g * .25, y, 0), (g * .24, y * .9, .12), .022, dk(2)) for g in (-1, 1) for y in (-.15, .15)]
        with c.at((0, .0, .60)): RECORDS.pieces['turntable'][0](c)
    at('coats', CAFE.pieces['coats'][0], 1.9, 2300, fit(3.45), 2.3, 0, -90)
    @piece('catbed', 1.3, 1700, (fit(-3.2), .72, FL, 30))
    def _(c):
        c.torus((0, 0, .075), .27, .075, cloth, k=.02); c.ball((0, 0, .03), (.27, .27, .035), CREAM, .01)
        with c.at((0, 0, .055)): LIB.cat(c)
if KIND != 'reading':
    @glows('HomeFire', 0xFF7A20, 2.4, 1.2, 120, (0, 3.28, FL, 0))
    def _(c): [c.box((x, -.203, .30), (.055, .012, .17), 0, .005) for x in (-.105, -.035, .035, .105)]

# ---------------------------------------------------------------- new: whose room it is, on the back wall between the stove and the inner door
def pegs(c, n=3, L=.62): c.box((0, -.015, 1.55), (L, .035, .09), oak(0), .014); [c.rod((x, -.02, 1.59), (x, -.085, 1.61), .013, dk(1)) for x in np.linspace(-L / 2 + .09, L / 2 - .09, n)]
def hung(c, x, w, z0, col, tr=CREAM): c.P(lambda X, y, z: smax(np.hypot((X - x) / (w * (.55 + .45 * ss(1.60 - z, 0, .35))), (y + .075) / .05) * .05 - .05, np.maximum(z0 - z, z - 1.60), .02) + .004 * np.sin(X * 60), lambda X, y, z: mix(paint(len(X), col), tr, ((z < z0 + .10) & (z > z0 + .05)).astype(float)), (x - w - .02, x + w + .02, -.15, .0, z0 - .01, 1.62), .01)
def own(c):
    if KEY == 'house01': pegs(c); hung(c, -.16, .17, .92, 0xE8692A, 0xF2EFC8); c.lathe([(0, 1.26), (.06, 1.26), (.055, 1.30), (.05, 1.42), (.02, 1.46), (0, 1.46)], 0xC23A2E, (.19, -.085, 0), .006); c.line([(.13, -.085, 1.30), (.14, -.085, 1.52), (.19, -.085, 1.58), (.24, -.085, 1.52), (.25, -.085, 1.30)], .007, IRON)   # Bram's road jacket and lantern
    elif KEY == 'house02': pegs(c); hung(c, -.15, .16, .95, 0x4F7A5A); c.lathe([(0, 1.36), (.10, 1.36), (.085, 1.42), (0, 1.47)], 0xE0A83E, (.19, -.09, .10), .012); crate(c, .42, .34, .24); [c.ball((-.12 + .08 * (i % 4), -.08 + .10 * (i // 4), .24), .052, (0xB8352A, 0x9AA83E)[i % 2]) for i in range(8)]   # the grocer's apron, apples
    elif KEY == 'house03':   # the postmistress's letters
        c.box((0, -.02, 1.20), (.56, .035, .46), oak(0), .012); [c.box((0, -.065, z), (.54, .012, .10), dk(0), .006) for z in (1.24, 1.38, 1.52)]; [c.box((-.18 + .12 * i, -.045, z + .02), (.10, .010, .125), (CREAM, 0xD8E2EA, 0xE8C8B8)[(i + k) % 3], .004) for k, z in enumerate((1.24, 1.38, 1.52)) for i in range(4) if (i * 3 + k) % 4]
    elif KEY == 'house04':   # Gus's birdhouses
        c.box((0, -.08, 1.28), (.60, .16, .03), oak(0), .010)
        for x, q in ((-.16, 0x4F7F8C), (.15, 0xC9A23A)): c.box((x, -.08, 1.31), (.16, .12, .17), q, .012); c.slab([(x - .11, 1.47), (x + .11, 1.47), (x, 1.58)], .15, 0xA8402E, (0, -.08, 0), .010); c.ball((x, -.143, 1.41), (.026, .012, .026), INK)
    elif KEY == 'house06':   # Rosie's rolling pin and copper pans
        pegs(c, 4); [(c.P(lambda x, y, z, q=q, r=r: smax(np.hypot(x - q, z - 1.36) - r, np.abs(y + .06) - .028, .012), wood(0xC87A46, 0x96522A, 14, .5), (q - r - .01, q + r + .01, -.10, -.02, 1.36 - r - .01, 1.36 + r + .01), .006), c.rod((q, -.06, 1.36 + r), (q, -.07, 1.62), .013, IRON)) for q, r in ((-.21, .085), (-.05, .105))]; c.rod((.12, -.07, 1.20), (.12, -.07, 1.46), .034, oak(2)); c.rod((.12, -.07, 1.13), (.12, -.07, 1.58), .013, dk(2))
    elif KEY == 'house08':   # the miller's wheat sheaf, a sack of flour
        for i in range(13): a = (i - 6) * .055; c.line([(a * .35, -.05, 1.20), (0, -.055, 1.42), (a * .75, -.055, 1.68)], .008, 0xD0A24A, n=4); c.ball((a * .80, -.055, 1.70 - abs(a) * .2), (.016, .014, .045), 0xE2BC66)
        c.torus((0, -.055, 1.42), .035, .016, 0xA8382E); c.box((-.05, -.17, 0), (.30, .20, .36), wood(0xE4D8BC, 0xC4B38E, 11, .5), .08, .01); c.torus((-.05, -.17, .37), .045, .016, 0x8A5A32); c.ball((-.05, -.17, .42), (.07, .055, .04), 0xE4D8BC)
    elif KEY == 'house09':   # the garage's: a hubcap and a number plate
        c.P(lambda x, y, z: smax(np.hypot(x + .08, z - 1.62) - .17, np.abs(y + .025) - .02 - .012 * np.cos(np.hypot(x + .08, z - 1.62) * 38), .008), wood(CHROME, 0x9AA4AA, 9, .5), (-.27, .11, -.07, .01, 1.43, 1.81), .003); c.ball((-.08, -.055, 1.62), .035, 0xB8322A); c.box((.02, -.02, 1.20), (.46, .022, .17), 0x2F5A86, .012); c.text('MAPLE 2', (.02, -.034, 1.285), .065, CREAM, .020)
    elif KEY == 'house12':   # Hazel's scarf on the pegs, her basket of yarn
        pegs(c); hung(c, -.15, .075, .98, 0xC2453A, 0xF2EAD8); hung(c, .16, .07, 1.12, 0x4F7FA8, 0xF2EAD8); c.lathe([(0, 0), (.17, 0), (.22, .20), (.20, .20), (.15, .03), (0, .03)], lambda x, y, z: mix(paint(len(x), 0xB98A52), 0x84592E, .7 * ss(np.sin(z * 190), 0, .6)), (0, -.20, 0), .008)
        [c.ball((x, y - .20, z), .082, lambda X, Y, Z, q=q: mix(paint(len(X), q), 0xF2EAD8, .35 * ss(np.sin((X + Y * 1.4 - Z) * 150), .2, .9))) for x, y, z, q in ((-.08, -.03, .20, 0xC2453A), (.08, -.02, .20, 0x4F7FA8), (0, .08, .21, 0xE0A83E), (0, 0, .30, 0x6E9A62))]
    elif KEY == 'house14': hungboard_at(c, 1.45)   # the teacher's slate
    else:   # Elias's best trout
        c.P(lambda x, y, z: smax(np.hypot(x / .31, (z - 1.52) / .17) * .17 - .17, np.abs(y + .015) - .018, .01), oak(0), (-.33, .33, -.05, .01, 1.33, 1.71), .006); c.ball((-.02, -.055, 1.53), (.19, .035, .062), lambda x, y, z: mix(mix(paint(len(x), 0x6E8A78), 0xD8C49A, ss(1.52 - z, 0, .03)), 0xC2705A, .7 * (np.abs(z - 1.53) < .010)), .01); c.slab([(.15, 1.53), (.25, 1.60), (.23, 1.53), (.25, 1.46)], .022, 0x5E7A6A, (0, -.055, 0), .006); c.slab([(-.04, 1.58), (.06, 1.58), (.03, 1.63)], .018, 0x5E7A6A, (0, -.055, 0), .006); c.ball((-.155, -.085, 1.545), .009, INK)
def hungboard_at(c, z):
    with c.at((0, 0, z)): hungboard(c, .58, .42, [('A B C', 0, .08, .11, 0xF2EEE2), ('1 + 2 = 3', 0, -.08, .075, 0xF0D890)])
piece('own', 1.9, 3000, ((AX - .57 + .30) / 2, back, FL, 0), **wallhide)(own)

VIEWS = {'in': ((0, .3, 1.75), (0, 3.6, 1.15)), 'left': ((.9, .7, 1.7), (-3.2, 2.6, .9)), 'right': ((-.9, .7, 1.7), (3.2, 2.6, .9)), 'street': ((.6, -2.6, 1.6), (-.3, 3, 1.2)), 'front': ((0, 3.3, 1.7), (0, 0, 1.3))}
if __name__ == '__main__': SHOP.build('clay_%s_in' % KEY, views=VIEWS, movers={'inner': 'HomeInnerClay', **{'curtain%d' % i: 'Curtain%d' % i for i in range(4)}}, size=2048)
