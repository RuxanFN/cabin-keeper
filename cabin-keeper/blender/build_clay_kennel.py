"""
The husky kennel and the dog sled (Kevin, 2027-01-01; docs/superpowers/specs/2027-01-01-husky-kennel-design.md): the kennel by the fair's road, the
parcel rack, the trail board, the marker posts, the bridge over the wild river, the parcel boxes at the far cabins, and the sled.
scripts/kennel.gd sets them down, scripts/dog_sled.gd drives the sled.

  blender.exe -b --factory-startup --python build_clay_kennel.py -- kennel,dogsled [--out <dir>] [--only Ken_house] [--preview <png>]

Fronts look along -Y (the game's +Z); the sled runs along +Y (the game's -Z). The numbers in capitals are the scripts' too.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_cellar import *
SETS.clear(); RES.update(kennel=4096, dogsled=2048)
LOG, LOG_D, PLANK, PLANK_D = 0x7A5237, 0x452B1B, 0xA07A50, 0x66482C
log = lambda axis=0: grain(LOG, LOG_D, axis, 90, .6); plank = lambda axis=0: grain(PLANK, PLANK_D, axis, 90, .55); dark_ = lambda axis=0: grain(0x5A3C28, 0x321F14, axis, 90, .6)
BLUE, BLUE_D = 0x2F5E78, 0x1D3E52; blue = lambda axis=0: grain(BLUE, BLUE_D, axis, 90, .5)
SNOW_ = lumpy(0xF1F5FB, 0xD5E0EE, .35, 9); STEEL_ = lumpy(0x8E9297, 0x5C6066, .5, 60); ROPE_ = lumpy(0xD8C193, 0x9F8556, .6, 140); HIDE = lumpy(0x6B4128, 0x3E2415, .5, 50); STRAW = lumpy(0xDDB861, 0xA67E34, .7, 60)
STONE_ = of(lumpy(0x8C8A88, 0x5E5C5E, .6, 9), 'stone'); CREAM = 0xF4E8CE
BLAZE = [(0xC23F32, 0x8C2820), (0x3F78B5, 0x26517F), (0xE2A32E, 0xA9741A)]   # the three trails
NAMES = ['Aila', 'Bandit', 'Ginger', 'Willow']
DOORS = (-2.95, -1.85, -.75, .35)                  # the dogs' doors, x
WALL = 1.95; RIDGE = 2.95; HW, HD = 3.60, 1.40     # the house: the eaves, the ridge, half its length and depth

def snow(c, at, size, seed=0):   # a soft pad of it on something flat
    x0, y0, z0 = at; c.P(lambda x, y, z: smax(ell(x, y, z, (x0, y0, z0), size) + .006 * noise(x + seed, y, z, 14), -(z - z0), .012), SNOW_, (x0 - size[0], x0 + size[0], y0 - size[1], y0 + size[1], z0 - .01, z0 + size[2]), .004)
def bolt(c, at, axis=1, r=.017): q = [r, r, r]; q[axis] = .010; c.ball(at, q, IRON_)
def blaze(c, at, r, k, th=.03):   # a diamond in a trail's colour, a cream edge round it
    x, y, z = at; d = lambda s: [(0, s * 1.25), (s, 0), (0, -s * 1.25), (-s, 0)]
    c.slab(d(r), th, lumpy(CREAM, 0xD8C8A4, .4, 40), (x, y, z), .006); c.slab(d(r * .74), th, lumpy(*BLAZE[k], .5, 50), (x, y - .008, z), .005)

@prop('kennel', 'Ken_house', .0125)
def house(p):
    R = random_.Random(7); c = p.part('House', 17000)
    for i in range(8):   # stones under it, showing where the ground falls away
        for s in (-1, 1): c.box((-3.15 + i * .9, s * (HD - .06), -.75), (.93, .30, .86 + R.uniform(-.02, .03)), STONE_, .06, .02, .02)
    for s in (-1, 1): c.box((s * (HW - .06), 0, -.75), (.30, 2.5, .86), STONE_, .06, .02, .02)
    hole = lambda x, z: np.minimum.reduce([smax(np.abs(x - d) - .31, np.where(z > .62, np.hypot(x - d, z - .62) - .31, -1), .01) for d in DOORS])
    n = 11; r = (WALL - .05) / n / 2
    for i in range(n):   # its logs: front and back, then the ends, notched over each other
        z = .07 + r + i * 2 * r; f = 1.02 + R.uniform(-.02, .04)
        c.P(lambda x, y, z_, z=z, f=f: smax(smax(np.hypot(y + HD, z_ - z) - r * f, np.abs(x) - HW - .20, .03), -hole(x, z_), .02), log(0), (-HW - .22, HW + .22, -HD - r * 1.1, -HD + r * 1.1, z - r * 1.1, z + r * 1.1), .006)
        c.rod((-HW - .20, HD, z), (HW + .20, HD, z), r * f, log(0), k=.006)
        for s in (-1, 1): c.rod((s * HW, -HD - .20, z + r * .5), (s * HW, HD + .20, z + r * .5), r * f, log(1), k=.006)
    c.box((-1.3, -.95, .05), (4.5, .72, .02), dark_(0), .01)                                 # inside the doors: a dark box with straw in it
    c.box((-1.3, -.62, .05), (4.5, .05, 1.2), 0x2A1C14, .01)
    for d in DOORS:
        for j in range(16): a = R.uniform(-.27, .27); b = R.uniform(-1.35, -.85); t = R.uniform(0, 6.3); c.rod((d + a, b, .10 + R.uniform(0, .05)), (d + a + .13 * math.cos(t), b + .13 * math.sin(t), .11 + R.uniform(0, .07)), .011, STRAW, k=.006)
        c.P(lambda x, y, z, d=d: ell(x, y, z, (d, -1.08, .06), (.30, .30, .075)) - .010 * noise(x, y, z, 30), STRAW, (d - .32, d + .32, -1.40, -.76, .04, .16), .01)
        for s in (-1, 1): c.box((d + s * .36, -HD - r - .012, .08), (.085, .05, .60), blue(2), .012)
        c.P(lambda x, y, z, d=d: smax(smax(np.abs(np.hypot(x - d, z - .64) - .36) - .043, .62 - z, .01), np.abs(y + HD + r + .012) - .025, .008), blue(0), (d - .42, d + .42, -HD - r - .05, -HD - r + .03, .60, 1.06), .004)
    for k, d in enumerate(DOORS):
        c.box((d, -HD - r - .018, 1.16), (.86, .045, .24), lumpy(CREAM, 0xDCC9A0, .4, 20), .012); c.text(NAMES[k], (d, -HD - r - .040, 1.28), .116, 0x7E2A20, th=.02)
        for s in (-1, 1): bolt(c, (d + s * .30, -HD - r - .042, 1.27), 1, .012)
    c.box((-1.3, -HD - .58, -.10), (4.75, .92, .17), dark_(0), .02)                          # the deck they lie on
    for i in range(6): c.box((-1.3 + R.uniform(-.02, .02), -HD - .20 - i * .158, .06), (4.72 + R.uniform(-.03, .03), .146, .045), plank(0), .012, .003, .003)
    for x in (-3.5, -1.3, .9): c.box((x, -HD - .95, -.75), (.15, .15, .72), dark_(2), .02)
    for i in range(5): c.box((1.94 + i * .176, -HD - r - .006, .08), (.168, .05, 1.74), blue(2), .010)            # the tack room's door
    for z in (.38, 1.42): c.box((2.29, -HD - r - .036, z), (.86, .030, .10), blue(0), .010)
    for s in (-1, 1): c.box((2.29 + s * .50, -HD - r - .006, .05), (.10, .07, 1.84), plank(2), .012)
    c.box((2.29, -HD - r - .006, 1.84), (1.14, .07, .11), plank(0), .012); c.ball((2.60, -HD - r - .075, .95), .030, BRASS_); c.box((2.29, -HD - .42, -.10), (1.25, .62, .17), STONE_, .05, .01, .01)
    c.box((1.28, -HD - r - .006, .92), (.70, .07, .66), plank(0), .014); w = p.part('HouseGlow', 60); w.box((1.28, -HD - r - .040, .99), (.56, .02, .52), 0xFFC46A, .004)
    c.box((1.28, -HD - r - .052, .98), (.035, .02, .54), plank(2), .006); c.box((1.28, -HD - r - .052, 1.235), (.57, .02, .035), plank(0), .006); c.box((1.28, -HD - r - .07, .88), (.82, .14, .05), plank(0), .012); snow(c, (1.28, -HD - r - .08, .925), (.36, .07, .05), 3)
    for s in (-1, 1):   # the gable ends, boarded
        c.P(lambda x, y, z, s=s: smax(np.abs(x - s * HW) - .05 - .008 * (np.abs(((y / .19) % 1) - .5) < .44), np.maximum(WALL - .04 - z, z - RIDGE + .02 + np.abs(y) * (RIDGE - WALL) / (HD + .02)), .01), plank(2), (s * HW - .08, s * HW + .08, -HD - .1, HD + .1, WALL - .06, RIDGE), .004)
    sl = (RIDGE - WALL) / (HD + .02); q = math.atan(sl)
    for s in (-1, 1):
        for k in range(9): x = -HW - .30 + k * (2 * HW + .6) / 8; c.rod((x, 0, RIDGE + .03), (x, s * (HD + .46), RIDGE + .03 - sl * (HD + .46)), .050, dark_(1), k=.006)   # rafters
    def deck(x, y, z, t0, t1, ov): h = (z - RIDGE - .07 + np.abs(y) * sl) * math.cos(q); return smax(np.maximum(t0 - h, h - t1), np.maximum(np.abs(x) - HW - ov, np.abs(y) - HD - ov - .06), .03)
    c.P(lambda x, y, z: deck(x, y, z, 0, .06, .40) + .006 * (np.abs(((x / .21) % 1) - .5) > .45), plank(1), (-HW - .5, HW + .5, -HD - .6, HD + .6, WALL - .45, RIDGE + .25), .006)
    c.P(lambda x, y, z: deck(x, y, z, .05, .24 + .05 * np.sin(x * 1.9 + 1) * np.cos(y * 2.1) + .02 * noise(x, y, z, 3), .36 + .03 * np.sin(x * 4) + .03 * np.sin(y * 5)) , SNOW_, (-HW - .6, HW + .6, -HD - .7, HD + .7, WALL - .5, RIDGE + .55), .05)
    for i in range(9): x = -3.5 + i * .86 + R.uniform(-.2, .2); L_ = R.uniform(.12, .30); c.rod((x, -HD - .50, WALL - .22), (x, -HD - .50, WALL - .22 - L_), .020, lumpy(0xD6E8F4, 0xA8C8E0, .4, 30), .004, k=.01)
    c.box((-1.3, -HD - .56, WALL - .02), (2.9, .07, .44), blue(0), .02)                      # the sign, hung at the eaves
    c.box((-1.3, -HD - .535, WALL - .06), (3.02, .05, .52), plank(0), .02); c.text('Husky Kennel', (-1.3, -HD - .595, WALL + .20), .235, CREAM, th=.03)
    for s in (-1, 1): c.rod((-1.3 + s * 1.2, -HD - .52, WALL + .40), (-1.3 + s * 1.2, -HD - .30, WALL + .46), .022, IRON_)
    snow(c, (-1.3, -HD - .55, WALL + .445), (1.48, .07, .06), 5)
    for k, x in enumerate((3.02, 3.22, 3.42)):   # harnesses on their pegs
        c.rod((x, -HD - r + .02, 1.50), (x, -HD - r - .11, 1.53), .016, dark_(1)); h = lumpy(*BLAZE[k], .5, 60); y = -HD - r - .045
        c.line([(x, y - .03, 1.52), (x - .075, y, 1.30), (x - .05, y, 1.02), (x + .02, y - .01, .93), (x + .07, y, 1.06), (x + .07, y, 1.32), (x, y - .03, 1.52)], .016, h, k=.003); c.line([(x - .066, y - .012, 1.20), (x, y - .03, 1.15), (x + .068, y - .012, 1.20)], .015, h, k=.003)
    c.rod((.84, -HD - r, 1.62), (.84, -HD - r - .26, 1.66), .018, IRON_); p.node('LampAt', (.84, -HD - r - .25, 1.45))
    with c.at((.84, -HD - r - .25, 1.34)):
        c.cyl((0, 0, 0), .062, .025, IRON_); c.cyl((0, 0, .19), .068, .020, IRON_, r1=.03); c.torus((0, 0, .255), .030, .007, IRON_, 1)
        for a in range(4): c.rod((.05 * math.cos(a * 1.571 + .785), .05 * math.sin(a * 1.571 + .785), .02), (.05 * math.cos(a * 1.571 + .785), .05 * math.sin(a * 1.571 + .785), .20), .006, IRON_)
    g = p.part('LampGlow', 120); g.ball((.84, -HD - r - .25, 1.44), (.040, .040, .070), 0xFFC46A)

@prop('kennel', 'Ken_rack', .0060)
def rack(p):   # where the parcels wait: a bench under a little roof, three hooks with the trails' colours over them
    c = p.part('Rack', 4200)
    for s in (-1, 1):
        for y in (-.20, .24): c.box((s * .92, y, -.25), (.085, .085, .25 + (1.75 if y > 0 else .78)), log(2), .012)
        c.box((s * .92, .02, .66), (.07, .50, .08), log(1), .012); c.rod((s * .92, .24, 1.62), (s * .92, -.30, 1.86), .032, log(1))
    for i in range(3): c.box((0, -.17 + i * .165, .745), (1.98, .155, .035), plank(0), .010, .002, .002)
    for i in range(2): c.box((0, -.13 + i * .20, .20), (1.86, .18, .030), plank(0), .010, .002, .002)
    c.box((0, .235, 1.34), (1.98, .035, .30), blue(0), .012); c.text('Parcels', (-.02, .216, 1.49), .135, CREAM, th=.02)
    c.P(lambda x, y, z: smax(np.abs(z - 1.90 + .42 * (y + .04)) - .020, np.maximum(np.abs(x) - 1.10, np.abs(y + .04) - .40), .006), plank(1), (-1.12, 1.12, -.46, .38, 1.68, 2.12), .004)
    c.P(lambda x, y, z: smax(np.abs(z - 1.965 + .42 * (y + .04)) - .050 - .012 * np.sin(x * 5), np.maximum(np.abs(x) - 1.07, np.abs(y + .04) - .385), .05), SNOW_, (-1.12, 1.12, -.46, .38, 1.70, 2.24), .02)
    for k, x in enumerate((-.62, 0, .62)): blaze(c, (x, -.262, .690), .060, k, .02)
    c.box((.30, .05, .23), (.44, .32, .30), plank(0), .012); c.line([(.11, -.11, .53), (.30, -.12, .56), (.49, -.11, .53)], .012, ROPE_); c.cyl((-.45, .05, .23), .13, .24, STEEL_, r1=.155)   # a crate and a pail below
    c.P(lambda x, y, z: ell(x, y, z, (-.45, .05, .45), (.135, .135, .06)) - .012 * noise(x, y, z, 50), lumpy(0x8A5A34, 0x5A3820, .7, 70), (-.60, -.30, -.10, .20, .44, .53), .004)
    for k in range(3): p.node('ParcelAt%d' % k, ((-.62, 0, .62)[k], 0, .78))

def parcel(k, size, paper):
    @prop('kennel', 'Ken_parcel%d' % k, .0034)
    def f(p):
        c = p.part('Parcel%d' % k, 1100); w, d, h = size; rib = lumpy(*BLAZE[k], .5, 60)
        c.box((0, 0, 0), size, lumpy(*paper, .4, 26), .012, .002, .002)
        for a, s in ((0, (.034, d + .012, h + .006)), (1, (w + .012, .034, h + .006))): c.box((0, 0, -.001), s, rib, .005)
        for s in (-1, 1): c.P(lambda x, y, z, s=s: np.hypot(np.hypot((x - s * .052) / 1.5, (z - h - .030)) - .024, y / 1.6) - .009, rib, (s * .052 - .06, s * .052 + .06, -.03, .03, h, h + .07), .003)
        c.ball((0, 0, h + .018), (.020, .018, .016), rib); c.box((w * .27, -d * .22, h - .001), (w * .30, d * .28, .005), lumpy(CREAM, 0xD8C8A4, .4, 40), .003)
    return f
parcel(0, (.36, .28, .22), (0xB98A58, 0x8E6236)); parcel(1, (.44, .30, .17), (0xC79C6C, 0x9A7044)); parcel(2, (.32, .30, .30), (0xA97C4E, 0x7C562E))

@prop('kennel', 'Ken_board', .0075)
def board(p):   # the three trails painted on a board under a small roof
    c = p.part('Board', 4200)
    for s in (-1, 1): c.box((s * .88, 0, -.5), (.12, .12, 2.55), log(2), .018, .003, .003)
    for i in range(6): c.box((0, -.02, .78 + i * .172), (1.70, .05, .168), plank(0), .010, .002, .002)
    c.box((0, -.052, .84), (1.52, .022, .92), lumpy(CREAM, 0xE2D2AC, .4, 12), .008)
    f, w = lambda pts: curve([(a, 0, b) for a, b in pts], 6), .013; Y = -.064
    trails = [[(-.62, .96), (-.40, 1.02), (-.18, 1.05), (.00, .96), (.14, .99), (.10, 1.09), (-.06, 1.10), (-.18, 1.05)], [(-.18, 1.05), (-.08, 1.24), (.02, 1.46), (.16, 1.50), (.26, 1.40), (.20, 1.20), (-.06, 1.10)], [(.00, .96), (.22, .90), (.48, .92), (.66, 1.06), (.60, 1.22), (.38, 1.22), (.10, 1.09)]]
    def ink(x, y, z):
        o = np.zeros((len(x), 4))
        def lay(h, a): o[:, :3] = o[:, :3] * (1 - a[:, None]) + rgb(h) * a[:, None]; o[:, 3] = np.maximum(o[:, 3], a)
        rv = curve([(-.30, 0, 1.70), (-.34, 0, 1.40), (-.24, 0, 1.12), (-.28, 0, .84)], 8); e = np.full(len(x), 9.)
        for i in range(len(rv) - 1): e = np.minimum(e, cap(x, np.zeros_like(x), z, rv[i], rv[i + 1], .024, .024))
        lay(0x8FBBD0, 1 - ss(e, -.002, .002))
        for t, (h, _) in zip(trails, BLAZE):
            q = f(t); e = np.full(len(x), 9.)
            for i in range(len(q) - 1): e = np.minimum(e, cap(x, np.zeros_like(x), z, q[i], q[i + 1], .010, .010))
            lay(h, 1 - ss(e, -.0015, .0015))
        for (a, b), h in (((-.66, .99), 0x5A3C28), ((.18, 1.03), BLAZE[0][0]), ((.16, 1.56), BLAZE[1][0]), ((.72, 1.12), BLAZE[2][0])):   # the kennel and the three cabins
            lay(h, 1 - ss(poly2(x, z, [(a - .045, b - .035), (a + .045, b - .035), (a + .045, b + .02), (a, b + .065), (a - .045, b + .02)]), -.002, .002))
        rr = random_.Random(3)
        for _ in range(26):   # pines
            a, b = rr.uniform(-.70, .70), rr.uniform(.90, 1.66)
            if min(np.min(np.hypot(f(t)[:, 0] - a, f(t)[:, 2] - b)) for t in trails) < .07 or min(np.hypot(a - u, b - v) for u, v in ((-.66, .99), (.18, 1.03), (.16, 1.56), (.72, 1.12))) < .12: continue
            lay(0x4E7A5A, 1 - ss(poly2(x, z, [(a - .024, b - .03), (a + .024, b - .03), (a, b + .045)]), -.002, .002))
        return o
    c.ink(ink, (-.75, .75, Y - .004, Y + .02, .85, 1.75), np.array([0, -1., 0]))
    c.box((0, -.03, 1.80), (1.70, .05, .19), blue(0), .012); c.text('Sled Trails', (0, -.056, 1.895), .115, CREAM, th=.02)
    for s in (-1, 1): c.P(lambda x, y, z, s=s: smax(np.abs(z - 2.20 + .55 * np.abs(y)) - .018, np.maximum(np.abs(x) - 1.06, np.abs(y) - .30), .006), plank(0), (-1.08, 1.08, -.32, .32, 1.98, 2.24), .004)
    c.P(lambda x, y, z: smax(np.abs(z - 2.275 + .50 * np.abs(y)) - .055 - .012 * np.sin(x * 6), np.maximum(np.abs(x) - 1.03, np.abs(y) - .29), .05), SNOW_, (-1.08, 1.08, -.32, .32, 2.02, 2.38), .02)

def post(k):
    @prop('kennel', 'Ken_post%d' % k, .0050)
    def f(p):
        c = p.part('Post%d' % k, 620); c.rod((0, 0, -.45), (.012 * (k - 1), 0, 1.42), .050, log(2), .043, k=.006); c.rod((0, 0, 1.18), (0, 0, 1.25), .056, ROPE_)
        blaze(c, (0, -.055, 1.02), .105, k, .026); snow(c, (.012 * (k - 1), 0, 1.445), (.075, .075, .060), k)
    return f
for k_ in range(3): post(k_)

@prop('kennel', 'Ken_box', .0055)
def parcelbox(p):   # at each far cabin: a chest on legs, its lid hinged behind
    c = p.part('Box', 2200)
    for sx in (-1, 1):
        for sy in (-1, 1): c.box((sx * .40, sy * .22, -.30), (.085, .085, .78), log(2), .012)
    for s in (-1, 1):
        for i in range(3): c.box((0, s * .27, .44 + i * .142), (.98, .035, .138), blue(0), .010, .002, .002); c.box((s * .475, 0, .44 + i * .142), (.035, .53, .138), blue(1), .010, .002, .002)
    c.box((0, 0, .44), (.94, .52, .035), plank(0), .01); c.text('Parcels', (0, -.290, .655), .120, CREAM, th=.02)
    l = p.part('Lid', 900, pivot=('LidPivot', (0, .29, .875))); l.box((0, 0, .870), (1.06, .64, .045), plank(0), .014); snow(l, (.05, .02, .912), (.47, .28, .085), 2); l.ball((0, -.325, .88), (.05, .018, .018), IRON_)
    p.node('InAt', (0, 0, .49))

@prop('kennel', 'Ken_fence', .0060)
def fence(p):   # three metres of it
    c = p.part('Fence', 900); R = random_.Random(2)
    for x in (-1.5,): c.box((x, 0, -.45), (.13, .13, 1.50), log(2), .024, .003, .003); snow(c, (x, 0, 1.045), (.085, .085, .06), 1)
    for z, r in ((.82, .046), (.46, .044)): c.rod((-1.62, -.03, z + .01), (1.62, .03, z - .01), r, log(0), k=.006)
    for i in range(3): snow(c, (-1.0 + i * .95, 0, .852), (.34, .050, .034), i)

@prop('kennel', 'Ken_bridge', .0150)
def bridge(p):   # over the wild river: 16 m along Y, its deck's top at z 0
    R = random_.Random(5); c = p.part('Bridge', 9000); L_ = 8.0
    for s in (-1, 1):
        c.rod((s * 1.25, -L_, -.30), (s * 1.25, L_, -.30), .21, log(1), k=.01)
        for y in (-4.1, 4.1): c.rod((s * 1.30, y, -.30), (s * 1.55, y, -3.4), .15, dark_(2), k=.01)
        for i in range(7): y = -L_ + .25 + i * (2 * L_ - .5) / 6; c.box((s * 1.86, y, -.55), (.17, .17, 1.62), log(2), .03, .004, .004); snow(c, (s * 1.86, y, 1.065), (.12, .12, .08), i)
        c.rod((s * 1.86, -L_, .93), (s * 1.86, L_, .93), .075, log(1), k=.008); c.rod((s * 1.86, -L_, .48), (s * 1.86, L_, .48), .060, log(1), k=.008)
        for i in range(8): snow(c, (s * 1.86, -7.0 + i * 2.0 + R.uniform(-.2, .2), .985), (.075, R.uniform(.55, .85), .055), i + s)
    for y in (-4.1, 4.1): c.rod((-1.7, y, -.48), (1.7, y, -.48), .14, dark_(0), k=.01); c.rod((-1.4, y, -2.6), (1.4, y, -1.0), .08, dark_(0), k=.01)
    for i in range(54): c.box((R.uniform(-.03, .03), -L_ + .148 + i * .296, -.11), (4.06 + R.uniform(-.06, .06), .284, .10), (plank, dark_, plank, log)[R.randrange(4)](0), .02, .004, .004)

# ================================================================ the sled, standing on its runners (z 0), its middle at y 0
GRIP = (.0, -.62, 1.00)     # the handlebar: behind the basket
STAND = (0, -.98, .085)     # where the boots go on the runners' tails
@prop('dogsled', 'Ken_sled', .0042)
def sled(p):
    c = p.part('Sled', 8200); ash = lambda axis=1: grain(0xC49A62, 0x8E683A, axis, 100, .5); red = lumpy(0xB23A2E, 0x7E241C, .5, 40)
    for s in (-1, 1):
        x = s * .27
        c.line([(x, -1.42, .035), (x, -.6, .035), (x, .5, .035), (x, .92, .060), (x, 1.16, .17), (x * .95, 1.25, .34)], .026, ash(), k=.003, n=6)        # the runner
        c.box((x, -1.02, .050), (.085, .62, .020), lumpy(0x3A3634, 0x24201F, .6, 90), .006)                                                             # its rubber tread
        for y, h in ((-.50, .30), (0, .30), (.50, .30)): c.rod((x, y, .04), (s * .235, y, h), .021, ash(2), k=.004)
        c.rod((s * .235, -.66, .30), (s * .225, .86, .30), .022, ash(), k=.003); c.line([(s * .225, .84, .30), (s * .22, 1.06, .31), (s * .255, 1.24, .34)], .020, ash(), k=.003)
        c.line([(x, -.60, .05), (s * .275, -.62, .45), (s * .27, -.645, .80), (s * .235, GRIP[1], .96), (s * .15, GRIP[1], GRIP[2])], .022, ash(2), k=.003, n=6)     # the handlebar's upright
        c.line([(s * .262, -.63, .66), (s * .255, -.1, .56), (s * .245, .5, .45), (s * .235, .88, .31)], .017, ash(), k=.003)                         # the basket's rail
        for y, h in ((-.25, .59), (.15, .52), (.55, .43)): c.rod((s * .232, y, .30), (s * .25, y, h), .013, ash(2), k=.003)
        for y in (-.50, 0, .50): c.torus((s * .236, y, .30), .026, .010, ROPE_, 1)
    c.rod((-.16, GRIP[1], GRIP[2]), (.16, GRIP[1], GRIP[2]), .0215, ash(0), k=.003); c.rod((-.085, GRIP[1], GRIP[2]), (.085, GRIP[1], GRIP[2]), .0255, HIDE, k=.002)
    for y in (-.62, -.50, 0, .50, .84): c.rod((-.24, y, .295), (.24, y, .295), .018, ash(0), k=.003)
    for i in range(6): c.box((-.19 + i * .076, .11, .305), (.050, 1.52, .016), ash(), .005)
    c.line([(-.257, 1.25, .34), (-.16, 1.40, .345), (0, 1.455, .345), (.16, 1.40, .345), (.257, 1.25, .34)], .024, ash(0), k=.003, n=6)                  # the brush bow
    c.P(lambda x, y, z: smax(np.abs(smax(np.abs(x) - .222, np.abs(y - .10) - .66, .05)) - .007, np.maximum(.315 - z, z - .55 + .115 * (y + .1)), .006), red, (-.25, .25, -.58, .78, .30, .66), .003)   # the red canvas bag round the load
    c.rod((-.25, -.60, .09), (.25, -.60, .09), .014, IRON_)
    for s in (-1, 1): c.rod((s * .10, -.62, .09), (s * .10, -.86, .12), .012, IRON_); c.rod((s * .10, -.86, .12), (s * .10, -.90, .05), .010, IRON_)   # the brake's claws
    c.line([(0, 1.45, .34), (0, 1.30, .20), (0, .9, .12)], .012, ROPE_); c.torus((0, 1.48, .345), .026, .008, STEEL_, 2)
    c.line([(.245, .84, .30), (.262, .85, .62), (.262, .88, .90), (.255, .97, 1.03), (.245, 1.10, 1.045), (.240, 1.16, 1.00)], .015, ash(2), k=.003, n=6)   # the lantern's pole, with its hook
    for z in (.33, .48): c.torus((.250, .845, z), .020, .008, ROPE_, 2)
    c.torus((.240, 1.16, .985), .014, .0045, IRON_, 0); p.node('LanternAt', (.240, 1.16, .971))
    p.node('LoadAt', (0, .30, .325)); p.node('TugAt', (0, 1.50, .345)); p.node('GripAt', GRIP)

if __name__ == '__main__':
    import build_clay_props
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if '--preview' in A: preview(A[0].split(','), os.path.abspath(A[A.index('--preview') + 1]))
    else: [build(k) for k in A[0].split(',')]
