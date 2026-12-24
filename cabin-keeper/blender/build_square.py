"""
The town's open-air things in clay. square: the bandstand, the pine's planter, the benches, the lamp posts, the two market stalls and the road signs;
waterside: the stone bridge's parapets, the overlook's rail and bench, the dock, the ice hut and the cul-de-sac's planter. All stand where
town_map.py puts them (town_layout.json "props", in Blender's axes); it keeps their colliders and the ground.
    blender -b --factory-startup --python blender/build_square.py -- square|waterside [--out dir] [--preview prefix --only a,b --views gazebo]
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

KIND = next(a for a in sys.argv if a in ('square', 'waterside'))
AT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/data/town_layout.json'), encoding='utf8'))['props']   # name -> [[x, y, z, yaw in degrees]]
SHOP = Shop(KIND.capitalize()); piece, glows = SHOP.piece, SHOP.glows
def on(o, x, y, z=0, a=0): r = math.radians(o[3]); return (o[0] + x * math.cos(r) - y * math.sin(r), o[1] + x * math.sin(r) + y * math.cos(r), o[2] + z, o[3] + a)
WHITE, WHITE2, WOOD, WOOD2 = 0xEFE8DA, 0xD3C8B2, 0x8A5C3A, 0x5E3C24
cream, oak, iron = wood(WHITE, WHITE2, 7, .4), lambda ax=0: grain(WOOD, WOOD2, ax, 34, .5), wood(0x34373A, 0x1E2022, 9, .5)
cut = stony(0xB9B2A6, 0x958E82, 6, .5)
def ring(c, R, z0, z1, th, row, n, cols=STONES):   # a round dry-stone wall: rows of n blocks
    def cell(x, y, z): r = np.floor((z - z0) / row); q = (np.arctan2(y, x) / tau + .5) * n + .5 * (r % 2); return q, r, hash2(np.floor(q), r + 7)
    def edge(x, y, z): q, r, h = cell(x, y, z); return np.minimum((.5 - np.abs(q % 1 - .5)) * tau * R / n, row / 2 - np.abs((z - z0) / row - r - .5) * row), h
    def d(x, y, z): e, h = edge(x, y, z); return soft([np.abs(np.hypot(x, y) - R + th / 2) - th / 2 - (.03 + .02 * h) * ss(e, .004, .04) + .035, np.abs(z - (z0 + z1) / 2) - (z1 - z0) / 2], .012)
    c.P(d, lambda x, y, z: (lambda e: mix(pick(cols, e[1]), 0x6E675C, .8 * (1 - ss(e[0], .002, .02))))(edge(x, y, z)), (-R - .05, R + .05, -R - .05, R + .05, z0, z1), .006)
def parkbench(c, w):   # iron ends with a scroll, oak slats, snow on one end
    for g in (-1, 1):
        x = g * (w / 2 - .12); c.line([(x, -.22, 0), (x, -.18, .22), (x, -.20, .43), (x, .10, .44), (x, .19, .56), (x, .26, .90)], .028, iron); c.line([(x, .22, 0), (x, .14, .22), (x, .12, .44)], .028, iron); c.line([(x, .19, .64), (x, -.10, .66), (x, -.24, .64), (x, -.26, .56), (x, -.20, .54), (x, -.19, .59)], .023, iron)
    for k in range(4): c.box((0, -.165 + k * .105, .435), (w, .092, .042), oak(), .015)
    for k in range(3):
        with c.at((0, .165 + k * .032, .56 + k * .125), ax=-14): c.box((0, 0, 0), (w, .040, .105), oak(), .015)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x + w * .22) - w * .24, np.abs(y + .01) - .16), np.abs(z - .50) - .035 - .025 * noise(x, y, z * 0, 5), .05), snowy, (-w / 2, w * .1, -.2, .18, .44, .60), .03); snowcap(c, -w * .42, w * .42, .21, .26, .935, .05, .02, .01, 6)
VIEWS = {}
def look(k, name, eye, to):
    o = AT[k][0]; VIEWS[name] = (on(o, *eye)[:3], on(o, *to)[:3])

if KIND == 'square':
    # -------------------------------------------------------- the bandstand: an octagon, its steps toward the south (-Y)
    G = AT['Gazebo'][0]; DZ, R8, AP = .58, 3.0, 3.0 * math.cos(pi / 8); SEG = 2 * R8 * math.sin(pi / 8)
    octo = lambda x, y: np.max([x * math.cos(k * pi / 4) + y * math.sin(k * pi / 4) for k in range(8)], 0)
    @piece('gz_base', 8, 6200, G, vox=.0024, hide=lambda x, y, z, n: n[:, 2] < -.5)
    def _(c):
        sector = lambda x, y: np.round(np.arctan2(y, x) / (pi / 4)); along = lambda x, y: -x * np.sin(sector(x, y) * pi / 4) + y * np.cos(sector(x, y) * pi / 4)
        cell = lambda x, y, z: (lambda r: (along(x, y) / .52 + .5 * (r % 2), r))(np.floor((z + .2) / .20)); edge = lambda x, y, z: (lambda q, r: (np.minimum((.5 - np.abs(q % 1 - .5)) * .52, .1 - np.abs((z + .2) / .20 - r - .5) * .20), hash2(np.floor(q) + sector(x, y) * 9, r)))(*cell(x, y, z))
        c.P(lambda x, y, z: (lambda e: soft([octo(x, y) - 2.98 - (.02 + .02 * e[1]) * ss(e[0], .004, .04) + .03, -.2 - z, z - .40], .012))(edge(x, y, z)), lambda x, y, z: (lambda e: mix(pick(STONES, e[1]), 0x6E675C, .8 * (1 - ss(e[0], .002, .02))))(edge(x, y, z)), (-3.35, 3.35, -3.35, 3.35, -.2, .42), .006)
        c.P(lambda x, y, z: soft([octo(x, y) - 3.06, .39 - z, z - .50], .025), cut, (-3.4, 3.4, -3.4, 3.4, .38, .52), .008)
        c.P(lambda x, y, z: soft([octo(x, y) - 2.94, .48 - z, z - DZ + .018 * (1 - ss(np.abs((x / .185) % 1 - .5), .5, .42))], .012), lambda x, y, z: mix(grain(0x8A6040, 0x64422A, 1, 26, .5)(x, y, z), 0x3A2616, .8 * ss(np.abs((x / .185) % 1 - .5), .44, .5)), (-3.3, 3.3, -3.3, 3.3, .46, .6), .005)
        for k in range(3): zt = DZ - .02 - k * .18; c.box((0, -3.40 - k * .32, -.2), (1.9 + k * .2, .62 if k == 0 else .37, zt + .2), stony(0xB9B2A6, 0x958E82, 5, .4 + .1 * k), .035, .008, .005)
        for x, k, r in ((-.75, 0, .22), (.80, 0, .20), (-.95, 1, .20), (.95, 1, .24), (1.05, 2, .22)): c.ball((x, -3.52 - k * .32, DZ - .02 - k * .18), (r, .15, .05), snowy, .03)
    @piece('gz_post', 3.2, 2100, *[on(G, R8 * math.cos((k + .5) * pi / 4), R8 * math.sin((k + .5) * pi / 4), DZ, (k + .5) * 45 + 90) for k in range(8)])
    def _(c):   # a turned post on a plinth, fretwork off each side of its head
        c.box((0, 0, 0), (.25, .25, .52), cream, .03); c.box((0, 0, .50), (.30, .30, .06), cream, .025)
        c.lathe([(0, .55), (.105, .55), (.07, .66), (.095, .90), (.072, 1.3), (.065, 2.05), (.10, 2.16), (.10, 2.24), (.07, 2.30), (.12, 2.42), (0, 2.42)], cream, r=.01); c.box((0, 0, 2.40), (.24, .24, .42), cream, .03)
        for g in (-1, 1):
            with c.at((0, 0, 0), az=g * 22.5): c.line([(g * .08, 0, 1.98), (g * .13, 0, 2.20), (g * .30, 0, 2.36), (g * .50, 0, 2.44)], .032, cream); c.torus((g * .20, 0, 2.38), .055, .016, cream, axis=1)
    BAY = lambda k: on(G, AP * math.cos(k * pi / 4), AP * math.sin(k * pi / 4), DZ, k * 45 + 90)
    @piece('gz_frieze', 2.6, 1900, *[BAY(k) for k in range(8)])
    def _(c):
        c.box((0, 0, 2.53), (SEG + .02, .17, .30), cream, .03); c.box((0, 0, 2.27), (SEG - .2, .08, .06), cream, .02); [c.rod((x, 0, 2.30), (x, 0, 2.55), .022, cream) for x in np.arange(-.95, 1.0, .19)]
        for x in (-.70, 0, .70): c.ball((x, -.085, 2.68), (.075, .03, .075), 0xC9A04A); c.torus((x, -.088, 2.68), .105, .014, cream, axis=1)
    @piece('gz_rail', 2.6, 2000, *[BAY(k) for k in range(8) if k != 6])
    def _(c):
        c.box((0, 0, .90), (SEG - .2, .15, .08), cream, .025); c.box((0, 0, .10), (SEG - .2, .11, .07), cream, .02)
        for x in np.arange(-.91, .95, .182): c.lathe([(0, .14), (.036, .14), (.024, .28), (.046, .44), (.024, .60), (.036, .84), (0, .92)], cream, (x, 0, 0), .006)
        snowcap(c, -.95, .95, -.07, .07, .97, .08, .035, .015, 5)
    PROF = np.array([(.38, 1.90), (.6, 1.80), (1.3, 1.45), (2.2, .95), (3.0, .45), (3.55, .12), (3.75, .0)]); PA_ = PROF[:, 0] * math.cos(pi / 8); hh = lambda a: DZ + 2.86 + np.interp(a, PA_, PROF[:, 1])
    @piece('gz_roof', 8.4, 7600, G, vox=.0024)
    def _(c):   # bell-curved shingles, hips, snow down to a ragged edge, a boarded ceiling
        sec = lambda x, y: np.round(np.arctan2(y, x) / (pi / 4)); al = lambda x, y: -x * np.sin(sec(x, y) * pi / 4) + y * np.cos(sec(x, y) * pi / 4); GR = (0x3E5A4C, 0x344D41, 0x4B6A59)
        def cell(x, y): a = octo(x, y); r = np.floor(a / .24); q = al(x, y) / .30 + .5 * (r % 2); return a, r, q, hash2(np.floor(q) + sec(x, y) * 11, r)
        def d(x, y, z): a, r, q, h = cell(x, y); return soft([(z - hh(a) - .05 * (a / .24 - r) + .02 * (1 - ss(np.abs(q % 1 - .5), .5, .42)) - .012 * h) * .85, (hh(a) - .12 - z) * .85, a - 3.46], .02)
        c.P(d, lambda x, y, z: pick(GR, cell(x, y)[3]), (-3.8, 3.8, -3.8, 3.8, DZ + 2.7, DZ + 4.95), .006)
        c.P(lambda x, y, z: smax(np.abs(z - hh(octo(x, y)) - .11) * .85 - .06 - .03 * noise(x, y, z * 0, 2.2), octo(x, y) - 2.86 - .13 * np.sin(np.arctan2(y, x) * 13) - .07 * np.sin(np.arctan2(y, x) * 29), .08), snowy, (-3.4, 3.4, -3.4, 3.4, DZ + 3.0, DZ + 5.0), .025)
        for k in range(8):
            a = (k + .5) * pi / 4; c.line([((r - .02) * math.cos(a), (r - .02) * math.sin(a), DZ + 2.86 + z + .06) for r, z in PROF[3:]], .055, 0x344D41); b = a + pi / 4
            c.line([(3.70 * math.cos(a), 3.70 * math.sin(a), DZ + 2.86), (3.70 * math.cos(b), 3.70 * math.sin(b), DZ + 2.86)], .055, cream, n=1)
            for t in np.linspace(.08, .92, 7): x, y = [3.72 * (math.cos(a) * (1 - t) + math.cos(b) * t), 3.72 * (math.sin(a) * (1 - t) + math.sin(b) * t)]; c.rod((x, y, DZ + 2.84), (x, y, DZ + 2.84 - .12 - .13 * ((k * 5 + int(t * 50)) % 4) / 3), .034, ICE, .006, k=.02)
        c.P(lambda x, y, z: soft([octo(x, y) - 3.30, DZ + 2.76 - z, z - DZ - 2.86], .02), lambda x, y, z: mix(paint(len(x), 0xE6DDCA), 0xB8AA90, .8 * ss(np.abs((x / .22) % 1 - .5), .43, .5)), (-3.6, 3.6, -3.6, 3.6, DZ + 2.74, DZ + 2.88), .006)
    @piece('gz_lantern', 2.0, 2500, on(G, 0, 0, DZ + 4.72))
    def _(c):
        c.lathe([(0, -.05), (.46, -.05), (.44, .09), (.36, .12), (0, .12)], cream, r=.01); [c.rod((.32 * math.cos(a), .32 * math.sin(a), .10), (.32 * math.cos(a), .32 * math.sin(a), .58), .035, cream) for a in (np.arange(8) + .5) * pi / 4]
        c.lathe([(0, .56), (.45, .56), (.46, .66), (.22, .84), (.05, 1.02), (0, 1.02)], lambda x, y, z: mix(paint(len(x), 0x3E5A4C), WHITE, (z < .67).astype(float)), r=.01); c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - np.interp(z, (.66, .84, 1.02), (.46, .22, .05)) - .01) - .035, .72 + .03 * np.sin(np.arctan2(y, x) * 5) - z, .03), snowy, (-.5, .5, -.5, .5, .66, 1.05), .02)
        c.ball((0, 0, 1.08), .085, 0xC9A04A); c.rod((0, 0, 1.1), (0, 0, 1.62), .030, 0xC9A04A, .006); c.ball((0, 0, 1.28), .045, 0xC9A04A)
    glows('GazeboGlow', 0xFFD9A0, 2.2, 1, 90, on(G, 0, 0, DZ + 4.72))(lambda c: c.lathe([(0, .12), (.25, .12), (.25, .55), (0, .55)], 0, r=.02))
    BULBS_ = [on(G, 3.13 * (math.cos(a) * (1 - t) + math.cos(b) * t), 3.13 * (math.sin(a) * (1 - t) + math.sin(b) * t), DZ + 2.50 - .12 * math.sin(pi * t)) for k in range(8) for a, b in (((k + .5) * pi / 4, (k + 1.5) * pi / 4),) for t in np.linspace(.08, .92, 6)]
    for k, (n, q) in enumerate((('Warm', 0xFFC978), ('Red', 0xFF5A4A), ('Green', 0x6FE07A), ('Blue', 0x6FA8FF))): glows('SquareBulb' + n, q, 2.6, 1, 60, *BULBS_[k::4])(lambda c: c.ball((0, 0, 0), (.030, .030, .042), 0))
    @piece('gz_wire', 2.6, 700, *[on(G, 3.13 * math.cos(pi / 8) * math.cos(k * pi / 4), 3.13 * math.cos(pi / 8) * math.sin(k * pi / 4), DZ + 2.54, k * 45 + 90) for k in range(8)])
    def _(c): c.line([(x, 0, -.12 * math.cos(x / 1.2 * pi / 2)) for x in np.linspace(-1.18, 1.18, 11)], .012, 0x2E3A30)
    @piece('gz_music', 1.6, 3200, on(G, -.75, 1.1, DZ, 0))
    def _(c):   # new: the band's music stand, a drum and a stool, left out between songs
        c.rod((0, 0, 0), (0, 0, 1.02), .018, iron); [c.line([(0, 0, .14), (.20 * math.cos(a), .20 * math.sin(a), .015)], .016, iron) for a in (.5, 2.6, 4.7)]
        with c.at((0, -.02, 1.02), ax=-22): c.box((0, 0, 0), (.46, .025, .30), iron, .01); c.box((0, -.05, 0), (.46, .07, .025), iron, .008); [c.box((g * .105, -.022, .03), (.20, .012, .25), 0xF6F0DE, .004) for g in (-1, 1)]; [c.box((g * .105, -.030, z), (.15, .005, .008), 0x6A645A, .001) for g in (-1, 1) for z in (.08, .13, .18, .23)]
        c.lathe([(0, 0), (.25, 0), (.25, .30), (0, .30)], 0xB3342C, (.72, .05, .02), .012); [c.torus((.72, .05, z), .252, .022, BRASS) for z in (.04, .30)]; c.ball((.72, .05, .315), (.235, .235, .014), 0xF2EAD8)
        [c.rod((.72 + .255 * math.cos(a), .05 + .255 * math.sin(a), .05), (.72 + .255 * math.cos(a + .35), .05 + .255 * math.sin(a + .35), .30), .008, 0xF2EAD8) for a in np.arange(9) * tau / 9]; [c.rod((.60, .02 + g * .05, .335), (.92, .06 + g * .07, .345), .011, 0xC99A62) for g in (-1, 1)]
    # -------------------------------------------------------- the pine's planter
    @piece('planter', 4.2, 3600, *AT['Planter'], vox=.0026)
    def _(c):
        ring(c, 1.76, -.12, .42, .26, .18, 18); c.P(lambda x, y, z: soft([np.abs(np.hypot(x, y) - 1.67) - .20, np.abs(z - .47) - .055 + .02 * (1 - ss(np.abs((np.arctan2(y, x) / tau * 16) % 1 - .5), .5, .46))], .03), cut, (-1.95, 1.95, -1.95, 1.95, .38, .56), .006)
        c.P(lambda x, y, z: ell(x, y, z, (0, 0, .36), (1.56, 1.56, .22)) - .03 * noise(x, y, z * 0, 3), snowy, (-1.6, 1.6, -1.6, 1.6, .3, .65), .03)
        for a, r in ((.6, .4), (2.4, .3), (4.1, .45), (5.3, .28)): c.ball((1.68 * math.cos(a), 1.68 * math.sin(a), .53), (r * .6, r * .6, .045), snowy, .03)
    piece('bench', 2, 2400, *AT['SquareBench'])(lambda c: parkbench(c, 1.7))
    # -------------------------------------------------------- the lamp posts
    @piece('lamp', 4.2, 3400, *AT['SquareLamp'], vox=.0019)
    def _(c):   # fluted iron on a stepped foot, two lantern globes on scrolled arms, a wreath and a bow
        c.lathe([(0, 0), (.24, 0), (.24, .12), (.19, .16), (.19, .28), (.14, .36), (.13, .62), (.155, .68), (.10, .76), (0, .76)], iron, r=.012); c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - np.interp(z, (.7, 3.05), (.090, .068)) + .012 * ss(np.cos(np.arctan2(y, x) * 8), .1, .9), np.abs(z - 1.88) - 1.18), iron, (-.1, .1, -.1, .1, .7, 3.07), .008)
        c.lathe([(0, 3.02), (.115, 3.04), (.115, 3.10), (.06, 3.18), (.055, 3.50), (0, 3.50)], iron, r=.01); c.ball((0, 0, 3.55), .068, 0xC9A04A)
        for g in (-1, 1):
            c.line([(0, 0, 3.30), (g * .28, 0, 3.36), (g * .50, 0, 3.22), (g * .52, 0, 3.26)], .030, iron); c.torus((g * .20, 0, 3.19), .095, .020, iron, axis=1); c.lathe([(0, 3.22), (.07, 3.22), (.105, 3.33), (.11, 3.36), (0, 3.36)], iron, (g * .52, 0, 0), .008); c.lathe([(0, 3.66), (.21, 3.66), (.20, 3.71), (.08, 3.82), (.025, 3.90), (0, 3.90)], iron, (g * .52, 0, 0), .008); c.P(lambda x, y, z, g=g: smax(np.abs(np.hypot(x - g * .52, y) - np.interp(z, (3.71, 3.82, 3.9), (.20, .08, .03)) - .01) - .035, 3.735 - z, .02), snowy, (g * .52 - .25, g * .52 + .25, -.25, .25, 3.70, 3.93), .015)
        with c.at((0, -.10, 2.30)): c.torus((0, 0, 0), .17, .034, GREEN2, axis=1); [c.rod((.17 * math.cos(a), -.01, .17 * math.sin(a)), (.17 * math.cos(a) + .07 * math.cos(a + (1 if i % 2 else -1)), -.03, .17 * math.sin(a) + .07 * math.sin(a + (1 if i % 2 else -1))), .020, (GREEN, GREEN3)[i % 2], .010) for i, a in enumerate(np.arange(44) * tau / 44)]; [c.ball((.17 * math.cos(a), -.045, .17 * math.sin(a)), .018, BERRY) for a in np.arange(7) * tau / 7]; [c.ball((g * .05, -.05, -.17), (.05, .022, .032), 0xB0302A) for g in (-1, 1)]; [c.rod((g * .01, -.05, -.18), (g * .05, -.05, -.30), .016, 0xB0302A) for g in (-1, 1)]
        c.ball((.08, -.12, 0), (.32, .26, .06), snowy, .03)
    glows('SquareLampGlow', 0xFFD9A0, 2.6, 1, 120, *AT['SquareLamp'])(lambda c: [c.lathe([(0, 3.35), (.10, 3.36), (.165, 3.50), (.15, 3.64), (.10, 3.68), (0, 3.68)], 0, (g * .52, 0, 0), .01) for g in (-1, 1)])
    # -------------------------------------------------------- the market stalls
    def stall(c, a, b, words, size):
        q = oak(2)
        for x in np.arange(-1.3 + .12, 1.3, .217): c.box((x, -.44, .02), (.205, .05, .96), oak(2), .016)
        for g in (-1, 1): c.box((g * 1.27, -.1, 0), (.07, .68, .98), q, .02); [c.rod((g * 1.3, y, -.02), (g * 1.3, y, zt), .058, q) for y, zt in ((-.5, 2.66), (1.0, 2.30))]
        c.box((0, -.10, .98), (2.86, .90, .075), wood(WHITE, WHITE2, 6, .4), .025); c.box((0, -.10, .40), (2.5, .60, .04), q, .012); c.box((0, -.465, .06), (2.6, .04, .12), oak(), .015)
        t = 14.3; f = lambda x: ((x + 1.5) / .30).astype(int) % 2
        with c.at((0, .25, 2.60), ax=-t):   # the canvas: a sag between its poles, scallops down the front, snow
            c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 1.50, np.abs(y) - 1.04), np.abs(z + .05 * np.sin((y + 1.04) / 2.08 * pi)) - .022), lambda x, y, z: mix(paint(len(x), a), WHITE, f(x).astype(float)), (-1.52, 1.52, -1.06, 1.06, -.09, .03), .008)
            c.P(lambda x, y, z: smax(np.abs(z - .055 + .05 * np.sin((y + 1.04) / 2.08 * pi)) - .055 - .025 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - 1.45, np.maximum(-y - .74 + .07 * np.sin(x * 5), y - 1.03)), .05), snowy, (-1.5, 1.5, -.95, 1.08, -.06, .18), .025)
        yf, zf = .25 - 1.04 * math.cos(math.radians(t)), 2.60 + 1.04 * math.sin(math.radians(t))
        c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 1.50, np.abs(y - yf) - .020), np.maximum(z - zf - .02, zf - .13 - .07 * np.sqrt(np.maximum(1 - (((x + 1.5) / .30) % 1 * 2 - 1) ** 2, 0)) - z)), lambda x, y, z: mix(paint(len(x), a), WHITE, f(x).astype(float)), (-1.52, 1.52, yf - .04, yf + .04, zf - .24, zf + .04), .008)
        with c.at((0, -.60, 2.15)): c.box((0, 0, -.21), (2.0, .08, .42), wood(b, WOOD2, 8, .5), .035); c.box((0, -.012, -.16), (1.88, .08, .32), oak(), .02); c.text(words, (0, -.056, 0), size, 0xF6EDDA, .024)
        for g in (-1, 1): c.rod((g * .8, -.58, 2.34), (g * .8, -.52, 2.68), .014, iron); c.box((g * 1.3, -.55, 2.10), (.05, .16, .05), q, .01)
        c.line([(x, -.80, 2.47 - .05 * math.sin(pi * (x + 1.4) / 2.8)) for x in np.linspace(-1.42, 1.42, 13)], .010, 0x2E3A30)
        for g in (-1, 1): c.ball((g * 1.28, -.52, .02), (.22, .18, .07), snowy, .03)
    @piece('cocoa', 3.2, 9000, *AT['Stall_cocoa'], vox=.0025)
    def _(c):
        stall(c, 0xB0413A, 0x7A2E26, 'COCOA', .24)
        z = 1.055; red = 0xB8322E   # new: the copper kettle on its burner, a jar of marshmallows, whipped mugs
        c.lathe([(0, 0), (.20, 0), (.20, .10), (0, .10)], iron, (.82, -.08, z), .01); c.lathe([(0, .09), (.17, .09), (.225, .20), (.22, .36), (.17, .44), (.13, .46), (.15, .48), (0, .52)], wood(0xC47A48, 0x9A5630, 12, .5), (.82, -.08, z), .01); c.ball((.82, -.08, z + .545), .028, 0x3A2418); c.line([(.64, -.08, z + .40), (.66, -.08, z + .66), (.98, -.08, z + .66), (1.0, -.08, z + .40)], .014, iron); c.line([(.62, -.10, z + .26), (.52, -.14, z + .32), (.49, -.16, z + .42)], .030, 0xC47A48)
        for x, y in ((-.92, -.26), (-.72, -.30), (-.52, -.25), (-.80, -.08), (-.60, -.06), (.34, -.30)):
            c.lathe([(0, 0), (.056, 0), (.064, .13), (.052, .13), (.046, .04), (0, .04)], red, (x, y, z), .005); c.torus((x + .075, y, z + .065), .034, .011, red, axis=1); c.ball((x, y, z + .125), (.050, .050, .035), 0xF8F2E6, .01); c.ball((x + .01, y - .01, z + .160), (.028, .028, .022), 0xF8F2E6); c.ball((x + .02, y - .02, z + .172), .008, 0x5A3420)
        c.lathe([(0, 0), (.10, 0), (.11, .04), (.11, .20), (.08, .24), (.08, .25), (0, .25)], 0xDDE8EA, (.02, -.12, z), .008); c.lathe([(0, .24), (.09, .24), (.09, .28), (0, .29)], red, (.02, -.12, z), .006); [c.ball((.02 + .085 * math.cos(a), -.12 + .085 * math.sin(a), z + h), .034, 0xFAF6EE) for h in (.06, .12, .175) for a in np.arange(7) * tau / 7 + h * 9]
        c.box((-.12, -.30, z), (.24, .03, .16), 0x2E3436, .01); c.text('50c', (-.12, -.318, z + .08), .085, 0xF6EDDA, .010)
    @piece('nuts', 3.2, 9000, *AT['Stall_nuts'], vox=.0025)
    def _(c):
        stall(c, 0x4E7A4F, 0x33553A, 'ROAST NUTS', .185)
        z = 1.055; rng = np.random.default_rng(8)   # new: a pan of chestnuts over the coals, paper cones, a sack
        c.lathe([(0, 0), (.20, 0), (.26, .16), (0, .16)], iron, (.72, -.10, z), .01); [c.box((.72 + .235 * math.cos(a), -.10 + .235 * math.sin(a), z + .06), (.045, .045, .03), 0xFF8A3A, .006) for a in np.arange(9) * tau / 9]; c.lathe([(0, .16), (.29, .16), (.33, .23), (.31, .23), (.27, .19), (0, .19)], 0x4A4E52, (.72, -.10, z), .008); c.rod((.44, -.14, z + .21), (.10, -.24, z + .27), .020, oak())
        for i in range(30): a, r = i * 2.4, .045 * math.sqrt(i); c.ball((.72 + r * math.cos(a), -.10 + r * math.sin(a), z + .215 + .02 * (i % 2)), (.036, .032, .028), (0x6A3A1E, 0x7E4826, 0x5A3018)[i % 3])
        c.box((-.62, -.24, z), (.70, .24, .05), oak(), .012)
        for k in range(5): x = -.90 + k * .14; c.lathe([(0, .02), (.018, .02), (.062, .20), (.050, .20), (0, .12)], (0xF2E6CC, 0xC9453A, 0xF2E6CC, 0x4E7A4F, 0xF2E6CC)[k], (x, -.24, z + .02), .004); [c.ball((x + .026 * math.cos(a), -.24 + .026 * math.sin(a), z + .215), .024, 0x7E4826) for a in np.arange(4) * tau / 4]
        c.ball((-.72, .06, z + .12), (.17, .13, .14), 0xC8A878, .03); c.torus((-.72, .06, z + .235), .095, .028, 0xB08E5C); [c.ball((-.72 + rng.uniform(-.07, .07), .06 + rng.uniform(-.06, .06), z + .25), .028, 0x7E4826) for _ in range(9)]
        c.box((.18, -.32, z), (.24, .03, .16), 0x2E3436, .01); c.text('25c', (.18, -.338, z + .08), .085, 0xF6EDDA, .010)
    glows('SquareBulbWarm', 0xFFC978, 2.6, 1, 60, *[on(o, x, -.80, 2.47 - .05 * math.sin(pi * (x + 1.4) / 2.8) - .05) for k in ('cocoa', 'nuts') for o in AT['Stall_' + k] for x in np.linspace(-1.27, 1.27, 9)])(lambda c: c.ball((0, 0, 0), (.032, .032, .045), 0))
    # -------------------------------------------------------- the road signs: a galvanised post, the plate toward -Y
    def post(c, top): c.box((0, .048, -.3), (.070, .060, top + .3), wood(0xA2A7AA, 0x7C8387, 10, .5), .014); [c.ball((0, .012, z), .014, 0x6E7378) for z in np.arange(.4, top - .8, .22)]; c.ball((0, .02, 0), (.24, .20, .08), snowy, .03)
    ngon = lambda n, r, a0, z: [(r * math.cos(a0 + k * tau / n), z + r * math.sin(a0 + k * tau / n)) for k in range(n)]
    ZC, SRED, SWHITE = 2.15, 0xB8282A, 0xF2EEE4; plate = lambda c, pts, y, th, col: c.slab(pts, th, col, (0, y, 0), .010)
    @piece('stop', 2.8, 2100, *AT['Sign_stop'], vox=.0022)
    def _(c):
        post(c, 2.50); a = pi / 8; plate(c, ngon(8, .405, a, ZC), .008, .03, wood(0x9AA0A4, 0x7C8387)); plate(c, ngon(8, .39, a, ZC), -.004, .03, SWHITE); plate(c, ngon(8, .345, a, ZC), -.012, .03, wood(SRED, 0x9A2022, 6, .4)); c.text('STOP', (0, -.032, ZC), .165, SWHITE, .016); snowcap(c, -.15, .15, -.03, .035, ZC + .365, .07, .03, .01, 6)
    @piece('yield', 2.8, 1900, *AT['Sign_yield'], vox=.0022)
    def _(c):
        post(c, 2.42); tri = lambda s: [(s * .47, ZC + .10 + s * .20), (-s * .47, ZC + .10 + s * .20), (0, ZC + .10 - s * .60)]; plate(c, tri(1.0), .004, .036, wood(SRED, 0x9A2022, 6, .4)); plate(c, tri(.62), -.012, .032, SWHITE); c.text('YIELD', (0, -.030, ZC + .135), .085, SRED, .012); snowcap(c, -.38, .38, -.03, .035, ZC + .29, .07, .03, .01, 6)
    @piece('speed', 2.9, 2100, *AT['Sign_speed'], vox=.0022)
    def _(c):
        post(c, 2.55); z = ZC + .10; ink = 0x26282A; c.box((0, .004, z - .39), (.63, .036, .78), wood(SWHITE, 0xD8D2C2, 6, .4), .02); [c.box((0, -.014, z + g * .35 - .01), (.56, .012, .02), ink, .004) for g in (-1, 1)]; [c.box((g * .27, -.014, z - .36), (.02, .012, .72), ink, .004) for g in (-1, 1)]
        c.text('SPEED', (0, -.020, z + .255), .095, ink, .012); c.text('LIMIT', (0, -.020, z + .135), .095, ink, .012); c.text('25', (0, -.022, z - .13), .27, ink, .016); snowcap(c, -.28, .28, -.025, .03, z + .385, .07, .03, .01, 6)
    @piece('deadend', 2.9, 2100, *AT['Sign_deadend'], vox=.0022)
    def _(c):   # a yellow diamond
        post(c, 2.62); ink, yel = 0x26282A, wood(0xF2BE2E, 0xD9A220, 6, .4); plate(c, ngon(4, .50, 0, ZC + .06), .004, .034, yel); plate(c, ngon(4, .455, 0, ZC + .06), -.006, .030, ink); plate(c, ngon(4, .430, 0, ZC + .06), -.012, .032, yel)
        c.text('DEAD', (0, -.032, ZC + .125), .125, ink, .012); c.text('END', (0, -.032, ZC - .035), .125, ink, .012); snowcap(c, -.09, .09, -.025, .03, ZC + .50, .06, .03, .01, 6)
    look('Gazebo', 'gazebo', (4.5, -8.2, 2.6), (0, 0, 2.4)); look('Gazebo', 'gzin', (1.0, -4.8, 2.2), (-.5, 1.2, 1.9)); look('Gazebo', 'gztop', (3, -7, 6.4), (0, 0, 4.4)); look('Stall_cocoa', 'cocoa', (.5, -3.2, 1.9), (0, 0, 1.6)); look('Stall_nuts', 'nuts', (-.6, -3.2, 1.9), (0, 0, 1.6))
    look('Planter', 'planter', (2.6, -3.4, 2.2), (0, 0, .3)); look('SquareLamp', 'lamp', (.4, -3.4, 2.4), (0, 0, 2.3)); look('SquareBench', 'bench', (1.2, -1.9, 1.2), (0, 0, .4)); look('Sign_stop', 'stop', (.4, -1.5, 2.2), (0, 0, 2.0)); look('Sign_yield', 'yield', (.4, -1.5, 2.2), (0, 0, 2.0)); look('Sign_speed', 'speed', (.4, -1.5, 2.2), (0, 0, 2.0))

if KIND == 'waterside':
    # -------------------------------------------------------- the stone bridge: x along Main Street, the hump of the road under it
    B = AT['StoneBridge'][0]; SL = 7.0; hump = lambda u: .55 * np.cos(pi * np.minimum(np.abs(u), SL) / (2 * SL)) ** 2; TURN = (B, on(B, 0, 0, 0, 180))
    archz = lambda u: np.where(np.abs(u) < 5.0, -1.15 + 1.35 * np.sqrt(np.maximum(1 - (u / 5.0) ** 2, 0)), -1.35)
    def cell(u, z): r = np.floor(z / .235); q = u / .54 + .5 * (r % 2) + .09 * np.sin(r * 4); return np.minimum((.5 - np.abs(q % 1 - .5)) * .54, .1175 - np.abs(z / .235 - r - .5) * .235), hash2(np.floor(q), r + 40)
    def wall(c, s):   # one half of a parapet and the face under it, out at -Y
        def d(x, y, z): e, h = cell(x, z - hump(x)); return np.maximum(soft([np.abs(y + 4.925) - .225 - (.02 + .025 * h) * ss(e, .004, .045) + .012, z - hump(x) - 1.06, (archz(x) - z) * .8], .014), -s * x)
        c.P(d, lambda x, y, z: (lambda e: mix(pick(STONES, e[1]), 0x6E675C, .85 * (1 - ss(e[0], .002, .022))))(cell(x, z - hump(x))), (min(0, s * 7.0), max(0, s * 7.0), -5.22, -4.63, -1.4, 1.65), .006)
        for k in range(17):   # the arch's voussoirs
            a = pi * (k + .5) / 17; u, z = -5.0 * math.cos(a), -1.15 + 1.35 * math.sin(a)
            if s * u < -.02 and k != 8: continue
            nx, nz = math.cos(a) * -1 / 5.0, math.sin(a) / 1.35; n = math.hypot(nx, nz); nx, nz = nx / n, nz / n
            with c.at((u + nx * .19, -5.17, z + nz * .19), ay=math.degrees(math.atan2(nx, nz))): c.box((0, 0, -.21), (.46 + .25 * abs(math.cos(a)), .17, .42 if k != 8 else .54), cut, .035)
        for k in range(11):   # coping stones and the snow on them
            u = s * (.33 + k * .635); t = math.degrees(math.atan2(float(hump(u + .1) - hump(u - .1)), .2))
            if abs(u) < 6.95:
                with c.at((u, -4.93, float(hump(u)) + 1.05), ay=-t): c.box((0, 0, 0), (.625, .66, .13), cut, .035); c.P(lambda x, y, z, k=k: smax(np.abs(z - .165) - .055 - .03 * noise(x + k * .635 * s, y, z * 0, 2.2), np.maximum(np.abs(x) - .345, np.abs(y) - .27), .05), snowy, (-.36, .36, -.3, .3, .08, .30), .03)
    piece('br_right', 7.4, 6200, *TURN, vox=.0024)(lambda c: wall(c, 1)); piece('br_left', 7.4, 6200, *TURN, vox=.0024)(lambda c: wall(c, -1))
    @piece('br_pier', 2.4, 2200, *[on(o, g * 7.25, -5.3) for o in TURN for g in (-1, 1)], vox=.0026)
    def _(c):
        bricks(c, (0, 0, -.45), (.80, 1.40, 1.78), STONES, 0xB8AE9C); c.box((0, 0, 1.32), (.98, 1.58, .14), cut, .035); c.box((0, 0, 1.45), (.50, .95, .10), cut, .03); snowcap(c, -.46, .46, -.76, .76, 1.45, .15, .07, .025, 4); c.ball((-.1, -.5, 0), (.62, .42, .16), snowy, .04)
    PL = [on(o, g * 6.7, -4.92, float(hump(6.7)) + 1.16) for o in TURN for g in (-1, 1)]
    @piece('br_lamp', 1.6, 1900, *PL)
    def _(c):   # a lantern on a stone post
        c.box((0, 0, 0), (.36, .36, .66), cut, .035); c.box((0, 0, .64), (.46, .46, .09), cut, .025); [c.box((a * .11, b * .11, .72), (.032, .032, .32), iron, .008) for a in (-1, 1) for b in (-1, 1)]; c.box((0, 0, .72), (.28, .28, .03), iron, .008)
        c.P(lambda x, y, z: soft([np.maximum(np.abs(x), np.abs(y)) - np.interp(z, (1.03, 1.08, 1.24), (.18, .17, .02)), 1.03 - z, z - 1.25], .012), iron, (-.2, .2, -.2, .2, 1.0, 1.27), .006); c.ball((0, 0, 1.27), .03, iron); c.P(lambda x, y, z: smax(np.abs(np.maximum(np.abs(x), np.abs(y)) - np.interp(z, (1.08, 1.24), (.17, .02)) - .01) - .035, 1.10 - z, .02), snowy, (-.22, .22, -.22, .22, 1.07, 1.29), .015)
    glows('BridgeLampGlow', 0xFFC878, 3.0, 1, 60, *PL)(lambda c: c.box((0, 0, .75), (.17, .17, .27), 0, .03))
    # -------------------------------------------------------- the overlook: log rails round the drop, a bench facing the falls
    RAIL = AT['OverlookRail']; W = AT['overlook_w'][0][0]; log = lambda ax: grain(0x7A5236, 0x4E321E, ax, 24, .6)
    @piece('rail', 1.8, 1500, *RAIL[:-1])
    def _(c):   # a post, two rails to the next, a rope knotted round
        logpost(c)
        for z, r in ((1.02, .070), (.56, .058)): c.rod((0, 0, z), (W, 0, z), r, log(0)); c.torus((0, 0, z), .105, .022, 0xC9A66A)
        snowcap(c, .06, W - .02, -.05, .05, 1.075, .07, .03, .012, 5)
    def logpost(c): c.rod((0, 0, -.1), (0, 0, 1.16), .095, log(2)); c.ball((0, 0, 1.17), (.09, .09, .03), 0xC79A68); c.ball((0, 0, 1.21), (.10, .10, .045), snowy, .015)
    piece('railend', 1.8, 420, RAIL[-1])(logpost)
    @piece('scope', 1.8, 2200, *AT['Scope'])
    def _(c):   # new: a coin telescope pointed at the falls
        c.lathe([(0, 0), (.20, 0), (.19, .06), (.07, .12), (.055, .95), (.09, 1.0), (0, 1.02)], wood(0x3E6B70, 0x294A4E, 8, .5), r=.01); c.torus((0, 0, 1.10), .10, .024, 0x294A4E, axis=0)
        with c.at((0, 0, 1.22), ax=-4): c.P(lambda x, y, z: soft([np.sqrt((x / 1.25) ** 2 + z ** 2) - .115 - .02 * ss(-y, .10, .2), np.abs(y) - .24], .03), wood(0x3E6B70, 0x294A4E, 8, .5), (-.2, .2, -.26, .26, -.16, .16), .01); [c.torus((g * .062, .25, 0), .038, .014, 0x2A2C2E, axis=1) for g in (-1, 1)]; c.torus((0, -.24, 0), .10, .020, BRASS, axis=1); c.ball((0, -.235, 0), (.085, .012, .085), 0x9FC4D2); c.ball((0, 0, .125), (.13, .20, .035), snowy, .015)
        c.box((0, .055, .70), (.14, .06, .18), 0xC9A050, .015); c.box((0, .088, .80), (.045, .01, .012), 0x2A2C2E, .002)
    piece('obench', 2, 2400, *AT['OverlookBench'], *AT['DockBench'])(lambda c: parkbench(c, 1.5))
    # -------------------------------------------------------- the dock out over the ice
    DK = AT['Dock'][0]; plank = grain(0x8E6E52, 0x5F4632, 0, 26, .5); LEN = 9.4
    @piece('dock', 5, 3400, on(DK, 0, 0), on(DK, 0, -4.80), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < -.6)
    def _(c):   # half of its boards, laid twice
        for k in range(15): c.box((.03 * math.sin(k * 7), -.2 - k * .32, .035), (2.2 + .05 * math.sin(k * 5), .295, .085), plank, .02, .004)
        for g in (-1, 1): c.box((g * .9, -2.44, -.07), (.13, 4.8, .12), plank, .02)
        for x, y, r in ((-.55, -.9, .42), (.45, -2.6, .50), (-.3, -4.0, .36)): c.ball((x, y, .115), (r, r * .75, .055), snowy, .03)
    @piece('pile', 1.8, 420, *[on(DK, g * 1.06, -.3 - k * 2.2) for g in (-1, 1) for k in range(5) if not (g > 0 and k == 4)])
    def _(c): c.rod((0, 0, -1.0), (0, 0, .46), .098, log(2)); c.torus((0, 0, .26), .10, .024, 0xC9A66A); c.torus((0, 0, .30), .10, .024, 0xC9A66A); c.ball((0, 0, .47), (.11, .11, .05), snowy, .02)
    @piece('docklamp', 2.3, 1500, on(DK, .95, -8.6))
    def _(c):
        c.rod((0, 0, -.9), (0, 0, 1.92), .075, log(2)); c.ball((0, 0, 1.93), (.085, .085, .04), snowy, .02); c.line([(0, 0, 1.55), (.12, 0, 1.76), (.28, 0, 1.80)], .022, iron); lamp_(c)
    def lamp_(c): c.torus((.27, 0, 1.745), .022, .008, iron, axis=1); c.lathe([(0, 1.71), (.03, 1.71), (.10, 1.65), (.105, 1.63), (0, 1.63)], iron, (.27, 0, 0), .006); c.lathe([(0, 1.36), (.085, 1.36), (.085, 1.40), (0, 1.40)], iron, (.27, 0, 0), .006); [c.rod((.27 + .072 * math.cos(a), .072 * math.sin(a), 1.38), (.27 + .072 * math.cos(a), .072 * math.sin(a), 1.65), .009, iron) for a in np.arange(4) * tau / 4 + .8]; c.ball((.27, 0, 1.70), (.08, .08, .03), snowy, .015)
    glows('DockGlow', 0xFFC878, 3.0, 1, 60, on(DK, .95 + .27, -8.6))(lambda c: c.lathe([(0, 1.40), (.052, 1.40), (.058, 1.52), (.040, 1.62), (0, 1.62)], 0, r=.01))
    @piece('dockbits', 1.8, 3600, on(DK, -.72, -6.55, .12, 14))
    def _(c):   # new: someone's creel, a coil of rope, skates hung to dry on the pile's corner
        c.P(lambda x, y, z: soft([np.sqrt((x / .24) ** 2 + (y / .17) ** 2) * .17 - .17 * (.86 + .5 * z), -z, z - .26], .03), lambda x, y, z: mix(paint(len(x), 0xC09058), 0x7E5630, .75 * ss(np.sin(z * 150) * np.sin(np.arctan2(y, x) * 24), 0, .6)), (-.3, .3, -.22, .22, 0, .28), .01); c.box((0, 0, .26), (.44, .30, .04), 0xA87848, .018); c.box((0, -.155, .20), (.06, .02, .12), 0x5A3822, .006); c.line([(-.20, 0, .27), (-.12, .04, .42), (.12, .04, .42), (.20, 0, .27)], .012, 0x5A3822)
        [c.torus((.05, .55, .03 + k * .042), .17 - .012 * (k % 2), .026, wood(0xC9A66A, 0x9A7A44, 30, .5)) for k in range(4)]
    # -------------------------------------------------------- the ice hut by its hole
    HUT = AT['IceHut'][0]
    @piece('hut', 3, 7200, HUT, vox=.0026)
    def _(c):
        gr = wood(0x4E6B5A, 0x36503F, 7, .5)
        c.box((0, .7, .06), (1.56, 1.36, 1.62), 0x36503F, .02)
        for k in range(8): x = -.7 + k * .2; [c.box((x, y, .06), (.19, .06, 1.72 - (.30 if y > 1 else 0)), gr, .018) for y in (0, 1.4)]
        for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.abs(x - g * .80) - .035 + .015 * (1 - ss(np.abs((y / .2) % 1 - .5), .5, .43)), np.abs(y - .7) - .70, .06 - z, z - 1.76 + .18 * y], .012), gr, (g * .8 - .06, g * .8 + .06, -.02, 1.42, .04, 1.8), .006); c.box((g * .55, .7, -.02), (.13, 1.75, .10), oak(1), .02)
        with c.at((0, .66, 1.80), ax=-10.3): c.box((0, 0, -.06), (1.98, 1.86, .09), wood(0x4A342A, 0x33241C, 7, .5), .03); c.P(lambda x, y, z: smax(np.abs(z - .10) - .075 - .03 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - .95, np.abs(y) - .88), .07), snowy, (-1.0, 1.0, -.95, .95, 0, .26), .03); icicles(c, -.9, .9, -.95, -.04, .21, .06, .17, .028, 4)
        c.box((-.30, -.055, .10), (.62, .06, 1.34), oak(2), .018); [c.box((-.30, -.095, z), (.56, .03, .10), oak(), .012) for z in (.28, 1.20)]; c.line([(-.52, -.10, .36), (-.08, -.10, 1.20)], .036, oak(), n=1); c.ball((-.08, -.12, .78), .032, BRASS); c.slab([(-.36, 1.02), (-.24, 1.02), (-.24, 1.14), (-.36, 1.14)], .02, 0xF2D49A, (0, -.092, 0), .008)
        with c.at((.45, -.04, .95)): casing(c, .42, .40, cream); c.box((0, -.03, 0), (.42, .03, .40), 0xC9A868, .006); c.box((0, -.055, 0), (.03, .03, .40), cream, .008); c.box((0, -.055, .185), (.42, .03, .03), cream, .008)
        c.lathe([(0, 1.6), (.075, 1.6), (.075, 2.42), (0, 2.42)], iron, (.5, 1.0, 0), .008); c.lathe([(0, 2.46), (.14, 2.46), (.02, 2.58), (0, 2.58)], iron, (.5, 1.0, 0), .008); [c.rod((.5 + .06 * math.cos(a), 1.0 + .06 * math.sin(a), 2.40), (.5 + .06 * math.cos(a), 1.0 + .06 * math.sin(a), 2.48), .010, iron) for a in (0, 2.1, 4.2)]; c.ball((.5, 1.0, 2.57), (.09, .09, .03), snowy, .015)
        c.slab([(-.13, 1.55), (.10, 1.59), (.17, 1.53), (.17, 1.65), (.10, 1.60), (-.02, 1.65), (-.13, 1.62)], .035, 0xD98A4A, (.42, -.06, -.04), .010); c.ball((.34, -.085, 1.555), .012, 0x26282A)   # a wooden fish over the window
    @piece('hole', 1.8, 2700, on(HUT, .15, -1.15))
    def _(c):   # new: the hole he fishes through, his stool, a bucket and the rod on its rest
        c.P(lambda x, y, z: np.maximum(np.abs(np.hypot(x, y) - .27) - .075 - .02 * noise(x, y, z * 0, 9), np.abs(z - .015) - .035), snowy, (-.4, .4, -.4, .4, -.03, .07), .03); c.ball((0, 0, .004), (.23, .23, .008), 0x1E3A48)
        c.lathe([(0, .30), (.16, .30), (.165, .335), (0, .345)], 0xB8433A, (.62, .15, 0), .01); [c.rod((.62 + .14 * math.cos(a), .15 + .14 * math.sin(a), 0), (.62 + .08 * math.cos(a), .15 + .08 * math.sin(a), .31), .018, oak(2)) for a in np.arange(3) * tau / 3]
        c.lathe([(0, 0), (.10, 0), (.13, .22), (.115, .22), (.09, .03), (0, .03)], 0xA8B0B4, (.48, -.32, 0), .006); c.line([(.36, -.32, .21), (.48, -.35, .32), (.60, -.32, .21)], .008, iron); [c.ball((.46 + g * .035, -.32, .22), (.025, .035, .10), 0x7F98A2) for g in (-1, 1)]
        [c.rod((-.34, g * .09, 0), (-.30, 0, .26), .013, oak(2)) for g in (-1, 1)]; c.rod((-.58, 0, .20), (-.02, 0, .40), .012, oak(), .006); c.rod((-.02, 0, .40), (0, 0, .01), .0045, 0xE8E4D8); c.ball((-.005, 0, .09), (.018, .018, .024), 0xC23A2E)
    # -------------------------------------------------------- the maple's planter in the cul-de-sac
    LP = AT['LoopPlanter'][0]; RL = AT['loop_r'][0][0]
    @piece('loop', 2 * RL + .3, 4600, LP, vox=.0022)
    def _(c):
        ring(c, RL, -.05, .52, .28, .19, max(14, int(RL * 9))); c.P(lambda x, y, z: soft([np.abs(np.hypot(x, y) - RL + .10) - .19, np.abs(z - .57) - .055 + .02 * (1 - ss(np.abs((np.arctan2(y, x) / tau * 20) % 1 - .5), .5, .46))], .03), cut, (-RL - .15, RL + .15, -RL - .15, RL + .15, .48, .66), .006)
        c.P(lambda x, y, z: ell(x, y, z, (0, 0, .42), (RL - .2, RL - .2, .50)) - .03 * noise(x, y, z * 0, 2.5), snowy, (-RL, RL, -RL, RL, .4, 1.0), .03)
        for a, r in ((.6, .4), (2.4, .3), (4.1, .45), (5.3, .28)): c.ball(((RL - .1) * math.cos(a), (RL - .1) * math.sin(a), .63), (r * .6, r * .6, .045), snowy, .03)
    look('StoneBridge', 'bridge', (-4, -13, 3.0), (0, -4, .4)); look('StoneBridge', 'brtop', (-9, -2.5, 2.2), (-4, -4.9, .9)); look('OverlookBench', 'overlook', (2.2, 3.4, 2.6), (0, -2.4, .4)); look('Dock', 'dock', (4.2, 1.4, 2.4), (0, -4.6, .2)); look('Dock', 'dockend', (-1.2, -4.4, 1.7), (.3, -8.0, .8)); look('IceHut', 'hut', (1.6, -4.0, 1.7), (0, 0, .9)); look('LoopPlanter', 'loop', (3.4, -4.0, 2.2), (0, 0, .4)); look('Scope', 'scope', (1.0, 1.8, 1.6), (0, 0, .9))
if __name__ == '__main__': SHOP.build('clay_' + KIND, views=VIEWS)
