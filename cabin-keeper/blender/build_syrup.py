"""
Birch Hill Syrup, the sugarhouse off the mine's road (data/map_sites.json "syrup"), outside: honey-coloured boards under a snowy gable, the long
steam vent on its ridge, a lean-to full of split wood, the pan's iron chimney, a carved sign. build_syrup_inside.py is the room, syrup_mill.gd sets both down.
  clay_syrup.glb       the building: its door on ShopDoor, its walls, floor and roof to walk into (SyrupCeiling: it does not snow in there)
  clay_syrup_yard.glb  what stands in the yard, each its own mesh round z 0 at its foot: Yard_sled (the gathering tank on its runners), Yard_logs, Yard_block,
                       Yard_barrels, Yard_bench, Yard_post (the sign by the road), Yard_bucket (hangs on a maple: its spout on the origin, the tree behind it at +Y), Yard_line
    blender -b --factory-startup --python build_syrup.py -- mill|yard [--out dir] [--preview prefix --only a,b --views front]
Metres, Blender's axes: the front wall at y 0 facing -Y, z 0 the ground.
"""
import os, sys
from types import SimpleNamespace
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E = SimpleNamespace(name='Syrup', w=8.4, d=7.4, FL=.18, CH=3.02, RF=3.15, door=(-.62, .62, .18, 2.42), panes=[(-3.35, -1.55, 1.12, 2.30), (1.55, 3.35, 1.12, 2.30)], gaps=[])
SIDE = [(-1, 1.5, 2.7, 1.20, 2.25), (-1, 4.7, 5.9, 1.20, 2.25), (1, 1.3, 2.5, 1.20, 2.25)]   # the side windows: which wall, y0, y1, z0, z1
PITCH, X, D = 38, E.w / 2, E.d
AMBER, AMBER2, LEAFRED, HONEY = 0xC8742A, 0x8A3E14, 0xB9372F, 0xB5793F
STACK = (-1.55, 5.35)   # the pan's chimney, over build_syrup_inside.py's evaporator
def tone(c, t): return sum(int(max(0, min(255, ((c >> s) & 255) * t))) << s for s in (16, 8, 0))
cream, red = wood(CREAM, 0xD9CBB0, 7, .35), wood(LEAFRED, tone(LEAFRED, .72), 6, .4)
LEAF = [(0, .50), (.09, .33), (.20, .38), (.17, .16), (.33, .27), (.38, .18), (.52, .19), (.45, .04), (.50, -.04), (.30, -.17), (.32, -.26), (.04, -.22), (.03, -.50)]; LEAF = LEAF + [(-x, z) for x, z in LEAF[:0:-1]]
def leafmark(c, at, r, col, th=.03): c.slab([(x * r, z * r) for x, z in LEAF], th, col, at, .006)
def bark_ends(a=0x7A5A42, b=0x4A3426, cut=0xDDB27A, ax=1, at=.0): return lambda x, y, z: mix(grain(a, b, ax, 46, .6)(x, y, z), cut, ((x, y, z)[ax] < at).astype(float))
def bucket(c, at=(0, 0, 0), r=.13, h=.25, lid=True, col=0xB9C0C4):   # a galvanised sap bucket, its bottom's middle at `at`
    tin = shade(col, 0x8C959C, 18, .5); x, y, z = at; c.cup(at, r, h, tin, .010, r * .80, fill=None if lid else 0xCFE0E2, level=.72); c.torus((x, y, z + h - .008), r, .011, tin); c.torus((x, y, z + h * .55), r * .915, .006, tin)
    if lid:
        with c.at((x, y, z + h + .012), ax=9): c.cyl((0, 0, 0), r + .022, .016, tin, .006); c.ball((0, 0, .022), (r * .92, r * .92, .035), snowy, .01)

def mill():
    SHOP = Shop('Syrup'); piece, glows = SHOP.piece, SHOP.glows
    wall = Walls(X, D, [(a, b, z0 - (.5 if z0 <= E.FL else 0), z1) for a, b, z0, z1 in (*E.panes, E.door)], SIDE); top, RIDGE = gable_roof(SHOP, E, PITCH, (0x5E4A40, 0x4C3A33, 0x6E574B, 0x55433A))
    zt = lambda x, y: top(x, y)
    @piece('siding', 7, 14500, (0, 0, 0, 0), vox=.0026, hide=wall.hidden(E.CH + .05))
    def _(c):   # upright boards, each its own honey, a batten over every seam
        bw = .30; q_ = lambda u: np.abs((u / bw) % 1 - .5) * bw
        def col(u, z): r = np.floor(u / bw + .5); q = mix(paint(len(u), HONEY), tone(HONEY, .76), .85 * hash2(r, r * 0 + 3)); q = mix(q, tone(HONEY, 1.2), .35 * ss(noise(u * 3, z * .35, z * 0, 9), .1, .9)); return mix(q, tone(HONEY, .55), .5 * (1 - ss(z - .3, .0, .7)) * ss(noise(u * 2, z, z * 0, 7), -.4, .6))
        wall.skin(c, lambda u, z: .014 + .030 * (1 - ss(q_(u), .034, .046)) + .004 * np.sin(np.floor(u / bw + .5) * 9), rows(col, -bw / 2, bw, True), .30, zt, RIDGE)
        [c.slab([(-X, E.RF - .05), (X, E.RF - .05), (0, RIDGE - .06)], .10, tone(HONEY, .8), (0, y, 0), .01) for y in (.07, D - .07)]
    @piece('footing', 6, 6200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: wall.off(x, y) < -.015)
    def _(c): wall.footing(c, .36, z0=-.5)
    @piece('trim', 6.5, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: wall.off(x, y) < -.05)
    def _(c):
        m = (X + .45) / 2; L = (X + .45) / math.cos(math.radians(PITCH)); zm = E.RF + X * math.tan(math.radians(PITCH)) - (X + .45) / 2 * math.tan(math.radians(PITCH))
        for y in (-.47, D + .47):
            for g in (-1, 1):
                with c.at((g * m, y, zm + .03), ay=g * PITCH): c.box((0, 0, -.13), (L + .06, .08, .25), cream, .03)
            c.box((0, y, RIDGE - .24), (.20, .10, .40), cream, .03)
        for g in (-1, 1):
            for y in (.0, D): c.box((g * (X - .03), y, .30), (.20, .20, E.RF - .34), cream, .035)
            c.box((g * X, D / 2, E.RF - .22), (.13, D, .17), cream, .03); icicles_y(c, g * (X + .44), -.3, D + .3, E.RF - .40, .37, 3 + g)
        for y in (0, D): c.box((0, y, E.RF - .10), (2 * X + .06, .13, .16), cream, .03)
    @piece('window', 2.8, 3400, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in E.panes])
    def _(c): sash(c, 1.8, 1.18, 3, .10, .24, CREAM); c.box((0, .105, .57), (1.8, .16, .06), CREAM, .02); casing(c, 1.8, 1.18, cream)
    @piece('sidewin', 2.4, 2600, *[(g * X, (a + b) / 2, z, 90 * g) for g, a, b, z, _ in SIDE])
    def _(c): sash(c, 1.2, 1.05, 2, .10, .24, CREAM); c.box((0, .105, .50), (1.2, .16, .06), CREAM, .02); casing(c, 1.2, 1.05, cream)
    @piece('greens', 2, 2600, *[((a + b) / 2, -.30, .62, 0, 1.12) for a, b, _, _ in E.panes])
    def _(c):   # a box of winter greens and berries under each front window
        c.box((0, 0, 0), (1.48, .32, .25), red, .03); c.box((0, 0, .225), (1.54, .38, .05), red, .02); rng = np.random.default_rng(9)
        for i in range(120): x = rng.uniform(-.68, .68); y = rng.uniform(-.14, .14); c.rod((x, y, .24), (x + rng.uniform(-.07, .07), y * 1.25, .33 + rng.uniform(0, .10)), .022, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
        for i in range(12): c.ball((-.62 + .113 * i, -.15 - .02 * (i % 2), .30 + .03 * (i % 3)), .019, BERRY)
        for x in (-.45, .05, .5): c.ball((x, .02, .385), (.19, .12, .040), snowy, .03)
    @piece('doorcase', 2.8, 1500, (0, 0, 0, 0))
    def _(c):
        for g in (-1, 1): c.box((g * .69, .03, .0), (.14, .28, 2.45), cream, .03)
        c.box((0, .03, 2.40), (1.56, .30, .17), cream, .035); c.box((0, -.03, 2.56), (1.70, .28, .06), cream, .02); snowcap(c, -.80, .80, -.16, .0, 2.61, .08, .035, .012, 7)
    @piece('door', 2.3, 3200, at_door(E), vox=.0026)
    def _(c):   # planks below, a pane above, a maple leaf cut on the middle rail
        w, h = 1.20, 2.21; g_ = grain(LEAFRED, tone(LEAFRED, .66), 2, 24, .5)
        for k in range(5): c.box(((k - 2) * (w - .03) / 5, 0, .01), ((w - .03) / 5 - .012, .055, 1.02), g_, .016)
        for g in (-1, 1): c.box((g * (w / 2 - .10), 0, .005), (.20, .064, h - .005), g_, .02)
        for z, t in ((.005, .20), (.98, .22), (h - .20, .20)): c.box((0, 0, z), (w - .02, .064, t), g_, .02)
        for y in (-1, 1): leafmark(c, (0, y * .034, 1.09), .19, CREAM, .016); c.box((w / 2 - .10, y * .036, .86), (.065, .014, .22), IRON, .006); c.rod((w / 2 - .10, y * .03, .97), (w / 2 - .10, y * .08, .97), .012, IRON); c.ball((w / 2 - .10, y * .09, .97), (.034, .026, .034), BRASS)
    @piece('stoop', 3.2, 2200, (0, 0, 0, 0))
    def _(c): s = stony(STONES[0], STONES[1], 9, .6); c.box((0, -.55, -.5), (2.1, 1.0, E.FL + .48), s, .045, .01, .006); c.box((0, .07, E.FL - .07), (1.24, .30, .075), stony(STONES[2], STONES[0]), .02); doormat(c, -.52, E.FL - .025, .9, 0xA57C48, LEAFRED); [c.ball((g * .98, -.75, E.FL - .04), (.17, .24, .07), snowy, .03) for g in (-1, 1)]
    LN = [(g * 1.12, -.03, 1.92, 0) for g in (-1, 1)]
    piece('lamp', 1.4, 800, *LN)(lambda c: lantern(c)); glows('SyrupLamp', 0xFFD79A, 2.6, 1.4, 60, *LN)(lambda c: lantern_flame(c))
    @piece('sign', 5, 6800, (0, -.02, 3.42, 0), vox=.0024)
    def _(c):
        c.box((0, -.09, -.42), (4.5, .10, .84), cream, .04); c.box((0, -.13, -.35), (4.32, .11, .70), grain(0x6B4630, 0x452A1B, 0, 40, .5), .04); c.text('BIRCH HILL SYRUP', (.24, -.19, 0), .262, CREAM, .030)
        leafmark(c, (-1.83, -.20, -.01), .56, AMBER, .05); snowcap(c, -2.2, 2.2, -.17, -.05, .415, .08, .035, .012, 5)
        for g in (-1, 1): c.line([(g * 1.9, -.10, .42), (g * 1.9, -.12, .60), (g * 1.9, .02, .66)], .018, IRON)
    @piece('loft', 2.2, 2400, (0, -.01, 4.58, 0))
    def _(c):   # the gable's little shut hatch, a wreath on it
        c.box((0, -.02, 0), (1.05, .08, .95), cream, .03); [c.box((x, -.06, .07), (.205, .05, .81), red, .014) for x in (-.33, -.11, .11, .33)]; [c.box((0, -.09, z), (.88, .03, .09), red, .012) for z in (.17, .70)]
        with c.at((0, -.12, .50)): leaf_wreath(c, .22)
        snowcap(c, -.55, .55, -.12, .02, .94, .08, .035, .01, 7)
    @piece('cupola', 4, 6400, (0, 3.9, RIDGE - .30, 0))
    def _(c):   # the steam vent along the ridge: slats down both sides, its two flaps propped open
        q = wood(HONEY, tone(HONEY, .7), 6, .5); L = 2.9
        for g in (-1, 1):
            for y in (-L / 2, 0, L / 2): c.box((g * .56, y, -.35), (.12, .12, 1.10), cream, .025)
            for k in range(3):
                with c.at((g * .57, 0, .10 + k * .21), ay=g * 32): c.box((0, 0, -.015), (.20, L - .1, .035), q, .012)
            c.box((g * .56, 0, .70), (.13, L + .1, .10), cream, .025); c.box((0, g * L / 2, -.35), (1.1, .08, 1.10), q, .02); leafmark(c, (0, g * (L / 2 + .05), .42), .34, LEAFRED, .035)
            with c.at((g * .40, 0, 1.02), ay=g * 17): c.box((0, 0, 0), (.92, L + .34, .055), wood(0x5E4A40, 0x4C3A33), .016); c.P(lambda x, y, z: smax(np.abs(z - .105) - .05 - .02 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - .42, np.abs(y) - L / 2 - .12), .05), snowy, (-.45, .45, -L / 2 - .2, L / 2 + .2, .03, .22), .02)
            c.rod((g * .56, -L / 2 + .2, .75), (g * .72, -L / 2 + .2, .98), .02, IRON); c.rod((g * .56, L / 2 - .2, .75), (g * .72, L / 2 - .2, .98), .02, IRON)
    sx, sy = STACK; sz = E.RF + (X - abs(sx)) * math.tan(math.radians(PITCH)); 
    @piece('stack', 3.4, 2000, (sx, D - .95, sz - .25, 0))
    def _(c): c.cyl((0, 0, 0), .165, 2.05, shade(0x5B5E62, 0x3A3C40, 9, .5), .012); [c.torus((0, 0, z), .170, .016, 0x6E7276) for z in (.55, 1.15, 1.75)]; c.lathe([(0, 2.12), (.30, 2.12), (.05, 2.36), (0, 2.36)], 0x4A4D52, r=.012); [c.rod((.14 * math.cos(a), .14 * math.sin(a), 2.0), (.14 * math.cos(a), .14 * math.sin(a), 2.16), .012, IRON) for a in (0, 2.1, 4.2)]; c.ball((0, 0, 2.27), (.24, .24, .09), snowy, .02); c.torus((0, 0, .42), .26, .09, snowy, k=.06)
    # ------------------------------------------------ the woodshed along the right wall
    WX, WY0, WY1, WO = X + .03, 2.95, D - .10, 1.75
    @piece('shed', 5, 5200, (0, 0, 0, 0), vox=.0027)
    def _(c):
        q = grain(0x8A6040, 0x5C3E28, 2, 30, .5)
        for y in (WY0 + .08, (WY0 + WY1) / 2, WY1 - .08): c.box((WX + WO, y, -.4), (.14, .14, 2.30), q, .025); c.rod((WX + WO, y, 1.55), (WX + WO - .42, y, 2.06), .045, q)
        c.box((WX + WO, (WY0 + WY1) / 2, 1.88), (.13, WY1 - WY0 + .25, .14), q, .025)
    a = math.degrees(math.atan2(.78, WO + .25))
    @piece('shedroof', 5, 3000, (WX + (WO + .25) / 2 - .02, (WY0 + WY1) / 2, 2.38, 90), vox=.0027)
    def _(c):
        with c.at((0, 0, 0), ax=a): slope(c, (WY1 - WY0) / 2 + .22, (WO + .30) / math.cos(math.radians(a)), .22, (0x5E4A40, 0x4C3A33, 0x6E574B, 0x55433A))
        icicles(c, -2.2, 2.2, -(WO + .25) / 2 - .05, -.42, .34, .08, .26, .030, 8)
    for k in range(2):
        @piece('wood%d' % k, 3.4, 9500, (WX + .58 + .74 * k, (WY0 + WY1) / 2, .0, 90), vox=.0026)
        def _(c, k=k):   # two rows deep, split faces out
            rng = np.random.default_rng(4 + k); L = WY1 - WY0 - .35; n = int(L / .205)
            for r in range(9 - k):
                for i in range(n - r % 2):
                    x = -L / 2 + .11 + i * .205 + .1 * (r % 2) + rng.uniform(-.012, .012); z = .10 + r * .175; R = .098 + rng.uniform(-.014, .006); s = rng.uniform(.86, 1.12); f = bark_ends(tone(0x7A5A42, s), 0x4A3426, tone(0xDDB27A, s), 1, -.33)
                    c.rod((x, -.27 - rng.uniform(0, .03), z), (x, .28, z), R, f, k=.004)
    @piece('drift', 3, 260, *[(-X - .3, y, 0, -90) for y in (1.2, 4.0, 6.3)], (-2.4, D + .3, 0, 180), (.4, D + .3, 0, 180), (2.9, D + .3, 0, 180), (-3.0, -.32, 0, 0), (3.1, -.32, 0, 0))
    def _(c): drift(c)
    def solids():
        F = E.FL; T = .14; xs = [-X, E.door[0], E.door[1], X]; out = [boxes('SyrupWalls-colonly', [((-X + xs[1]) / 2, .07, -.6, xs[1] + X, T, E.RF + .6), ((xs[2] + X) / 2, .07, -.6, X - xs[2], T, E.RF + .6), (0, .07, E.door[3], 1.3, T, E.RF - E.door[3]),
            (-X + .07, D / 2, -.6, T, D, E.RF + .6), (X - .07, D / 2, -.6, T, D, E.RF + .6), (0, D - .07, -.6, 2 * X, T, E.RF + .6), (0, D / 2, F - .5, 2 * X, D, .5), (0, -.55, F - .6, 2.1, 1.0, .6 - .02), (WX + WO / 2 + .05, (WY0 + WY1) / 2, -.4, WO + .1, WY1 - WY0, 2.5)])]
        out.append(boxes('SyrupCeiling-colonly', [(0, D / 2, E.CH, 2 * X, D, .12)]))
        r = mesh_of('SyrupRamp-colonly', [(x, y, z) for x in (-1.05, 1.05) for y, z in ((-1.04, F - .02), (-2.0, -.12), (-1.04, -.5))], [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]); out.append(r)
        roof = mesh_of('SyrupRoof-colonly', [(x, y, z) for y in (-.45, D + .45) for x, z in ((-X - .45, E.RF - .35), (0, RIDGE + .1), (X + .45, E.RF - .35))], [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)]); out.append(roof); return out
    def glass(): return [boxes('panes', [((a + b) / 2, .10, z0, b - a, .012, z1 - z0) for a, b, z0, z1 in E.panes] + [(g * (X - .10), (a + b) / 2, z0, .012, b - a, z1 - z0) for g, a, b, z0, z1 in SIDE])]
    dr = ((E.door[0] + .01, T / 2, E.FL), (E.door[0] + .20, T / 2 - .008, E.FL + 1.20), (E.door[1] - .20, T / 2 + .008, E.FL + 2.01), (E.door[0] + .02, T / 2 - .04, E.FL), (E.door[1] - .02, T / 2 + .04, E.FL + 2.2))
    SHOP.build('clay_syrup', glass, solids, dr, {'front': ((-3.6, -9.5, 2.6), (0, 0, 2.6)), 'right': ((10, -6, 3.4), (1.5, 3, 2.0)), 'back': ((-8, 14, 5), (0, 3, 2.6)), 'door': ((1.6, -3.6, 1.7), (0, 0, 1.6)), 'top': ((7, -9, 10), (0, 3.6, 4))}, size=4096)

def yard():
    SHOP = Shop('SyrupYard'); piece = SHOP.piece; oak_ = lambda ax=0: grain(0x9A6C42, 0x6A4526, ax, 40, .5); P = {}
    def put(name, S, tris, x, **k): P[name] = 'Yard_' + name; return piece(name, S, tris, (x, 0, 0, 0), **k)
    @put('sled', 3.2, 7600, 0, vox=.0027)
    def _(c):   # the gathering tank: a wooden tub on a horse's sled, a ladle bucket on its lip
        for g in (-1, 1): c.line([(g * .52, -1.45, .42), (g * .52, -1.30, .12), (g * .52, -1.0, .05), (g * .52, 1.15, .05)], .055, oak_(1), n=8); [c.box((g * .52, y, .05), (.10, .10, .32), oak_(2), .02) for y in (-.75, 0, .75)]
        for y in np.arange(-1.0, 1.15, .24): c.box((0, y, .36), (1.28, .22, .055), oak_(0), .015)
        c.lathe([(0, 0), (.50, 0), (.56, .40), (.52, .82), (.47, .82), (.50, .40), (.45, .60), (0, .60)], oak_(2), (0, .18, .41), .012, ribs=22, rib=.012); [c.torus((0, .18, .41 + z), r, .019, IRON, flat=1.7) for z, r in ((.12, .535), (.42, .565), (.70, .545))]
        c.P(lambda x, y, z: np.maximum(np.hypot(x, y - .18) - .47, np.abs(z - 1.04) - .015), lambda x, y, z: mix(paint(len(x), 0xD6E6E8), 0xF4F8FA, .5 * ss(noise(x, y, z, 6), 0, 1)), (-.5, .5, -.3, .68, 1.0, 1.08), .004)
        c.cyl((0, .10, .56), .001, .001, IRON); c.rod((0, -.40, .66), (0, -.52, .66), .030, BRASS); c.rod((0, -.50, .66), (0, -.50, .56), .024, BRASS); bucket(c, (.02, -.72, .415), .15, .27, False); bucket(c, (-.38, -.80, .415), .13, .24, True)
        c.line([(-.52, -1.42, .42), (0, -1.55, .44), (.52, -1.42, .42)], .035, oak_(0)); snowcap(c, -.6, .6, .74, 1.10, .41, .10, .05, .02, 5)
    @put('logs', 3, 8200, 3)
    def _(c):   # long maple logs waiting for the saw, on two bearers
        rng = np.random.default_rng(3); [c.box((x, 0, -.05), (.16, 1.5, .14), oak_(1), .03) for x in (-.8, .8)]
        for r, n in enumerate((5, 4, 3)):
            for i in range(n): y = (i - (n - 1) / 2) * .30; z = .22 + r * .255; e = rng.uniform(-.08, .08); c.rod((-1.25 + e, y, z), (1.2 + e, y, z), .142 + rng.uniform(-.014, .004), lambda x, y_, z_, e=e: mix(grain(0x7E6A58, 0x4E4036, 0, 40, .6)(x, y_, z_), 0xDDB27A, ((x < -1.24 + e) | (x > 1.19 + e)).astype(float)), k=.004)
        snowcap(c, -1.15, 1.1, -.30, .30, .83, .14, .07, .03, 4)
    @put('block', 1.5, 2400, 5.6)
    def _(c):   # the chopping block, its axe, splits round it
        c.cyl((0, 0, -.05), .27, .52, lambda x, y, z: np.where((z > .455)[:, None], mix(paint(len(x), 0xD9AE76), 0xA97A46, .6 * ss(np.sin(np.hypot(x, y) * 120), 0, 1)), grain(0x7E6A58, 0x4E4036, 2, 40, .6)(x, y, z)), .02)
        with c.at((.05, 0, .47), ay=-52): c.box((0, 0, -.06), (.05, .12, .17), 0x7C858C, .012); c.rod((0, 0, .02), (.0, 0, .78), .020, oak_(2), .016)
        for x, y, a in ((-.55, -.25, 20), (-.45, .30, -40), (.52, -.32, 75), (.20, -.62, 10)):
            with c.at((x, y, .0), az=a): c.P(lambda x, y, z: smax(np.hypot(y, z) - .115, np.maximum(np.abs(x) - .22, -z), .012), lambda x, y, z: mix(paint(len(x), 0xDDB27A), 0x7A5A42, ss(np.hypot(y, z), .09, .11)), (-.24, .24, -.13, .13, -.02, .13), .004)
    @put('barrels', 2, 5200, 7.6)
    def _(c):
        for x, y, r, h in ((-.36, 0, .29, .82), (.33, .08, .27, .76)):
            c.lathe([(0, 0), (r * .82, 0), (r * .97, h * .3), (r, h * .5), (r * .97, h * .7), (r * .82, h), (r * .74, h), (r * .74, h - .04), (0, h - .04)], oak_(2), (x, y, -.03), .010, ribs=16, rib=.010); [c.torus((x, y, h * k - .03), r * (1.0 - .62 * (k - .5) ** 2) + .002, .016, IRON, flat=1.7) for k in (.14, .34, .66, .86)]
            c.ball((x, y, h - .03), (r * .80, r * .80, .07), snowy, .02)
        leafmark(c, (-.36, -.300, .38), .24, AMBER, .02); bucket(c, (0, -.42, 0), .14, .26, False); bucket(c, (.36, -.42, 0), .14, .26, True)
    @put('bench', 2.2, 4200, 9.6)
    def _(c): bench(c, 1.5, 0x9A6C42, 0x6A4526); c.box((-.42, -.02, .455), (.5, .36, .10), lambda x, y, z: mix(paint(len(x), 0xB9372F), 0xF1E8D8, ((np.floor(x / .07) + np.floor(y / .07)) % 2)), .035); snowcap(c, .15, .70, -.2, .15, .455, .08, .04, .015, 6)
    @put('post', 2.4, 4600, 12)
    def _(c):   # by the road: a board on a post, the way in
        c.box((0, 0, -.4), (.16, .16, 2.25), oak_(2), .03); c.box((0, 0, 1.80), (.22, .22, .06), oak_(0), .02); c.ball((0, 0, 1.88), (.14, .14, .07), snowy, .02); c.box((0, -.10, 1.00), (1.30, .07, .66), cream, .03); c.box((0, -.13, 1.05), (1.20, .06, .56), grain(0x6B4630, 0x452A1B, 0, 40, .5), .025)
        c.text('MAPLE SYRUP', (0, -.165, 1.45), .108, CREAM, .014); c.text('WARM INSIDE', (.12, -.165, 1.22), .080, 0xF0B45A, .012); leafmark(c, (-.43, -.17, 1.21), .22, AMBER, .025); snowcap(c, -.62, .62, -.17, -.03, 1.655, .08, .035, .012, 6)
    @put('bucket', 1, 2600, 14)
    def _(c):   # the spout is on the origin, the bucket hangs from it
        c.rod((0, .05, .012), (0, -.055, -.010), .013, 0x8C959C); c.torus((0, -.045, -.028), .014, .004, IRON, axis=1); bucket(c, (0, -.150, -.300), .125, .25, True)
    @put('line', 1.2, 300, 15.5, vox=.0022)
    def _(c): c.line([(x, 0, -.22 * (1 - (2 * x - 1) ** 2)) for x in np.linspace(0, 1, 13)], .016, lambda x, y, z: mix(paint(len(x), 0xB59A6E), 0x8A7048, .6 * ss(np.sin(x * 160), .2, 1)), n=2)   # a metre of sap line from +X end to end, sagging: syrup_mill.gd stretches it from tree to tree
    SHOP.build('clay_syrup_yard', movers=P, views={'yard': ((6, -11, 5), (6, 0, .5)), 'a': ((1.2, -4, 2.2), (1.4, 0, .5)), 'b': ((8, -4, 2.2), (8, 0, .5)), 'c': ((12.6, -3, 1.6), (13, 0, .8))}, size=2048)

if __name__ == '__main__': {'mill': mill, 'yard': yard}[next(a for a in A if a in ('mill', 'yard'))]()
