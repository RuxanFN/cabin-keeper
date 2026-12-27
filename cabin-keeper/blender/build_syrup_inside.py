"""
Inside Birch Hill Syrup, in clay: the evaporator (a firebox with a long steaming pan on it, sap going in pale at the back and coming out amber at the front) under
its tin hood, the sap tanks, the firewood, the bottling bench, shelves of syrup behind a small counter, and a barrel with pancakes to try it on.
Measurements: build_syrup.py. syrup_mill.gd hangs the lights and the steam and stands the people there.
    blender -b --factory-startup --python build_syrup_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_syrup import *

SHOP = Shop('SyrupIn'); piece, glows = SHOP.piece, SHOP.glows; FL, CH = E.FL, E.CH
R = Room(SHOP, X - T, T, D - T, FL, CH, [(a, b, z0 - (.3 if z0 <= FL else 0), z1) for a, b, z0, z1 in (*E.panes, E.door)], SIDE); IX, Y1 = R.IX, R.Y1
oak_ = lambda ax=0: grain(0x9A6C42, 0x6A4526, ax, 40, .5); pine = grain(0xC08E5A, 0x8E6236, 0, 40, .45); tin = shade(0xAEB6BA, 0x868F96, 7, .5); copper = shade(0xC4713C, 0x8E4522, 9, .5)
SY = (0xE9B04A, 0xD98A2C, 0xB4581C, 0x74300F)   # the four grades, gold to dark
# ---------------------------------------------------------------- the room
R.planks((0xA87850, 0x98683F, 0xB4855A), 0x6E4A2C); j = lambda u: np.abs(u / .24 % 1 - .5) * .24
R.skin('walls', FL, CH, lambda u, z: .034 - .018 * (1 - ss(.12 - j(u), .002, .016)), rows(lambda u, z: mix(mix(paint(len(u), 0xC4935C), 0x9C6C3C, .55 * hash2(np.floor(u / .24), 3)), 0x7A5230, .8 * (1 - ss(.12 - j(u), .002, .012))), 0, .24, True), 15000)
R.rails((FL + .08, .08, .056, cream), (CH - .08, .07, .080, cream)); R.casings(cream, t=.11); R.ceiling(0xB98A58, 0x94683E); R.beams((1.25, 2.55, 6.35))
# ---------------------------------------------------------------- the evaporator
EX, EY, EW, EL = -1.55, 4.40, 1.20, 3.30; PAN = .98   # its middle, width, length; the pan's rim over the floor
@piece('arch', 3.8, 7600, (EX, EY, FL, 0), vox=.0025, block=False)
def _(c):   # iron on brick feet, its fire doors to the front (-Y)
    iron_ = shade(0x4A4C50, 0x303236, 8, .5); w, l = EW - .08, EL - .08
    bricks(c, (0, 0, 0), (w + .06, l + .04, .27), (0xA65A3E, 0x8E4932, 0xB56B4A, 0x7E4030), 0x9A8E80, .22, .09); c.box((0, 0, .25), (w, l, .53), iron_, .03); c.box((0, 0, .74), (w + .06, l + .06, .05), iron_, .015)
    for y in np.linspace(-l / 2 + .12, l / 2 - .12, 6):
        for g in (-1, 1): c.box((g * w / 2, y, .27), (.035, .07, .48), iron_, .012); [c.ball((g * (w / 2 + .018), y, z), .013, 0x6A6D72) for z in (.34, .66)]
    c.box((0, -l / 2, .29), (.96, .06, .43), 0x3A3C40, .02)
    for g in (-1, 1):   # two doors, a row of draught slots in each
        c.box((g * .235, -l / 2 - .035, .315), (.445, .045, .375), iron_, .022)
        for k in range(4): c.box((g * .235 + (k - 1.5) * .085, -l / 2 - .062, .36), (.030, .02, .11), 0x1A1410, .008)
        c.rod((g * .05, -l / 2 - .06, .55), (g * .05, -l / 2 - .11, .55), .012, BRASS); c.rod((g * .05, -l / 2 - .11, .47), (g * .05, -l / 2 - .11, .58), .014, BRASS); [c.box((g * .44, -l / 2 - .055, z), (.09, .04, .035), 0x6A6D72, .01) for z in (.36, .60)]
    leafmark(c, (0, -l / 2 - .062, .765), .13, 0xC99A48, .02)
@piece('pan', 3.8, 6800, (EX, EY, FL + .78, 0), vox=.0024)
def _(c):   # tin outside, partitions across it, the syrup turning from sap to amber on its way to the front
    w, l, h = EW, EL, PAN - .78; box_ = lambda x, y, m: np.maximum(np.abs(x) - w / 2 + m, np.abs(y) - l / 2 + m)
    c.P(lambda x, y, z: smax(np.maximum(box_(x, y, 0), np.abs(z - h / 2) - h / 2), -np.maximum(box_(x, y, .028), .02 - z), .004), tin, (-w / 2, w / 2, -l / 2, l / 2, 0, h), .003)
    def brew(x, y, z): k = np.clip((l / 2 - y) / l, 0, 1); q = mix(mix(paint(len(x), 0xE8DDB8), 0xE0A23C, ss(k, .15, .60)), 0xA8501A, ss(k, .62, .97)); return mix(q, 0xFFF0CE, .75 * ss(noise(x, y, z * 0, 17) + .5 * noise(x, y, z * 0, 33), .34, .75))
    c.P(lambda x, y, z: np.maximum(box_(x, y, .02), np.abs(z - .11) - .02 - .010 * ss(noise(x, y, z * 0, 17) + .5 * noise(x, y, z * 0, 33), .2, .8)), brew, (-w / 2, w / 2, -l / 2, l / 2, .06, .16), .004)
    for y, g in ((-.95, 1), (-.35, -1), (.45, 1)): c.box((g * -.09, y, .02), (w - .22, .022, h - .03), tin, .006)
    for g in (-1, 1): c.rod((g * w / 2, -l / 2, h), (g * w / 2, l / 2, h), .020, tin); c.rod((-w / 2, g * l / 2, h), (w / 2, g * l / 2, h), .020, tin)
    c.rod((-.36, -l / 2, .055), (-.36, -l / 2 - .13, .055), .024, BRASS); c.rod((-.36, -l / 2 - .12, .055), (-.36, -l / 2 - .12, -.02), .018, BRASS); c.rod((-.36, -l / 2 - .07, .06), (-.36, -l / 2 - .07, .13), .010, BRASS); c.rod((-.41, -l / 2 - .07, .13), (-.31, -l / 2 - .07, .13), .012, LEAFRED)   # the draw-off tap
    c.cyl_y((.30, -l / 2 - .012, .10), .075, .03, CREAM) if hasattr(c, 'cyl_y') else c.ball((.30, -l / 2 - .012, .10), (.075, .02, .075), CREAM); c.torus((.30, -l / 2 - .03, .10), .075, .012, BRASS, axis=1); c.rod((.30, -l / 2 - .034, .10), (.335, -l / 2 - .034, .145), .006, LEAFRED)   # its thermometer
@piece('skimmer', 1.6, 1000, (EX + .10, EY - .62, FL + PAN - .02, 0))
def _(c): c.rod((-.78, -.02, .06), (-.18, .02, .03), .014, oak_(0)); c.P(lambda x, y, z: smax(np.hypot(x + .08, y - .02) - .115, np.abs(z - .025 - .5 * np.maximum(np.hypot(x + .08, y - .02) - .07, 0)) - .008, .004), tin, (-.21, .05, -.11, .15, 0, .07), .003)
HZ = 2.02
@piece('hood', 3.6, 3400, (EX, EY + .15, 0, 0), vox=.0026)
def _(c):   # tin, flaring down over the pan, its duct going up to the vent on the ridge
    w, l = EW + .34, 2.75; e = lambda z: ss(z, HZ + .16, HZ + .72)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(np.maximum(np.abs(x) - (w / 2 - e(z) * .30), np.abs(y) - (l / 2 - e(z) * .55))) - .022, np.maximum(HZ - z, z - CH - .02)), 0 * x - 9, .001), tin, (-w / 2 - .03, w / 2 + .03, -l / 2 - .03, l / 2 + .03, HZ, CH + .02), .004)
    for z, m in ((HZ + .02, 0), (HZ + .74, 1)): x, y = w / 2 - m * .30, l / 2 - m * .55; [c.rod((g * x, -y, z), (g * x, y, z), .024, copper) for g in (-1, 1)]; [c.rod((-x, g * y, z), (x, g * y, z), .024, copper) for g in (-1, 1)]
    [c.rod((g * (w / 2 - .08), y, HZ + .1), (g * (w / 2 - .08), y, CH), .012, IRON) for g in (-1, 1) for y in (-l / 2 + .1, l / 2 - .1)]
@piece('flue', 3, 1500, (EX, D - .95, FL, 0))
def _(c): s = shade(0x55585C, 0x3A3C40, 8, .5); c.box((0, -.20, .30), (.50, .46, .42), s, .04); c.cyl((0, 0, .60), .165, CH - FL - .58, s, .01); [c.torus((0, 0, z), .170, .016, 0x6E7276) for z in (.78, 1.55, 2.30)]; c.torus((0, 0, CH - FL - .03), .22, .035, tin); c.rod((.17, 0, 1.2), (.27, 0, 1.2), .012, BRASS)
glows('SyrupFire', 0xFF8A30, 3.2, 1.4, 260, (EX, EY - EL / 2 + .04 - .068, FL + .36, 0))(lambda c: [c.box((g * .235 + (k - 1.5) * .085, 0, .012), (.026, .02, .088), 0, .006) for g in (-1, 1) for k in range(4)])
# ---------------------------------------------------------------- sap tanks, the pipe, the firewood
TANKS = ((-3.42, 6.52, .56, 1.34), (-3.52, 3.70, .42, 1.02))
for i, (tx, ty, r, h) in enumerate(TANKS):
    @piece('tank%d' % i, 2.8, 5200, (tx, ty, FL, 0), vox=.0026)
    def _(c, r=r, h=h):
        for a in range(4): t = a * pi / 2 + pi / 4; c.box((r * .72 * math.cos(t), r * .72 * math.sin(t), 0), (.12, .12, .42), oak_(2), .02)
        c.box((0, 0, .36), (r * 1.62, r * 1.62, .08), oak_(0), .02); z0 = .44; c.lathe([(0, z0), (r * .93, z0), (r, z0 + h), (r - .06, z0 + h), (r - .07, z0 + h - .14), (0, z0 + h - .14)], oak_(2), r=.010, ribs=int(r * 46), rib=.012)
        for k in (.10, .48, .86): c.torus((0, 0, z0 + h * k), r * (.94 + .07 * k) + .006, .020, IRON, flat=1.6)
        c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - r + .07, np.abs(z - z0 - h + .13) - .012), lambda x, y, z: mix(paint(len(x), 0xDCE6DC), 0xF6F8F0, .5 * ss(noise(x, y, z, 9), 0, 1)), (-r, r, -r, r, z0 + h - .15, z0 + h - .11), .003)
        c.rod((0, -r * .90, z0 + .14), (0, -r - .12, z0 + .14), .026, BRASS); c.rod((0, -r - .10, z0 + .14), (0, -r - .10, z0 + .06), .020, BRASS); c.box((0, -r - .015, z0 + h * .60), (.30, .03, .16), CREAM, .01); c.text('SAP', (0, -r - .032, z0 + h * .60 + .08), .085, 0x4A2C22, .006)
@piece('pipe', 4, 900, (0, 0, FL, 0))
def _(c): c.line([(-2.86, 6.52, .62), (-2.50, 6.52, .62), (-2.34, 6.44, .66), (-2.30, 6.10, 1.06), (-1.95, 5.96, 1.12), (-1.85, 5.92, .98)], .030, copper, n=8); c.torus((-2.52, 6.52, .62), .045, .014, BRASS, axis=0); c.rod((-2.52, 6.52, .62), (-2.52, 6.52, .74), .010, BRASS); c.torus((-2.52, 6.52, .74), .040, .010, LEAFRED)
RK = (-IX + .30, 1.95)
@piece('rack', 2.8, 7200, (*RK, FL, 90), vox=.0026)
def _(c):   # split maple by the fire: an iron cradle
    rng = np.random.default_rng(7)
    for g in (-1, 1): c.box((g * .78, 0, 0), (.045, .46, .05), IRON, .012); [c.box((g * .78, y, 0), (.045, .045, .88), IRON, .012) for y in (-.20, .20)]
    [c.box((0, y, .05), (1.6, .045, .04), IRON, .01) for y in (-.16, .16)]
    for r in range(4):
        for i in range(8 - r % 2): x = -.68 + i * .193 + .097 * (r % 2); s = rng.uniform(.88, 1.12); c.rod((x, -.24 - rng.uniform(0, .03), .185 + r * .170), (x, .22, .185 + r * .170), .093 + rng.uniform(-.012, .004), bark_ends(tone(0x7A5A42, s), 0x4A3426, tone(0xDDB27A, s), 1, -.235), k=.004)
@piece('poker', 1.7, 900, (EX - EW / 2 - .22, EY - EL / 2 - .02, FL, 0))
def _(c): c.cyl((0, 0, 0), .13, .03, IRON); c.rod((0, 0, .02), (0, 0, .78), .014, IRON); c.torus((0, 0, .70), .075, .010, IRON); c.rod((.075, 0, .08), (.075, 0, .84), .011, 0x6A6D72); c.torus((.075, 0, .86), .025, .008, BRASS, axis=1); c.rod((-.07, 0, .20), (-.07, 0, .84), .011, 0x6A6D72); c.box((-.07, 0, .08), (.12, .02, .16), 0x6A6D72, .008)
# ---------------------------------------------------------------- bottles: four shades, a jug and a tin
def flask(c, q):   # a leaf-shouldered glass flask with a loop at its neck
    c.P(lambda x, y, z: smax(np.hypot(x, z - .062) - .062, np.abs(y) - .024, .012), lambda x, y, z: mix(paint(len(x), q), 0xFFF0C8, .32 * bump(x + .028, 0, .012) * (z > .03)), (-.066, .066, -.028, .028, 0, .13), .008); c.box((0, 0, 0), (.07, .046, .02), q, .006); c.cyl((0, 0, .118), .017, .040, q, .003); c.cyl((0, 0, .154), .021, .022, LEAFRED, .004); c.torus((.030, 0, .138), .016, .0055, q, axis=1); leafmark(c, (0, -.024, .062), .056, CREAM, .008)
def jug(c, q=0xE9E0CA): c.lathe([(0, 0), (.060, 0), (.066, .02), (.066, .10), (.030, .148), (.022, .175), (0, .175)], wood(q, tone(q, .85), 16, .5), r=.005); c.torus((.040, 0, .148), .022, .008, q, axis=1); c.cyl((0, 0, .172), .018, .022, 0x9A6C42, .003); c.box((0, -.064, .035), (.078, .012, .062), AMBER, .004); leafmark(c, (0, -.071, .066), .046, CREAM, .006)
def tincan(c, q=LEAFRED): c.box((0, 0, 0), (.115, .075, .165), wood(q, tone(q, .75), 14, .4), .010); c.box((0, -.036, .040), (.090, .008, .085), CREAM, .003); leafmark(c, (0, -.042, .082), .062, LEAFRED, .006); c.cyl((-.028, 0, .163), .016, .020, tin, .003); c.line([(-.005, 0, .163), (.012, 0, .192), (.036, 0, .192), (.050, 0, .163)], .006, tin)
STAND = {}; rng = np.random.default_rng(11)
def set_(n, *p): STAND.setdefault(n, []).append(p)
SHX, SH0, SH1 = IX - .19, 2.85, 5.75; ZS = (.42, .86, 1.30, 1.74)
piece('shelves', 3.4, 4200, (SHX, (SH0 + SH1) / 2, FL, -90))(lambda c: (shelves(c, SH1 - SH0, .32, ZS, 2.16, 4, 0x9A6C42, 0x6A4526), c.box((0, 0, 0), (SH1 - SH0 - .06, .30, .16), oak_(0), .012)))
for k, z in enumerate(ZS):
    y, i = SH0 + .12, 0
    while y < SH1 - .10:
        post = any(abs(y - p) < .085 for p in np.linspace(SH0 + .025, SH1 - .025, 4)[1:-1])
        if not post: n = ('can', 'jug', 'fl%d' % (3 - min(3, int((y - SH0) / (SH1 - SH0) * 4))), 'fl%d' % min(3, int((y - SH0) / (SH1 - SH0) * 4)))[k]; set_(n, SHX - .05, y, FL + z + .001, -90 + rng.uniform(-7, 7), (1.22, 1.22, 1.3, 1.3)[k])
        y += (.185, .195, .185, .185)[k]; i += 1
# ---------------------------------------------------------------- the counter
CX, CY, CT_ = 2.12, 3.70, 1.02
@piece('counter', 2.6, 5200, (CX, CY, FL, -90), vox=.0026)
def _(c): counter(c, 2.1, .60, CT_, LEAFRED, tone(LEAFRED, .7), oak_(0), 4); leafmark(c, (0, -.335, .52), .30, 0xE8B45A, .03)
again(SHOP, DINER, 'register', 1.7, 2200, (CX + .04, CY - .66, FL + CT_, 90, .92))
@piece('tray', 1.2, 1500, (CX - .06, CY + .10, FL + CT_, -90))
def _(c):   # maple sugar leaves, to try
    c.box((0, 0, 0), (.40, .26, .018), oak_(0), .006); [c.box((0, g * .125, .01), (.40, .016, .026), oak_(0), .004) for g in (-1, 1)]
    for i in range(12):
        with c.at((-.145 + (i % 4) * .097, -.075 + (i // 4) * .075, .020), ax=-90, az=0): leafmark(c, (0, -.008, 0), .072, (0xD9A35E, 0xC98A44, 0xE6BA7A)[i % 3], .016)
piece('card', 1, 700, (CX - .16, CY + .10, FL + CT_, -90))(lambda c: label(c.at((0, 0, .075)).__enter__(), .24, .11, CREAM, [('TRY ONE', 0, 0, .044, LEAFRED)], None, .012, .006))
for n, y, a, s in (('fl0', .46, 6, 1.5), ('fl1', .62, -4, 1.5), ('fl2', .78, 8, 1.5), ('fl3', .93, -6, 1.5), ('jug', -.32, 4, 1.4)): set_(n, CX + .02, CY + y, FL + CT_ + .001, -90 + a, s)
# ---------------------------------------------------------------- the bottling bench on the back wall
BX, BY, BT = 1.55, Y1 - .36, .92
@piece('bench', 3.6, 3600, (BX, BY, FL, 0), vox=.0026)
def _(c):
    c.box((0, 0, BT - .07), (3.0, .66, .07), oak_(0), .02); c.box((0, .30, BT - .01), (3.0, .04, .16), oak_(0), .012); c.box((0, .02, .22), (2.8, .52, .04), oak_(0), .012)
    for x in (-1.40, 0, 1.40): [c.box((x, y, 0), (.10, .10, BT - .06), oak_(2), .02) for y in (-.26, .26)]
@piece('canner', 1.8, 3400, (BX - .82, BY + .02, FL + BT, 0))
def _(c):   # a copper can on three legs, a tap low on its front, a thermometer, its lid
    for a in (.5, 2.6, 4.7): c.rod((.17 * math.cos(a), .17 * math.sin(a), 0), (.17 * math.cos(a), .17 * math.sin(a), .20), .017, IRON)
    c.lathe([(0, .18), (.205, .18), (.215, .20), (.215, .56), (.20, .58), (0, .58)], copper, r=.008); [c.torus((0, 0, z), .217, .010, BRASS) for z in (.23, .53)]; c.lathe([(0, .58), (.21, .58), (.10, .66), (0, .665)], copper, r=.008); c.ball((0, 0, .69), .028, oak_(2))
    c.rod((0, -.20, .25), (0, -.30, .25), .020, BRASS); c.rod((0, -.29, .25), (0, -.29, .195), .015, BRASS); c.rod((0, -.25, .25), (0, -.25, .32), .009, BRASS); c.rod((-.04, -.25, .32), (.04, -.25, .32), .011, LEAFRED); c.torus((.10, -.193, .42), .040, .009, BRASS, axis=1); c.ball((.10, -.190, .42), (.036, .012, .036), CREAM)
@piece('funnels', 1.3, 1400, (BX - .22, BY + .14, FL + BT, 0))
def _(c): c.lathe([(0, 0), (.09, 0), (.02, .13), (.018, .22), (0, .22)], tin, (0, 0, 0), .004); c.lathe([(0, 0), (.065, 0), (.015, .10), (.013, .17), (0, .17)], copper, (.19, .02, 0), .004); c.cup((.36, 0, 0), .05, .12, 0x7FA0A8, .008); [c.rod((.36, 0, .03), (.36 + .05 * math.cos(a), .05 * math.sin(a), .24), .008, oak_(2)) for a in (.4, 1.9, 3.4)]
piece('labels', 1.1, 700, (BX + .12, BY - .14, FL + BT, -8))(lambda c: [c.box((.004 * (k % 3), .003 * (k % 2), k * .010), (.20, .15, .010), (CREAM, 0xE9DEC2)[k % 2], .002) for k in range(5)] + [c.flat([(x * .09, y * .09) for x, y in LEAF], .003, LEAFRED, (0, 0, .050), .001)])
for i in range(6): set_('glassy', BX - .52 + .125 * i, BY - .20 + .02 * (i % 2), FL + BT + .001, rng.uniform(-8, 8), 1.2) if i < 4 else None
for i in range(8): set_('fl%d' % (i % 4 if i < 4 else 1), BX + .52 + (i % 4) * .19, BY - .13 + (i // 4) * .20, FL + BT + .001, rng.uniform(-6, 6), 1.25)
piece('crate', 1.5, 1500, (BX - .78, BY + .02, FL + .262, 0), (BX + .62, BY + .02, FL + .262, 0), (-2.55, .62, FL, 4, 1.15), (-1.85, .60, FL, -6, 1.15), (-2.22, .62, FL + .36, 2, 1.15))(lambda c: crate(c, .56, .40, .30))
for cx, cy, cz, k in ((BX - .78, BY + .02, FL + .295, 1), (BX + .62, BY + .02, FL + .295, 1), (-2.22, .62, FL + .398, 1.15)):
    for i in range(8): set_(('jug', 'can')[int(cx > 0)], cx + (-.19 + (i % 4) * .127) * k, cy + (-.09 + (i // 4) * .18) * k, cz, rng.uniform(-6, 6), .98 * k)
for i, q in enumerate(SY): piece('fl%d' % i, .9, 420, *STAND.get('fl%d' % i, []), vox=.0022)(lambda c, q=q: flask(c, q))
piece('jug', .9, 420, *STAND['jug'], vox=.0022)(jug); piece('can', .9, 400, *STAND['can'], vox=.0022)(tincan); piece('glassy', .9, 400, *STAND['glassy'], vox=.0022)(lambda c: flask(c, 0xCFE0E2))
# ---------------------------------------------------------------- the pancake barrel by the front window
QX, QY = 2.75, 1.18
@piece('barrel', 2, 3400, (QX, QY, FL, 0))
def _(c):
    r, h = .34, .78; c.lathe([(0, 0), (r * .82, 0), (r * .97, h * .3), (r, h * .5), (r * .97, h * .7), (r * .82, h), (0, h)], oak_(2), r=.010, ribs=18, rib=.010); [c.torus((0, 0, h * k), r * (1.0 - .62 * (k - .5) ** 2) + .002, .016, IRON, flat=1.7) for k in (.14, .34, .66, .86)]
    c.cyl((0, 0, h), .46, .045, oak_(0), .014); c.P(lambda x, y, z: soft([np.abs(x) - .23, np.abs(y) - .23, np.abs(z - h - .048) - .003], .004), lambda x, y, z: mix(paint(len(x), 0xF1E8D8), LEAFRED, (np.floor(x / .058) + np.floor(y / .058)) % 2), (-.25, .25, -.25, .25, h + .03, h + .06), .002)
@piece('pancakes', 1.2, 2200, (QX, QY, FL + .832, 20))
def _(c):
    c.lathe([(0, 0), (.10, 0), (.165, .022), (.165, .028), (0, .014)], CREAM, r=.003); rg = np.random.default_rng(3)
    for k in range(5): c.cyl((rg.uniform(-.008, .008), rg.uniform(-.008, .008), .018 + k * .020), .112 - k * .002, .021, lambda x, y, z: mix(paint(len(x), 0xE8BE78), 0xB87434, ss(noise(x, y, z, 12) + 1.4 * (np.hypot(x, y) < .095), .5, 1.2)), .009)
    c.P(lambda x, y, z: smin(ell(x, y, z, (0, 0, .121), (.080, .074, .008)), np.minimum.reduce([cap(x, y, z, (.07 * math.cos(a), .07 * math.sin(a), .118), (.121 * math.cos(a), .121 * math.sin(a), .118 - l), .010, .009) for a, l in ((.3, .06), (1.7, .04), (3.0, .075), (4.6, .05))]), .02), 0xB4581C, (-.14, .14, -.14, .14, .03, .135), .003); c.box((.01, 0, .124), (.036, .036, .016), 0xF6DF8A, .006)
set_1 = [(QX + .30, QY + .13, FL + .824, -20, 1.4)]; piece('barjug', .9, 600, *set_1, vox=.0022)(jug)
again(SHOP, DINER, 'stool', 2.2, 900, (QX - .66, QY - .30, FL, 0, .80), (QX + .72, QY + .18, FL, 40, .80))
# ---------------------------------------------------------------- the walls: grades, the clock, old tools, a wreath, the year's first tap
@piece('grades', 2.2, 3400, (1.55, Y1 - .045, FL + 1.92, 0))
def _(c): hungboard(c, 2.3, .74, [('BIRCH HILL SYRUP', 0, .24, .118, CREAM), ('GOLDEN', -.78, -.24, .066, SY[0]), ('AMBER', -.26, -.24, .066, SY[1]), ('DARK', .26, -.24, .066, 0xD87A34), ('VERY DARK', .80, -.24, .066, 0xC86A3A)], 0x34393A); [leafmark(c, (x, -.03, -.03), .25, q, .014) for x, q in zip((-.78, -.26, .26, .80), SY)]
piece('clock', 1.8, 1100, (-.45, Y1 - .035, FL + 2.05, 0))(lambda c: clock(c, .19, 0x9A6C42))
@piece('saw', 2.2, 1800, (-IX + .06, 3.70, FL + 2.16, 90))
def _(c):   # a two-man saw over the small tank
    n = 26; c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - .72, np.abs(y + .02) - .009), np.maximum(z - .075 + .05 * (x / .72) ** 2, -.06 - z + .030 * np.abs(((x * n) % 1) - .5) * 2 + .05 * (x / .72) ** 2)), shade(0x9AA2A8, 0x8A5A3A, 7, .5), (-.73, .73, -.04, .0, -.08, .09), .002)
    for g in (-1, 1): c.rod((g * .74, -.03, -.03), (g * .74, -.03, .20), .022, oak_(2)); c.rod((g * .4, .02, .03), (g * .4, -.05, .03), .010, IRON)
@piece('photo', 1.4, 1500, (IX - .04, .74, FL + 1.55, -90))
def _(c): frame(c, .42, .54, lambda x, y, z: mix(mix(paint(len(x), 0xE6D8B8), 0x8A7350, ss(-z, .02, .06)), 0x5A4430, ((np.abs(x) < .09) & (z < .06) & (z > -.12)).astype(float))); c.slab([(-.12, .05), (.12, .05), (0, .15)], .008, 0x4A3424, (0, -.026, 0), .003)
@piece('wreath', 1.8, 2400, (0, T + .03, FL + 2.52, 180, 1.0))
def _(c): leaf_wreath(c, .17)
@piece('bunting', 5.6, 4200, (0, 2.44, CH - .10, 0), vox=.0022)
def _(c):   # paper maple leaves strung along the beam
    z = lambda x: -.16 * (1 - ((x + 4) % 2 - 1) ** 2) - .02; c.line([(x, 0, z(x)) for x in np.linspace(-3.9, 3.9, 40)], .008, 0x6A4526, n=2)
    for i, x in enumerate(np.linspace(-3.6, 3.6, 19)): leafmark(c, (x, -.005, z(x) - .09), .15, (LEAFRED, AMBER, 0xE3A83A, 0xD9652C)[i % 4], .014)
LAMPS = [(1.15, 2.0, CH, 0), (1.15, 4.75, CH, 0), (-3.05, 4.95, CH, 0)]
piece('lamp', 1.6, 700, *LAMPS)(lambda c: pendant(c, .42, LEAFRED)); glows('SyrupBulb', 0xFFE0A8, 2.4, 1.2, 90, *LAMPS)(lambda c: c.ball((0, 0, -.53), .052, 0))
piece('mat', 1.8, 400, (0, .78, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.15, .72, .018), checks(LEAFRED, 0x7A2620, .16, CREAM, .010), .008))
@piece('buckets', 2, 4200, (-3.35, .72, FL, 0))
def _(c): bucket(c, (0, 0, 0), .16, .28, False); bucket(c, (.02, .01, .075), .16, .28, False); bucket(c, (.015, 0, .15), .16, .28, False); bucket(c, (-.30, .34, 0), .15, .27, False)
piece('sill', 1.4, 500, (-2.95, T + .05, 1.135, 180), (-2.0, T + .05, 1.135, 180), (2.0, T + .05, 1.135, 180))(lambda c: [c.cyl(((i - 1.5) * .10, 0, 0), .030, .11, SY[i], .008) for i in range(4)] + [c.cyl(((i - 1.5) * .10, 0, .108), .018, .02, 0x9A6C42, .003) for i in range(4)])

def solids():
    B = [(EX, EY, FL, EW + .06, EL + .1, 1.15), (EX, D - 1.1, FL, .56, .66, 2.6), *[(x, y, FL, 2 * r, 2 * r, .44 + h) for x, y, r, h in TANKS], (*RK, FL, .52, 1.68, .95), (EX - EW / 2 - .22, EY - EL / 2 - .02, FL, .26, .26, .8), (SHX, (SH0 + SH1) / 2, FL, .36, SH1 - SH0, 2.16),
         (CX, CY, FL, .72, 2.2, CT_), (BX, BY, FL, 3.0, .70, BT + .1), (QX, QY, FL, .84, .84, .86), (QX - .66, QY - .30, FL, .34, .34, .58), (QX + .72, QY + .18, FL, .34, .34, .58), (-2.2, .62, FL, 1.42, .52, .72), (-3.45, .85, FL, .66, .66, .45)]
    return boxes('SyrupInside-colonly', B)
VIEWS = {'in': ((.6, .5, 1.8), (-.9, 5.2, 1.1)), 'right': ((-.3, 1.0, 1.8), (3.2, 4.6, 1.2)), 'pan': ((-.2, 2.3, 1.9), (-1.7, 4.4, 1.0)), 'bench': ((.6, 4.4, 1.75), (1.6, 7.2, 1.2)), 'left': ((-.6, 1.0, 1.75), (-4, 3.6, 1.1)), 'front': ((.7, 5.4, 1.8), (-.4, 0, 1.2)), 'barrel': ((1.3, 2.6, 1.6), (2.9, .9, .9)), 'fire': ((-1.2, 1.6, 1.2), (-1.55, 2.8, .7))}
if __name__ == '__main__': SHOP.build('clay_syrup_in', None, solids, views=VIEWS, size=4096)
