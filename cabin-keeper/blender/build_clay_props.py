"""
The inn's own things in clay (Kevin, 2026-12-26: "remodel the quilt stack, wall painting, spice rack, bird feeder, telescope, portable toilets, suitcases
and bags, keepsakes, the sword, sign, mailbox, books, plants, coat, mugs, pantry food ... the grass things in the snow"). Each stands in for the 1.0 model
of the same name: same origin, same size, and the same names on the parts the game moves, hides or tints.

  blender.exe -b --factory-startup --python build_clay_props.py -- <set>[,<set>] [--out <dir>] [--only Item_mug,Ing_corn] [--preview <png>]

Sets, one glb and one map each (godot/assets/models/clay_<set>.glb): cookies, pantry, room, yard, potty, grass, bags, keeps, coffee, groceries, coin, keys, plant, birds, wood, lanterns, parlour, tools, drive, pond, kitchen, chop, ice, held, journal, stove, cat, shed, chores, logholder. --preview draws the sculpts in a sheet and
writes no glb. The game finds them through Hands.CLAY (scripts/hands.gd). The kit is clay_kit.py; shapes several props share are in clay_props_lib.py.
"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_props_lib import *
from build_shop_props import market_basket
from mathutils import Vector
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
ONLY = A[A.index('--only') + 1].split(',') if '--only' in A else None
TINT = {'MugRed': 0xA84338}   # what a tinted part is until the game says otherwise (white if not here)
METAL = {'coin': (.35, .26)}   # a set that shines: how much of a metal it is, how rough. More metal is black in the hand: nothing there to mirror
SETS, RES = {}, {'cookies': 2048, 'pantry': 1024, 'room': 2048, 'yard': 2048, 'potty': 2048, 'grass': 512, 'bags': 2048, 'keeps': 1024, 'coffee': 1024, 'groceries': 2048, 'coin': 512, 'keys': 1024, 'plant': 2048, 'birds': 1024, 'wood': 2048, 'lanterns': 2048, 'parlour': 2048, 'tools': 2048, 'drive': 2048, 'pond': 2048, 'kitchen': 2048, 'chop': 1024, 'ice': 1024, 'held': 2048, 'journal': 2048, 'stove': 4096, 'cat': 2048, 'shed': 4096, 'chores': 1024, 'logholder': 1024}
def prop(kind, name, vox=.003):
    def wrap(fn): SETS.setdefault(kind, []).append((name, vox, fn)); return fn
    return wrap


# ================================================================ the pantry
@prop('pantry', 'Ing_potato', .0014)
def potato(p):
    c = p.part('Potato', 700); E = [(-.034, -.020, .054), (.008, -.034, .046), (.030, .006, .064), (-.010, .018, .066), (.044, -.020, .040), (-.046, .012, .044)]
    dist = lambda x, y, z: np.min([np.sqrt((x - a) ** 2 + (y - b) ** 2 + (z - e) ** 2) for a, b, e in E], 0)
    def d(x, y, z): return smin(ell(x, y, z, (-.012, 0, .034), (.047, .040, .034)), ell(x, y, z, (.026, .002, .031), (.034, .034, .030)), .03) - .0026 * noise(x, y, z, 42) + .0050 * np.exp(-(dist(x, y, z) / .0042) ** 2)
    def col(x, y, z): return mix(mix(lumpy(0xC79A5E, 0xA0703C, .5, 60)(x, y, z), 0xDDB87C, .45 * ss(noise(x, y, z, 30), 0, 1)), 0x6E4A28, .85 * np.exp(-(dist(x, y, z) / .0040) ** 2) + .30 * (noise(x, y, z, 260) > .62))
    c.P(d, col, (-.062, .064, -.044, .044, -.002, .072))
@prop('pantry', 'Ing_carrot', .0013)
def carrot(p):
    c = p.part('Carrot', 1500)
    def d(x, y, z):
        t = np.clip((x + .066) / .150, 0, 1); r = .0245 * (1 - t) ** .62 + .0022; ring = .0011 * (np.sin(x * 330 + 2 * np.sin(np.arctan2(y, z - .024) * 2)) > .82)
        e = np.hypot(y + .004 * np.sin(t * 5), z - .0245 + .017 * t) - r + ring; return smax(e, np.abs(x - .009) - .076, .012)
    c.P(d, lambda x, y, z: mix(lumpy(0xE27A28, 0xB9531A, .4, 70)(x, y, z), 0xA3481A, .6 * (np.sin(x * 330 + 2 * np.sin(np.arctan2(y, z - .024) * 2)) > .80)), (-.070, .088, -.032, .032, -.002, .054))
    for i, (yy, zz, L) in enumerate(((-.026, .060, .084), (.024, .066, .080), (0, .092, .070), (-.012, .036, .088), (.014, .044, .090))):
        a, b = np.array([-.060, 0, .026]), np.array([-.060 - L, yy, zz]); c.line([a, (a + b) / 2 + (0, 0, .010), b], .0036, 0x5E8E3E, .0020)
        for t in (.45, .62, .78, .92, 1.05):
            q = a + (b - a) * t + np.array([0, 0, .010 * (1 - abs(2 * t - 1))])
            for s in (1, -1): c.ball(q + np.array([-.003, s * .0075 * (1.25 - .5 * t), .004]), (.0072, .0060, .0052), lumpy(0x6FA046, 0x40702C, .6, 150), .003, .0008, 200)
@prop('pantry', 'Ing_onion', .0013)
def onion(p):
    c = p.part('Onion', 800)
    veins = lambda x, y, z: np.abs(np.sin(np.arctan2(y, x) * 9 + .5 * np.sin(z * 60)))
    c.lathe([(0, .003)] + turned([(.014, .004), (.034, .014), (.0445, .034), (.0450, .050), (.038, .070), (.024, .086), (.0115, .098), (.0065, .112), (.0060, .130)]) + [(0, .134)],
            lambda x, y, z: mix(mix(lumpy(0xDCA255, 0xB87634, .5, 45)(x, y, z), 0x8F5423, .65 * (1 - ss(veins(x, y, z), 0, .16))), 0x8A5A2E, .8 * ss(z, .092, .118)), r=.0022, ribs=18, rib=.0010)
    for i in range(9): a = i * tau / 9; c.line([(.006 * math.cos(a), .006 * math.sin(a), .006), (.013 * math.cos(a + .3), .013 * math.sin(a + .3), .0016), (.021 * math.cos(a), .021 * math.sin(a), .0015)], .0016, 0xE9D9B4, .0010)
    for a in (.4, 2.6, 4.4): c.line([(0, 0, .122), (.004 * math.cos(a), .004 * math.sin(a), .132), (.011 * math.cos(a), .011 * math.sin(a), .140)], .0030, 0x9A6A38, .0014)
@prop('pantry', 'Ing_turnip', .0015)
def turnip(p):
    c = p.part('Turnip', 1500)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .052), (.046, .046, .044)) - .0010 * noise(x, y, z, 60), lambda x, y, z: mix(lumpy(0xF1E8DC, 0xD8C8B4, .4, 60)(x, y, z), 0x93507F, .95 * ss(z + .007 * noise(x, y, z, 55), .050, .068)), (-.05, .05, -.05, .05, .004, .1))
    c.line([(0, 0, .012), (.012, -.004, .006), (.030, -.008, .0045), (.048, -.004, .004)], .0070, 0xE9DDCC, .0014)
    for i, (yaw, L) in enumerate(((20, .090), (112, .096), (205, .086), (292, .098), (60, .070))):
        a = math.radians(yaw); q = (.018 * math.cos(a), .018 * math.sin(a), .128 - .012 * (i == 4)); c.line([(.006 * math.cos(a), .006 * math.sin(a), .090), q], .0046, lambda x, y, z: mix(paint(len(x), 0x86506F), 0x7BA24A, ss(z, .098, .118)), .0034)
        leaf(c, q, yaw, 48, L, .0215, 0x679A44, 0x3F6E30, .55, .0026)
@prop('pantry', 'Ing_mushroom', .0011)
def mushroom(p):
    c = p.part('Mushroom', 800)
    c.lathe([(0, .002), (.017, .002), (.0165, .010), (.0125, .024), (.0125, .046), (0, .046)], lumpy(0xF1E6D2, 0xD3C0A0, .5, 90), r=.0016)
    c.lathe([(0, .043), (.020, .041), (.0365, .0400)] + turned([(.0385, .0450), (.034, .060), (.022, .073), (.008, .0785)]) + [(0, .079)], lambda x, y, z: np.where((z < .0425)[:, None], mix(paint(len(x), 0xD9BF95), 0x9A7750, .7 * ss(np.sin(np.arctan2(y, x) * 34), -.2, .7)),
            mix(mix(lumpy(0xB0774A, 0x84522E, .5, 60)(x, y, z), 0xE6CDA4, .75 * (np.min([np.sqrt((x - a) ** 2 + (y - b) ** 2) - r for a, b, r in ((.004, -.014, .0050), (-.018, -.004, .0042), (.018, .008, .0046), (-.004, .016, .0038), (.027, -.012, .0030), (-.024, -.019, .0034))], 0) < 0)), 0xD8AE7C, .6 * ss(-z, -.047, -.042))), r=.0014)
@prop('pantry', 'Ing_corn', .0013)
def corn(p):
    c = p.part('Corn', 1500)
    def kern(x, y, z): a = np.arctan2(y, z - .031) / tau * 14; j = np.floor(a); return (np.abs(np.sin((x + (j % 2) * .0048) * pi / .0096)) * np.abs(np.sin(a * pi))) ** .5
    def d(x, y, z): t = np.clip((x + .070) / .174, 0, 1); r = .0252 * np.sin(pi * np.clip(.24 + .72 * t, 0, 1)) ** .5; return smax(np.hypot(y, z - .031) - r - .0030 * kern(x, y, z) + .002, np.abs(x - .017) - .087, .010)
    c.P(d, lambda x, y, z: mix(mix(paint(len(x), 0xF4C63A), 0xFBE08A, .5 * (noise(x, y, z, 150) > .35)), 0xB9801E, .75 * (1 - ss(kern(x, y, z), .25, .6))), (-.074, .108, -.032, .032, .002, .064))
    c.rod((-.066, 0, .030), (-.096, 0, .029), .0090, 0xA9BC74, .0075)
    for yaw, pitch, L, W, roll in ((172, 22, .080, .023, 10), (196, 6, .076, .024, -30), (150, 4, .074, .023, 35), (182, 52, .070, .019, 0)): leaf(c, (-.052, 0, .024), yaw, pitch, L, W, 0xB5CB7C, 0x7F9E50, .35, .0024, roll=roll)
    for i in range(6): c.line([(.100, 0, .031), (.110 + .002 * i, (i - 2.5) * .003, .034 + .002 * (i % 3)), (.112, (i - 2.5) * .006, .026 + .004 * (i % 2))], .0014, 0xD9B96C, .0008)
def sack(p, txt, cloth, dark, grain_, grain_d, ink, tris=1900):
    """A burlap sack standing open, its mouth rolled down over a heap of grain, a stencilled name on it."""
    c = p.part('Sack', tris); weave = lambda x, y, z: .5 + .5 * np.sin((x + y) * 900) * np.sin(z * 900)
    def d(x, y, z):
        k = np.interp(z, [0, .012, .05, .10, .145, .165], [.80, .95, 1.0, .97, .86, .82]); a = np.arctan2(y, x); q = (np.abs(x / .086) ** 2.6 + np.abs(y / .074) ** 2.6) ** (1 / 2.6)
        return smax(smax((q / k - 1) * .074 - .0030 * np.sin(a * 7 + z * 40) * ss(z, .02, .12) - .0016 * noise(x, y, z, 50), z - .166, .006), -z, .010)
    cl = lambda x, y, z: mix(lumpy(cloth, dark, .45, 40)(x, y, z), dark, .45 * (weave(x, y, z) > .72)); c.P(d, cl, (-.092, .092, -.080, .080, 0, .17))
    c.P(lambda x, y, z: np.hypot((np.hypot(x / .070, y / .060) - 1) * .063 - .0012 * np.sin(np.arctan2(y, x) * 11), (z - .162) / 1.25) - .0135 - .0014 * noise(x, y, z, 70), cl, (-.092, .092, -.080, .080, .140, .184), .004)
    g = lambda x, y, z: np.sin(x * 420 + 2 * np.sin(z * 300)) * np.sin(y * 420 + 2 * np.sin(x * 260))
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .158), (.063, .053, .042)) - .0022 * g(x, y, z), lambda x, y, z: mix(paint(len(x), grain_), grain_d, .8 * ss(-g(x, y, z), -.1, .7)), (-.064, .064, -.054, .054, .150, .204), .002)
    f = word(txt, .024, os.path.join(HERE, 'fonts', FONTS['slab'])); old = c.parts[0]   # stencilled: the ink is in the cloth, not on it
    def ink_(x, y, z): return mix(cl(x, y, z), ink, .88 * (y < -.02) * (1 - ss(f(x, z - .078), -.0008, .0006)) + .7 * (y < -.02) * (np.abs(np.abs(z - .078) - .0225) < .0014) * (np.abs(x) < .056))
    c.parts[0] = (old[0], ink_, old[2], old[3])
    return c
@prop('pantry', 'Ing_oats', .0019)
def oats(p): sack(p, 'OATS', 0xCDB083, 0xA48456, 0xEAD8AE, 0xBE9C64, 0x5A3522)
@prop('pantry', 'Ing_barley', .0019)
def barley(p):
    c = sack(p, 'BARLEY', 0xA88A5C, 0x7C6138, 0xD2A24E, 0x94682A, 0x2F3A2A)
    for i, (x0, lean) in enumerate(((.022, .020), (.034, .034), (.012, .008))):   # three ears stuck in it, to tell it from the oats
        a, b = np.array([x0, .010, .180]), np.array([x0 + lean, .012 - .008 * i, .222]); c.rod(a, b, .0018, 0xC79A48)
        for k in range(6): t = k / 6; q = b + (b - a) * (t * .75); s = 1 if k % 2 else -1; c.ball(q + np.array([s * .0032, 0, 0]), (.0036, .0034, .0060), 0xDDAE56, .001)
@prop('pantry', 'Ing_honey', .0009)
def honey(p):
    c = p.part('Honey', 1100)
    c.lathe([(0, .002), (.033, .002), (.0375, .008), (.0375, .054), (.0330, .063), (.0310, .070), (0, .070)], lambda x, y, z: mix(mix(paint(len(x), 0xE39A22), 0xF6C55A, .6 * ss(z, .015, .060)), 0xB56A12, .5 * ss(-z, -.018, -.002)), r=.0018)
    R = lambda x, y: np.arctan2(y, x)
    c.P(lambda x, y, z: smin(smax(np.hypot(x, y) - .0345, np.abs(z - .080) - .0120, .010), np.hypot((np.hypot(x, y) - .0385 - .0030 * np.sin(R(x, y) * 11)) / 1.0, (z - .0635 - .0028 * np.sin(R(x, y) * 11 + 1)) / 2.2) - .0030, .008), check(0xF6EBD6, 0xBE3B2E, .0125), (-.047, .047, -.047, .047, .054, .096))
    c.torus((0, 0, .0700), .0345, .0022, 0xD9BE8C, flat=1.2);
    for s in (1, -1): c.line([(0, -.036, .070), (s * .010, -.040, .076), (s * .014, -.040, .069), (s * .002, -.037, .069)], .0014, 0xD9BE8C)
    wrap_label(c, .0385, .033, .048, .032, 0xF7ECD2); wrap_text(c, 'HONEY', .0395, .0385, .0088, 0x7A3E12, .0010)
    for s, z, r in ((-.0055, .0255, 0), (.0055, .0255, 0), (0, .0255, 1)):   # a little bee
        if r: c.ball((0, -.0405, .0255), (.0072, .0022, .0046), stripes(0xF0B52E, 0x33241A, .0052, 0, .5), .001)
        else: c.ball((s * .55, -.0408, .0305), (.0036, .0012, .0036), 0xFFFFFF, .001)
def crock(p, h, r, txt, spout=True, tris=1100):
    """A salt-glazed jug: cream clay, blue bands, its name in raised blue letters."""
    c = p.part('Crock', tris)
    def tone(x, y, z): t = mix(lumpy(0xF0E6D2, 0xD5C4A6, .45, 45)(x, y, z), 0xA9835A, .75 * ss(-z, -.007, -.001)); return mix(t, 0x3F6388, .92 * ((np.abs(z - h * .13) < h * .018) | (np.abs(z - h * .74) < h * .016) | (np.abs(z - h * .79) < h * .007)))
    n = r * .62   # the neck
    c.lathe([(0, .002)] + turned([(r * .80, .002), (r * .97, h * .12), (r * .97, h * .48), (r * .80, h * .66), (n, h * .78), (n * 1.06, h * .95)]) + [ (n * .98, h * .985), (n * .78, h * .97), (n * .74, h * .86), (0, h * .86)], tone, r=.0016)
    if spout: c.P(lambda x, y, z: smax(np.hypot(np.hypot(x + n * 1.02, y) - .001, 0) - .0105 - .35 * (z - h * .92), -(np.hypot(x + n * .92, y) - .0070 - .3 * (z - h * .92)), .002) + 9 * np.maximum(h * .84 - z, 0) + 9 * np.maximum(z - h * .985, 0), tone, (-n - .020, -n + .008, -.016, .016, h * .82, h), .004)
    c.cyl((0, 0, h * .80), n * .80, h * .115, lumpy(0xFFFBF2, 0xEDE2CE, .3, 60), .002)
    c.line([(n * .92, 0, h * .88), (n + r * .52, 0, h * .90), (r * 1.36, 0, h * .66), (r * 1.22, 0, h * .40), (r * .90, 0, h * .32)], .0062 * h / .15 + .0012, tone, .0052 * h / .15 + .0010)
    wrap_text(c, txt, r * .988 + .0016, h * .40, h * .118, 0x2F5078, .0024); return c
@prop('pantry', 'Ing_milk', .0010)
def milk(p): crock(p, .152, .054, 'MILK')
@prop('pantry', 'Ing_cream', .0009)
def cream(p): crock(p, .114, .042, 'CREAM')
@prop('pantry', 'Ing_cocoa', .0009)
def cocoa(p):
    c = p.part('Tin', 1000); c.lathe([(0, .001), (.0415, .001), (.0425, .004), (.0425, .090), (0, .090)], lambda x, y, z: mix(lumpy(0xA63A2C, 0x7E261C, .4, 40)(x, y, z), GOLD, .95 * ((np.abs(z - .010) < .0022) | (np.abs(z - .083) < .0018) | (np.abs(z - .078) < .0007))), r=.0012)
    c.lathe([(0, .090), (.0438, .090), (.0438, .1005), (.0405, .1045), (.012, .1065), (0, .1065)], lumpy(0xD9A848, 0xA87626, .4, 50), r=.0012); c.ball((0, 0, .1105), (.0078, .0078, .0052), 0xE4B95C)
    wrap_label(c, .0436, .046, .070, .046, 0xF6EAD0); wrap_text(c, 'COCOA', .0445, .0590, .0112, 0x6B2A1C, .0010)
    with c.at((0, -.0448, .0270)):   # a cup with its steam
        c.P(lambda x, y, z: smax(np.abs(x) - .0095 * np.clip(.62 + z / .020, 0, 1), np.maximum(-z, z - .0110), .002) + 9 * np.maximum(np.abs(y) - .0016, 0), 0x6B2A1C, (-.011, .011, -.0016, .0016, 0, .0115)); c.torus((.0105, 0, .0062), .0034, .0011, 0x6B2A1C, axis=1)
        for x in (-.004, .004): c.line([(x, 0, .0135), (x + .002, 0, .0165), (x - .001, 0, .0195)], .0009, 0x6B2A1C)
@prop('pantry', 'Item_mug', .0009)
def the_mug(p):
    # the body and handle are white under a tint of their own ("MugRed"): red, or each table mug's colour. The cream glaze, its pines and the inside lie over them
    r = .0475; run = lambda x, y: .080 + .0032 * np.sin(3 * np.arctan2(y, x) + .6) + .0026 * np.sin(7 * np.arctan2(y, x) + 2)
    def body(x, y, z): return mix(lumpy(0xF4E9D5, 0xDCC9A8, .35, 50)(x, y, z), 0xB08A5E, .8 * bump(z, .1045, .0014))
    red = lumpy(0xFFFFFF, 0xC8BEB6, .40, 50); c = p.part('MugBody', 700, mat='MugRed'); OUTER = [(0, .002), (.0360, .002), (.0400, .005), (.0455, .020), (.0465, .060), (.0465, .097), (.0425, .097), (.0410, .030), (.034, .012), (0, .010)]
    c.lathe(OUTER, red, r=.0014); c = p.part('MugGlaze', 1500)
    def pines(x, y, z):   # a row of little trees round it
        a = np.arctan2(x, -y) * r; w = tau * r / 9; u = np.abs(((a / w + .5) % 1) - .5) * w; t = z - .034; return smax(np.min([smax(u - .0100 * np.clip(1 - (t - o) / .0125, 0, 1), np.abs(t - o - .0060) - .0062, .0008) for o in (0, .0085, .0170)], 0), -9 * (t + .001), .001)
    SHELL = np.array([(.0360, .002), (.0400, .005), (.0455, .020), (.0465, .060), (.0465, .100), (.0450, .1035), (.0420, .1030), (.0400, .096), (.0393, .030), (.033, .012), (0, .010), (0, .005), (.030, .005)])
    def glaze(x, y, z): q = np.hypot(x, y); on = np.minimum(np.minimum(np.minimum(run(x, y) - z, pines(x, y, z)), np.abs(z - .0285) - .0014), q - .0425); return smax(poly2(q, z, SHELL) - .0024, on, .0008)
    c.P(glaze, body, (-.050, .050, -.050, .050, .002, .107), .0006)
    c = p.part('MugHandle', 350, mat='MugRed'); c.line([(.0430, 0, .086), (.060, 0, .0885), (.0745, 0, .075), (.0745, 0, .046), (.0600, 0, .031), (.0430, 0, .032)], .0066, red, .0058, n=6)
    c = p.part('CocoaTop', 320); c.cyl((0, 0, .0865), .0402, .0050, lambda x, y, z: mix(lumpy(0x6B3A22, 0x4A2414, .5, 60)(x, y, z), 0xB98A5E, .7 * bump(np.hypot(x, y), .0370, .0022) + .25 * ss(np.sin(np.hypot(x, y) * 420 + 2 * np.arctan2(y, x)), .5, 1)), .0012)
    for i, (x, y, a, s) in enumerate(((-.012, -.012, 20, 1), (.014, -.004, 65, .92), (-.002, .016, 40, 1.05))):
        c = p.part('Mallow%d' % i, 160, under='CocoaTop')
        with c.at((x, y, .0895), az=a, ax=8 * (i - 1), ay=9 * (1 - i)): c.box((0, 0, 0), (.0170 * s, .0160 * s, .0135 * s), lumpy(0xFFF8EE, 0xF0DCC4, .4, 120), .0052)


# ================================================================ two coffees on their tray
@prop('coffee', 'Treat_coffee', .0010)
def coffee_tray(p, name='Treat_coffee', glazes=((0x3F7F84, 0x25565C), (0xC0643C, 0x873E22)), drink=None):
    """The board stays; each mug is a node of its own (_p1, _p2: taken off as they are drunk) with its coffee apart (CoffeeTop1, 2: liquids.gd moves it)."""
    A_, B_ = .137, .087
    def edge(x, y): q = np.hypot(x / A_, y / B_) + 1e-6; return (q - 1) * q / (np.hypot(x / A_ ** 2, y / B_ ** 2) + 1e-6)
    c = p.part('Tray', 2600)
    def d(x, y, z):   # one thick board, dished, with a fat rounded lip worn down where the thumbs go
        e = edge(x, y); lip = .0165 - .0040 * np.exp(-((np.abs(x) - A_) / .022) ** 2); body = smax(e, np.abs(z - lip / 2) - lip / 2, .0050)
        return smax(body, -smax(e + .0115, .0095 - z, .0040), .0025) - .0005 * noise(x, y, z, 60)
    def tone(x, y, z):
        e = edge(x, y); w = grain(OAK, OAK_D, 0)(x, y, z); w = mix(w, 0x6E4424, .55 * bump(e, -.0135, .0026) + .30 * ss(-z, -.004, 0))   # dark in the corner under the lip
        for s_ in (-1, 1): w = mix(w, 0x7A4B28, .40 * bump(np.hypot(x - s_ * .056 - .006, y + .004), .0385, .0013) * (z < .012))   # rings where cups have stood
        return w
    c.P(d, tone, (-A_ - .003, A_ + .003, -B_ - .003, B_ + .003, -.002, .019))
    for i, (s_, (glz, glz_d)) in enumerate(zip((-1, 1), glazes)):
        at, x0 = ('%s_p%d' % (name, i + 1), (s_ * .056, 0, .0095)), s_ * .056; z0 = .0095
        run = lambda x, y, s_=s_, x0=x0: z0 + .0220 + .0030 * np.sin(3 * np.arctan2(y, x - x0) + s_) + .0022 * np.sin(7 * np.arctan2(y, x - x0) + 2 * s_)
        def body(x, y, z, glz=glz, glz_d=glz_d, x0=x0, run=run):   # bare speckled clay at the foot, the glaze run down to it, cream inside
            q = np.hypot(x - x0, y); k = lumpy(glz, glz_d, .45, 55)(x, y, z); k = mix(k, glz_d, .6 * bump(z - run(x, y), .0010, .0020))
            k = mix(k, 0xB98A62, ss(run(x, y) - z, -.0006, .0006) * (q > .030)); k = mix(k, 0x8A5E3C, .5 * (noise(x, y, z, 230) > .60) * (z < run(x, y)))
            k = mix(k, 0xF3E8D2, ss(.0372 - q, -.0006, .0006) * (z > z0 + .008)); return mix(k, 0xA8764A, .75 * bump(z, z0 + .0715, .0012))   # the clay shows through on the lip
        with_ = [(0, .002), (.0290, .0015), (.0325, .004), (.0385, .014), (.0412, .030), (.0408, .050), (.0398, .066), (.0390, .0715), (.0370, .0722), (.0354, .0690), (.0352, .050), (.0350, .028), (.0310, .012), (.020, .0085), (0, .0080)]
        c = p.part('CoffeeMug%d' % (i + 1), 2200, pivot=at)
        c.lathe(with_, body, (x0, 0, z0), r=.0014)
        c.line([(x0 + s_ * .0385, 0, z0 + .0590), (x0 + s_ * .0540, 0, z0 + .0610), (x0 + s_ * .0650, 0, z0 + .0480), (x0 + s_ * .0620, 0, z0 + .0280), (x0 + s_ * .0390, 0, z0 + .0190)], .0060, lumpy(glz, glz_d, .45, 55), .0050, n=6)
        c = p.part('CoffeeTop%d' % (i + 1), 700, pivot=at)
        def brew(x, y, z, x0=x0, s_=s_):   # near black, a gold crema round the wall and a last curl of it from the pour
            u, v = x - x0, y; q = np.hypot(u, v); t = np.arctan2(v, u); k = lumpy(0x3A1D0E, 0x241008, .5, 70)(x, y, z)
            k = mix(k, 0xB9803F, .90 * ss(q + .0014 * np.sin(5 * t + s_) + .0008 * np.sin(13 * t), .0290, .0312)); k = mix(k, 0x8A5526, .55 * bump(q, .0285 + .0012 * np.sin(5 * t + s_), .0016))
            k = mix(k, 0xA8703A, .55 * ss(np.cos(t * s_ - q * 210 + 1), .80, .97) * ss(q, .004, .010) * (1 - ss(q, .018, .026)))
            for j in range(9): a = j * 2.4 + s_; r_ = .0305 - .0011 * (j % 3); k = mix(k, 0xE8C48C, .8 * ss(.0013 + .0003 * (j % 2) - np.hypot(u - r_ * math.cos(a), v - r_ * math.sin(a)), 0, .0005))
            return k
        c.cyl((x0, 0, z0 + .0520), .0353, .0045, drink(x0, s_) if drink else brew, .0012)


# ================================================================ the cookies, whole and after each bite
# Four kinds, each whole and with one to four bites gone (Christian, 2027-01-01: real bites, never a smaller cookie), and the crumbs that fall. Every stage is the same
# cookie less a piece: nothing else may move, or the change shows. +Y is the first bite's edge, -Y is held. "Bite" is how deep the NEXT one goes, "Out" lies from it
# toward the mouth: guest_snack.gd brings them to the lips.
COOKIE = {'choc': (0xD49A55, 0xB47636, 0xEFCB8E), 'sugar': (0xF2DCAC, 0xDDBA7C, 0xFBF0D0), 'snick': (0xDDB074, 0xBC8846, 0xF1D6A2), 'ginger': (0xA8642E, 0x84461C, 0xCB8C50)}   # its crust, where it browned, its inside
BITES = {'round': [(0, .0225, 0), (.0125, .0010, 42), (-.0095, -.0060, -36, .085), (.0015, -.0205, 0), (0, -.0330, 0)], 'ginger': [(0, .0165, 0), (.0165, .0070, 78), (-.0165, .0070, -78), (0, -.0160, 0), (0, -.0400, 0)]}
def cookie_cut(bites):   # over 0 where it is bitten away: an arc of tooth marks to each bite, the middle of the thickness torn, not cut
    def e(x, y, z):
        out = np.full(x.shape, -1.0)
        for i, (bx, by, a, *wide) in enumerate(bites):
            a = math.radians(a); ux, uy = math.sin(a), math.cos(a); u = (x - bx) * ux + (y - by) * uy; t = (x - bx) * uy - (y - by) * ux
            w = ((t / .0088 + .5 + .13 * i) % 1) * 2 - 1; top = ss(z, .004, .009)
            arc = t * t / (wide[0] if wide else .046) + .0030 * (1 - np.sqrt(np.maximum(1 - w * w, 0))) + .0024 * bump(z, .0062, .0026) + .0012 * top
            out = np.maximum(out, (u - arc) / np.sqrt(1 + (t / .023) ** 2))
        return out + .0007 * noise(x, y, z, 300) + .0005 * noise(x, y, z, 520)
    return e
def cookie_line(pts, r):   # a string of icing, or one sprinkle
    L = curve(pts, 4) if len(pts) > 2 else np.array(pts, float)
    def d(x, y, z):
        e = np.full(x.shape, 1e9)
        for a, b in zip(L[:-1], L[1:]): e = np.minimum(e, cap(x, y, z, a, b, r, r))
        return e
    return d, tuple(np.stack([L.min(0) - r, L.max(0) + r], 1).ravel())
def cookie(p, kind, n):
    crust, brown_, inside = COOKIE[kind]; rnd = random_.Random(77 + len(kind)); marks = BITES['ginger' if kind == 'ginger' else 'round']; cut = cookie_cut(marks[:n]) if n else None
    bx, by, a = marks[n][:3]; a = math.radians(a); p.node('Bite', (bx, by, .0062)); p.node('Out', (bx + .02 * math.sin(a), by + .02 * math.cos(a), .0062))
    c = p.part('Cookie' + kind.title(), 1500 if n else 1100)
    def put(d, col, box, k=.001, proud=0.0): c.P((lambda x, y, z: smax(d(x, y, z), cut(x, y, z) - proud, .0007)) if n else d, col, box, k)
    R, H = .045, .0145
    if kind == 'ginger':
        z0, t = .0066, .46; E = [((0, .030, z0), .0165, (1, 1)), ((0, -.002, z0), .021, (1, 1.2)), ((.027, .007, z0), .0115, (1.55, .85)), ((-.027, .007, z0), .0115, (1.55, .85)), ((.013, -.031, z0), .0125, (.85, 1.5)), ((-.013, -.031, z0), .0125, (.85, 1.5))]
        def whole(x, y, z):
            e = None
            for q, r, (sx, sy) in E: v = ell(x, y, z, q, (r * sx, r * sy, r * t)); e = v if e is None else smin(e, v, .009)
            return smax(e, -z, .002) - .0004 * noise(x, y, z, 110)
        def top(px, py):   # the height of its top there
            z = np.linspace(.001, .020, 120); d = whole(np.full(120, px), np.full(120, py), z); return float(z[np.where(d < 0)[0][-1]]) if (d < 0).any() else z0
        box = (-.047, .047, -.052, .049, -.001, .018); rim = lambda x, y: ss(np.hypot(x / .045, y / .050), .55, 1)
    else:
        wob = .030 if kind == 'snick' else .020; top = lambda px, py: H * (1 - .60 * min(1, math.hypot(px, py) / R) ** 2.6)
        cracks = [(k * tau / 7 + rnd.uniform(-.25, .25), rnd.uniform(.004, .010), rnd.uniform(.026, .037)) for k in range(7)]
        def whole(x, y, z):
            q, th = np.hypot(x, y), np.arctan2(y, x); r = R * (1 + wob * (.6 * np.sin(3 * th + 1) + .5 * np.sin(5 * th + .4) + .35 * np.sin(8 * th + 2)))
            e = smax(smax(z - H * (1 - .60 * np.clip(q / R, 0, 1.2) ** 2.6), q - r, .0075), -z, .0030) - .0007 * noise(x, y, z, 75) - .0003 * noise(x, y, z, 210)
            return e + .0024 * crack(x, y, z) if kind == 'snick' else e
        def crack(x, y, z):   # the crinkle: it splits as it bakes, from near the middle outward
            q, th = np.hypot(x, y), np.arctan2(y, x); out = np.zeros(x.shape)
            for a_, q0, q1 in cracks: w = np.angle(np.exp(1j * (th - a_ - .09 * np.sin(q * 260 + a_ * 5)))); out = np.maximum(out, np.exp(-(w * q / .0010) ** 2) * ss(q, q0, q0 + .004) * (1 - ss(q, q1 - .006, q1)))
            return out * ss(z, .004, .006)
        box = (-.049, .049, -.049, .049, -.001, .018); rim = lambda x, y: ss(np.hypot(x, y) / R, .62, 1.0)
    def tone(x, y, z):
        k = mix(lumpy(crust, brown_, .30, 65)(x, y, z), brown_, .55 * rim(x, y) + .45 * (1 - ss(z, 0, .004)))
        if kind == 'snick': k = mix(mix(k, 0x8E5228, .55 * (noise(x, y, z, 330) > .50) * (z > .004)), inside, .65 * crack(x, y, z))
        if kind == 'sugar': k = mix(k, 0xFFFFFF, .75 * (noise(x, y, z, 420) > .62) * (z > .004))
        if not n: return k
        deep = ss(-whole(x, y, z), .0010, .0022); crumb = mix(mix(paint(len(x), inside), crust, .40 * ss(noise(x, y, z, 240), .1, .8)), brown_, .75 * (noise(x, y, z, 430) > .52)); return k * (1 - deep.reshape(-1, 1)) + crumb * deep.reshape(-1, 1)
    put(whole, tone, box)
    if kind == 'choc':
        spots = [(.002, .004), (.021, .012), (-.019, .015), (.006, .030), (-.008, -.016), (.022, -.014), (-.028, -.006), (-.017, .031), (.006, -.032), (.033, .002), (.016, .022), (-.006, .018)]
        for i, (px, py) in enumerate(spots):   # half sunk in the top, and a few right inside, for the teeth to find
            sunk = i > 8; r = .0052 * rnd.uniform(.85, 1.25); at = (px, py, .0062 if sunk else top(px, py) - r * .30); M_ = rot(rnd.uniform(-25, 25), rnd.uniform(-25, 25), rnd.uniform(0, 90))
            def d(x, y, z, at=at, r=r, M_=M_): q = [M_[0, j] * (x - at[0]) + M_[1, j] * (y - at[1]) + M_[2, j] * (z - at[2]) for j in range(3)]; return rbox(q[0], q[1], q[2], (0, 0, 0), (r, r * .82, r * .66), r * .42)
            m = r * 1.5; put(d, lumpy(0x4A2A18, 0x2C170C, .5, 160), (at[0] - m, at[0] + m, at[1] - m, at[1] + m, at[2] - m, at[2] + m), .0006, .0006)
    elif kind == 'sugar':
        for i in range(22):
            q, th = R * .84 * math.sqrt((i + .5) / 22), i * 2.39996 + rnd.uniform(-.3, .3); px, py, b = q * math.cos(th), q * math.sin(th), rnd.uniform(0, pi); z = top(px, py) + .0004; v = (.0034 * math.cos(b), .0034 * math.sin(b))
            d, bx_ = cookie_line([(px - v[0], py - v[1], z), (px + v[0], py + v[1], z)], .00135); h = (0xF2A0B6, 0x95C4E8, 0xF5D677, 0xFFF8EE)[i % 4]; put(d, lambda x, y, z, h=h: paint(len(x), h), bx_, .0004)
    elif kind == 'ginger':
        ice = lambda x, y, z: paint(len(x), 0xFFF8EE)
        def line(pts, r=.0014): d, b = cookie_line([(u, v, top(u, v) + .0004) for u, v in pts], r); put(d, ice, b, .0005)
        for s_ in (-1, 1):
            line([(s_ * .0355 + (k % 2) * s_ * .003, .0135 - k * .0034) for k in range(5)]); line([(s_ * .013 - .0065 + k * .0033, -.041 + (k % 2) * .003) for k in range(5)])
            e = (s_ * .0058, .034); put(lambda x, y, z, e=e, z_=top(*e): ell(x, y, z, (e[0], e[1], z_), (.0025, .0025, .0014)), ice, (e[0] - .003, e[0] + .003, e[1] - .003, e[1] + .003, 0, .020), .0005)
        line([(math.cos(q) * .0068, .0272 - math.sin(q) * .0046) for q in [pi * (.12 + .76 * k / 6) for k in range(7)]], .0012)
        for k, h in enumerate((0xD23A3A, 0x4E9A4E, 0xD23A3A)):
            py = .006 - k * .0095; put(lambda x, y, z, py=py, z_=top(0, py): ell(x, y, z, (0, py, z_ + .0004), (.0035, .0035, .0022)), lumpy(h, h, 0, 50), (-.004, .004, py - .004, py + .004, 0, .020), .0005)
for kind_ in COOKIE:
    for n_ in range(5): prop('cookies', 'Item_cookie_%s%s' % (kind_, '_b%d' % n_ if n_ else ''), .0008)(lambda p, k=kind_, n=n_: cookie(p, k, n))
    def crumb_(p, k=kind_): c = p.part('Crumb' + k.title(), 60); c.P(lambda x, y, z: smin(ell(x, y, z, (-.0014, 0, .0034), (.0034, .0030, .0030)), ell(x, y, z, (.0024, .0012, .0026), (.0026, .0022, .0024)), .0008) - .0009 * noise(x, y, z, 700), lumpy(COOKIE[k][2], COOKIE[k][0], .9, 260), (-.007, .007, -.006, .006, -.001, .009), .0005)
    prop('cookies', 'Item_crumb_%s' % kind_, .0006)(crumb_)


# ================================================================ the room
CALICO = [(0xB4473A, 0xF4E4CC), (0x3F6B7E, 0xDDE8E2), (0xE0A73E, 0x8A4A26), (0x5F7F4C, 0xEFE6C8), (0xEFE2C6, 0xB4473A), (0x7A4A6A, 0xE8CFA8), (0xD98A5A, 0xF7E8CE), (0x34507A, 0xE4B95C)]
@prop('room', 'Up_quiltstack', .0026)
def quiltstack(p):   # three quilts folded in a low willow basket, a sprig of lavender on top
    c = p.part('Basket', 2600, .0030); basket(c, (0, 0, 0), .246, .176, .072, rows=4, n=34, wall=.012, flare=.10)
    for s in (1, -1): c.line([(s * .236, -.045, .060), (s * .252, -.034, .092), (s * .254, 0, .104), (s * .252, .034, .092), (s * .236, .045, .060)], .0085, lumpy(STRAW, STRAW_D, .6, 200))
    c = p.part('Quilts', 3600, .0024)
    quilt(c, (0, 0, .071), .400, .270, .090, 3, patchwork(.066, [(0x34507A, 0xE8E0CC), (0xE9DFC8, 0x34507A), (0x6C8FA8, 0xF2EAD6), (0xB9C8C4, 0x34507A)], 3, top=.090), stripes(0x34507A, 0xE8E0CC, .030, 0, .8), .066, 1)
    quilt(c, (.006, .004, .160), .388, .260, .074, 3, patchwork(.055, [(0x5F7F4C, 0xF2E8CC), (0xF0E4C6, 0x5F7F4C), (0xE0A73E, 0x9A5A22), (0x8AA06A, 0xF6EFD8)], 8, top=.074), 0xF0E4C6, .055, 2)
    quilt(c, (-.004, -.002, .233), .376, .254, .078, 3, patchwork(.0625, CALICO, 5, top=.078), lumpy(0xB4473A, 0x86302A, .4, 40), .0625, 4)
@prop('room', 'Item_quiltbundle', .0021)
def quiltbundle(p):   # the one you bring a cold guest: red tartan with a cream wool back
    def tartan(x, y, z):
        s = .060; u, v = np.abs(((x / s) % 1) - .5), np.abs((((y - z) / s) % 1) - .5); q = lumpy(0xB92C2E, 0x92201F, .35, 60)(x, y, z)
        q = mix(q, 0x241A1C, .52 * ss(.17 - u, 0, .02) + .0); q = mix(q, 0x241A1C, .52 * ss(.17 - v, 0, .02)); return mix(q, 0xF0C860, .75 * ((np.abs(u - .34) < .022) | (np.abs(v - .34) < .022)))
    c = p.part('Quilt', 2400); quilt(c, (0, 0, -.021), .352, .212, .106, 4, tartan, lumpy(0xF1E6D0, 0xD6C4A2, .4, 60), .070, 1)
def picture_frame(c, w, h, m, deep=.034, seed=0):
    """A carved walnut frame round an opening w x h: a rolled outer edge, a gilt bead inside, oak leaves at the corners. Its back on y 0."""
    def d(x, y, z):
        u, v = np.abs(x) - w / 2, np.abs(z) - h / 2; e = np.maximum(u, v); t = e / m; prof = np.interp(t, [0, .12, .30, .55, .80, 1], [.55, .62, .50, .74, 1.0, .72]) * deep
        return smax(smax(-e, e - m, .004), np.maximum(-y - prof, y), .004)
    c.P(d, lambda x, y, z: np.where((np.abs(x) / w > np.abs(z) / h)[:, None], walnut(2)(x, y, z), walnut(0)(x, y, z)), (-w / 2 - m, w / 2 + m, -deep - .004, 0, -h / 2 - m, h / 2 + m))
    def bead(x, y, z): u, v = np.abs(x) - w / 2 - m * .16, np.abs(z) - h / 2 - m * .16; e = np.maximum(u, v); s = np.where(u > v, z, x); return np.hypot(e, y + deep * .60) - .0040 - .0016 * np.sin(s * 420)
    c.P(bead, lumpy(0xE0B455, 0xA97A2A, .5, 90), (-w / 2 - m * .5, w / 2 + m * .5, -deep, 0, -h / 2 - m * .5, h / 2 + m * .5), .0015)
    for sx in (1, -1):
        for sz in (1, -1):
            q = np.array([sx * (w / 2 + m * .62), -deep * .94, sz * (h / 2 + m * .62)]); c.ball(q, (.0095, .0060, .0095), 0xE4BC60, .002)
            for a in (0, 1): L = .030; e = q + np.array([-sx * L * (1 - a), 0, -sz * L * a]); c.ball((q + e) / 2 + np.array([-sx * .005 * (1 - a), 0, -sz * .005 * a]), (.0155 if not a else .0062, .0045, .0062 if not a else .0155), lumpy(0xD2A146, 0x966A20, .5, 120), .002)
def hang_cord(c, w, z0, z1):   # a cord up to its nail
    for s in (1, -1): c.line([(s * w, -.005, z0), (s * w * .5, -.006, z0 + (z1 - z0) * .52), (0, -.007, z1 - .006)], .0026, stripes(0xC9A974, 0x8E6E3C, .008, 0))
    c.rod((0, .004, z1 - .004), (0, -.018, z1), .0032, BRASS); c.ball((0, -.020, z1), (.0072, .0038, .0072), 0xE0B455)
def tree2(u, v, x, y, h, w):   # a painted pine: how far in (u, v) is, base (x, y)
    t = (v - y) / h; saw = 1 - (t * 4.2 % 1) * .42; return (np.abs(u - x) < w * (1 - t) * saw) & (t > 0) & (t < 1)
def strokes(u, v, f=60.0): return np.sin(u * f + 5 * np.sin(v * f * .35)) * np.sin(v * f * 1.7 + 3 * np.sin(u * f * .3))   # the brush
def ridge(u, base, amp, f, s): return base + amp * (.5 * np.sin(u * f + s) + .3 * np.sin(u * f * 2.3 + s * 2) + .2 * np.abs(np.sin(u * f * 4.1 + s)))
def ramp(t, stops):
    C = np.array([rgb(h) for _, h in stops]); T = [a for a, _ in stops]; return np.stack([np.interp(t, T, C[:, i]) for i in range(3)], 1)
def lake(u, v, w, h):   # morning: snowy peaks over a still lake, a red cabin, a canoe (u, v from the middle, metres)
    a, b = u / w + .5, v / h + .5; n = strokes(a, b); c = ramp(b + .02 * n, [(.45, 0xF6D9B0), (.62, 0xBFD6DE), (1, 0x6E9CC0)])
    far = ridge(a, .74, .13, 7, 1.2); c = np.where((b < far)[:, None], mix(paint(len(a), 0x8CA6BE), 0xFFFFFF, ss(b - far + .10 + .03 * np.sin(a * 60), 0, .02)), c)
    near = ridge(a, .60, .07, 11, 4.0); c = np.where((b < near)[:, None], mix(paint(len(a), 0x4F7282), 0x3A5A62, .5 + .5 * n), c)
    shore = .43; wat = b < shore; m = 2 * shore - b; c = np.where(wat[:, None], ramp(b + .02 * n, [(0, 0x2E5F78), (.25, 0x5F96A8), (.43, 0xD3DEC8)]), c); c = np.where((wat & (m < near) & (m > shore))[:, None], mix(c, 0x466C78, .55), c); c = mix(c, 0xF4F1DC, .5 * wat * (np.sin(b * 190 + 3 * np.sin(a * 14)) > .86))
    for x, y, s in ((.10, .40, .30), (.17, .41, .22), (.05, .38, .24), (.88, .39, .36), (.95, .40, .27), (.80, .41, .20)): c = np.where(tree2(a, b, x, y, s, .042 * s / .3)[:, None], mix(paint(len(a), 0x2F5A45), 0x4F8058, .5 + .5 * n), c)
    q = (np.abs(a - .67) < .050) & (b > .415) & (b < .495); c = np.where(q[:, None], paint(len(a), 0xB24634), c); r = (b > .485) & (b < .555) & (np.abs(a - .67) < .066 * (.555 - b) / .07); c = np.where(r[:, None], paint(len(a), 0xFBFAF4), c); c = np.where(((np.abs(a - .655) < .010) & (np.abs(b - .455) < .018))[:, None], paint(len(a), 0xFFD978), c)
    k = np.abs(a - .38) / .085; boat = (k < 1) & (b > .205 + .030 * k ** 4) & (b < .238 + .034 * k ** 3); c = np.where(boat[:, None], paint(len(a), 0xC8763A), c); c = np.where(((k < .95) & (np.abs(b - .190) < .010))[:, None], mix(c, 0x24485A, .5), c)
    return c * (1 + .07 * n)[:, None]
def dusk(u, v, w, h):   # evening: a pink sky, a fox on the ridge under the first star, a lit village below
    a, b = u / w + .5, v / h + .5; n = strokes(a, b); c = ramp(b + .025 * n, [(.38, 0xF8C27E), (.55, 0xE8846E), (.78, 0x8A5688), (1, 0x3E3A6E)])
    sun = np.hypot((a - .30) * w / h, b - .50); c = mix(c, 0xFFE9A8, 1 - ss(sun, .085, .10)); c = mix(c, 0xFFD08A, .5 * (1 - ss(sun, .10, .26)))
    for x, y in ((.62, .90), (.78, .80), (.50, .84), (.90, .92), (.12, .90), (.40, .94)): c = mix(c, 0xFFF6D8, 1 - ss(np.hypot((a - x) * w / h, b - y), .006, .012))
    far = ridge(a, .52, .08, 8, 2.0); c = np.where((b < far)[:, None], mix(paint(len(a), 0x7C5C8C), 0xE6B8C8, ss(b - far + .06, 0, .03)), c)
    mid = ridge(a, .34, .05, 6, .4); c = np.where((b < mid)[:, None], mix(paint(len(a), 0xC4B4D4), 0xE8DCEA, .5 + .5 * n), c)
    for x, y, s in ((.55, .26, .11), (.63, .23, .10), (.71, .27, .12), (.47, .23, .09)):
        q = (np.abs(a - x) < s * .30) & (b > y) & (b < y + s * .55); c = np.where(q[:, None], paint(len(a), 0x6A4238), c); r = (b > y + s * .5) & (b < y + s) & (np.abs(a - x) < s * .42 * (y + s - b) / (s * .5)); c = np.where(r[:, None], paint(len(a), 0xF4EEF4), c); c = np.where(((np.abs(a - x) < s * .09) & (np.abs(b - y - s * .28) < s * .12))[:, None], paint(len(a), 0xFFD25E), c)
    for x, y, s in ((.88, .10, .46), (.96, .06, .52), (.80, .08, .30), (.08, .10, .34), (.02, .06, .44)): c = np.where(tree2(a, b, x, y, s, .05 * s / .3)[:, None], mix(paint(len(a), 0x2C3350), 0x46507A, .5 + .5 * n), c)
    hill = .17 + .05 * np.sin(a * 5 + 1); c = np.where((b < hill)[:, None], mix(paint(len(a), 0xEFE4EE), 0xB9A4C8, .4 + .4 * n), c)
    X, Y = (a - .27) * w / h, b - .185; fox = np.minimum.reduce([np.hypot(X / 1.7, Y - .035) - .030, np.hypot(X + .062, Y - .075) - .024, np.hypot((X - .085 - .5 * (Y - .03)) / 1.0, (Y - .045) / 1.7) - .022]); ear = (np.abs(X + .070) < .016 * (.118 - Y) / .03) & (Y > .088) & (Y < .118) | (np.abs(X + .050) < .014 * (.114 - Y) / .03) & (Y > .088) & (Y < .114); legs = (np.minimum(np.abs(X + .030), np.abs(X - .032)) < .008) & (Y > -.03) & (Y < .03)
    c = np.where(((fox < 0) | ear | legs)[:, None], paint(len(a), 0xD0622A), c); return np.where((np.hypot((X - .098) / 1.0, Y - .078) < .016)[:, None], paint(len(a), 0xFFF4E4), c) * (1 + .06 * n)[:, None]
def the_inn(u, v, w, h):   # Inge's picture: this inn on a starry night, its windows lit, the lights in the sky
    a, b = u / w + .5, v / h + .5; n = strokes(a, b); c = ramp(b + .02 * n, [(.35, 0x4E7494), (.65, 0x24406B), (1, 0x101C3C)])
    for i in range(3): e = .80 + .07 * i - .10 * np.sin(a * 5 + i * 1.3); c = mix(c, (0x6FE0A8, 0x58C8B8, 0x8A8AD8)[i], .55 * np.exp(-np.abs(b - e) / .040) * (.6 + .4 * np.sin(a * 60 + 4 * np.sin(a * 9))))
    rs = np.random.default_rng(7)
    for x, y, r in zip(rs.random(34), .55 + .45 * rs.random(34), .003 + .005 * rs.random(34)): c = mix(c, 0xFFF4D0, 1 - ss(np.hypot((a - x) * w / h, b - y), r, r * 1.8))
    moon = np.hypot((a - .84) * w / h, b - .84); c = mix(c, 0xFFF0C4, (1 - ss(moon, .048, .056)) * ss(np.hypot((a - .865) * w / h, b - .855), .038, .050))
    c = np.where((b < ridge(a, .50, .09, 8, .5))[:, None], mix(paint(len(a), 0x5F7898), 0xC8D8EA, .35 + .3 * n), c)
    for x, y, s in ((.07, .30, .42), (.16, .33, .30), (.93, .30, .46), (.84, .33, .32), (.25, .35, .22), (.76, .35, .20)): t = tree2(a, b, x, y, s, .05 * s / .3); c = np.where(t[:, None], mix(paint(len(a), 0x24483F), 0xDCE8F2, .75 * (np.sin((b - y) / s * 26) > .55)), c)
    c = np.where((b < .33 + .02 * np.sin(a * 9))[:, None], mix(paint(len(a), 0xDDE8F4), 0xA9C0DC, .4 + .4 * n), c)
    q = (np.abs(a - .50) < .185) & (b > .27) & (b < .50); c = np.where(q[:, None], mix(paint(len(a), 0x7E4A2A), 0x4E2B18, .8 * (np.sin(b * 150) > .55)), c); r = (b > .485) & (b < .70) & (np.abs(a - .50) < .235 * (.72 - b) / .235); c = np.where(r[:, None], mix(paint(len(a), 0xF6FAFE), 0xBFD2E8, .3 + .3 * n), c)
    chim = (np.abs(a - .61) < .020) & (b > .58) & (b < .72); c = np.where(chim[:, None], paint(len(a), 0x7A6A64), c); c = mix(c, 0xE8EEF4, .6 * (np.exp(-((a - .625 - .05 * np.sin((b - .7) * 22)) / .016) ** 2) * (b > .72) * (b < .93)))
    for x in (.40, .60): e = np.maximum(np.abs(a - x) / .038, np.abs(b - .385) / .052); c = mix(c, 0xFFC860, .5 * (1 - ss(e, 1, 2.2)) * q); c = np.where(((e < 1) & (np.abs(a - x) > .004) & (np.abs(b - .385) > .006))[:, None], paint(len(a), 0xFFDF82), c)
    c = np.where(((np.abs(a - .50) < .030) & (b > .27) & (b < .43))[:, None], paint(len(a), 0xA03A2C), c); path = (b < .27) & (np.abs(a - .50 - .10 * np.sin((.27 - b) * 8)) < .022 + .12 * (.27 - b)); return np.where(path[:, None], mix(paint(len(a), 0xFFE2A8), 0xE6C8A0, .4 + .4 * n), c) * (1 + .06 * n)[:, None]
def canvas(c, w, h, y, pic, z=0.0):   # the paint stands on it in strokes
    c.P(lambda x, yy, zz: smax(np.abs(yy - y) - .0030 - .0011 * strokes(x / w + .5, (zz - z) / h + .5, 60), np.maximum(np.abs(x) - w / 2, np.abs(zz - z) - h / 2), .001), lambda x, yy, zz: pic(x, zz - z, w, h), (-w / 2, w / 2, y - .005, y + .005, z - h / 2, z + h / 2))
def small_painting(p, pic):
    c = p.part('Frame', 2600, .0022); picture_frame(c, .480, .320, .066); hang_cord(c, .210, .180, .330)
    c = p.part('DecorCanvas', 260, .0022); canvas(c, .492, .332, -.0150, pic)
@prop('room', 'Decor_frame', .0022)
def frame_lake(p): small_painting(p, lake)
@prop('room', 'Decor_frame2', .0022)
def frame_dusk(p): small_painting(p, dusk)
@prop('room', 'Prop_painting', .0026)
def painting(p):
    c = p.part('Frame', 2600)
    with c.at((0, 0, -.360)): picture_frame(c, .620, .420, .058, .038)
    hang_cord(c, .250, -.112, 0); c.box((0, -.034, -.6200), (.128, .008, .026), lumpy(0xE0B455, 0xA97A2A, .5, 90), .003); c.text('INGE', (0, -.0385, -.6070), .0125, 0x4A2E18, .0012)
    c = p.part('PaintingCanvas', 320); canvas(c, .632, .432, -.0150, the_inn, -.360)
@prop('room', 'Decor_spices', .0021)
def spices(p):
    c = p.part('Rack', 3400); H = [(-.280, 0), (.280, 0), (.280, .372), (.262, .392), (.225, .396), (.200, .412), (.150, .448), (.080, .462), (.040, .478), (-.040, .478), (-.080, .462), (-.150, .448), (-.200, .412), (-.225, .396), (-.262, .392), (-.280, .372)]
    c.slab(H, .014, oak(0), (0, -.007, 0), .004)
    for s in (1, -1): c.P(lambda x, y, z, s=s: smax(poly2(-y, z, np.array([(0, 0), (.098, 0), (.098, .050), (.070, .110), (.074, .190), (.098, .250), (.098, .310), (.052, .372), (0, .372)])) - .002, np.abs(x - s * .272) - .008, .003), oak(2), (s * .272 - .010, s * .272 + .010, -.102, .002, 0, .376))
    for z in (0, .244): c.box((0, -.050, z), (.540, .100, .012), oak(0), .003); c.rod((-.266, -.092, z + .050), (.266, -.092, z + .050), .0062, walnut(0))
    c.torus((0, -.016, .430), .017, .0040, IRON, axis=1); c.ball((0, -.018, .449), (.008, .006, .008), IRON)
    kinds = [(0xB5522A, 0x7E3216, 'cork'), (0xD9A93A, 0xA87A1E, 'tin'), (0x6B8A48, 0x445E2C, 'cork'), (0x5A3624, 0x38200F, 'cloth'), (0xC23A28, 0x8E2418, 'tin'), (0x8A5A38, 0x5E3A20, 'cloth'), (0x8FA466, 0x5E7440, 'tin'), (0xE4C98E, 0xB89654, 'cork'), (0x3A2A24, 0x201410, 'cloth'), (0xC77A3A, 0x935222, 'cork')]
    j = p.part('Jars', 4200, .0017)
    for i, (h, dk, lid) in enumerate(kinds):
        x, z = -.208 + (i % 5) * .104, .0115 + .244 * (i // 5); r = .0265
        with j.at((x, -.055, z)):
            tall = .078 + .008 * ((i * 3) % 3 == 0); j.lathe([(0, .001), (r - .003, .001), (r, .005), (r, tall - .016), (r * .78, tall - .004), (r * .78, tall), (0, tall)], lambda x, y, z, h=h, dk=dk, tall=tall: mix(mix(paint(len(x), h), dk, .8 * ss(noise(x, y, z, 420), 0, .7)), 0xE6F0EC, .82 * ss(z, tall - .024, tall - .019) + .22 * bump(np.arctan2(y, x), -2.2, .16)), r=.0012)
            if lid == 'cork': j.cyl((0, 0, tall - .002), r * .70, .016, lumpy(0xC89B66, 0x966A3A, .6, 220), .002)
            elif lid == 'tin': j.cyl((0, 0, tall - .003), r * .90, .014, lumpy(0xC9C6BC, 0x918E86, .4, 60), .002)
            else: j.P(lambda x, y, z, tall=tall: smin(ell(x, y, z, (0, 0, tall), (r * .92, r * .92, .010)), np.hypot(np.hypot(x, y) - r * .98 - .0016 * np.sin(np.arctan2(y, x) * 10), (z - tall + .011) / 1.8) - .0022, .006), dots(0xB4473A if i % 2 else 0x3F6388, 0xF6EBD6, .008, .28, (0, 1)), (-r - .006, r + .006, -r - .006, r + .006, tall - .018, tall + .012)); j.torus((0, 0, tall - .006), r * .84, .0014, 0xE2CDA0)
            wrap_label(j, r + .0006, .034, .034, .024, 0xF6EBD2, .0011); wrap_label(j, r + .0014, .0375, .022, .0028, dk, .0008); wrap_label(j, r + .0014, .0310, .015, .0022, dk, .0008)
@prop('room', 'Decor_books', .0021)
def books(p):
    c = p.part('Shelf', 1700, .0026); c.box((0, -.100, 0), (.660, .200, .028), walnut(0), .006); c.box((0, -.194, .024), (.660, .012, .016), walnut(0), .004)
    for s in (1, -1): c.P(lambda x, y, z, s=s: smax(smax(poly2(-y, z, np.array([(0, -.160), (.022, -.160), (.030, -.120), (.070, -.070), (.140, -.034), (.178, -.026), (.178, .002), (0, .002)])) - .002, -(np.hypot(-y - .052, z + .046) - .019), .003), np.abs(x - s * .242) - .011, .003), walnut(2), (s * .242 - .014, s * .242 + .014, -.184, .002, -.164, .004))
    c = p.part('Books', 5200)
    cols = [(0x9A3A30, 0x6E241E), (0x3E6249, 0x284432), (0x33527A, 0x1E3450), (0xCB9438, 0x96681E), (0x6E4A7C, 0x4A2F56), (0xAC5C30, 0x7C3C1C), (0x26324E, 0x161E32), (0x8E3B4A, 0x64232F), (0xE2D3AE, 0xB49E70), (0x4E7A78, 0x2F5250)]
    def book(x, w, h, dp, k, lean=0.0, bands=2, mark=0):   # its spine to the front, the pages showing at the top
        a, b = cols[k]; y0 = -.176 + (.156 - dp) * .35
        with c.at((x, 0, .0285), ay=lean):
            c.P(lambda x, y, z: smax(smax(np.abs(x) - w / 2 + .0035, np.maximum(-(y - y0 - .006), y - y0 - dp + .005), .002), np.abs(z - h / 2) - h / 2 + .0045, .001), lambda x, y, z: mix(paint(len(x), 0xF3E8CE), 0xC9B48A, .7 * (np.sin(x * 2600) > .2)), (-w / 2, w / 2, y0, y0 + dp, 0, h))
            lt = lumpy(a, b, .5, 55); c.P(lambda x, y, z: np.minimum(smax(np.abs(np.abs(x) - w / 2 + .0016) - .0018, np.maximum(-(y - y0 - .004), y - y0 - dp), .001), smax(np.abs(np.hypot(x, (y - y0 - .010) / .75) - w / 2 + .0012) - .0018, y - y0 - .009, .001)) + 9 * np.maximum(np.abs(z - h / 2) - h / 2, 0), lt, (-w / 2 - .003, w / 2 + .003, y0 - .012, y0 + dp, 0, h), .0012)
            fy = y0 + .010 - .75 * w / 2
            for q in ([.16, .80] if bands == 2 else [.12, .30, .70, .88]): c.P(lambda x, y, z, q=q: np.hypot(np.hypot(x, (y - y0 - .010) / .75) - w / 2 - .0006, (z - h * q) / 1.4) - .0019 + 9 * np.maximum(y - y0 - .006, 0), 0xE0B455, (-w / 2 - .004, w / 2 + .004, fy - .004, y0 + .007, h * q - .004, h * q + .004), .0008)
            if mark == 1: c.ball((0, fy, h * .56), (w * .24, .0018, w * .24), 0xE0B455, .0008)
            elif mark == 2: c.box((0, fy + .001, h * .48), (w * .62, .0044, h * .16), 0xF3E8CE, .0014)
            elif mark == 3:
                for i in range(3): c.ball((0, fy, h * (.42 + .08 * i)), (w * .16, .0016, w * .16), 0xE0B455, .0008)
    x = -.312
    for i, (w, h, dp, k) in enumerate(((.036, .200, .150, 0), (.031, .172, .138, 1), (.040, .212, .132, 2), (.028, .156, .150, 3), (.037, .190, .138, 4), (.030, .178, .126, 5), (.046, .206, .150, 6), (.031, .166, .138, 7), (.039, .186, .134, 9))): book(x + w / 2, w, h, dp, k, 0, 2 + 2 * (i % 3 == 0), (1, 0, 2, 3, 1, 0, 2, 0, 1)[i]); x += w + .0022
    book(x + .034, .032, .176, .138, 8, 10.5, 2, 1)
    for i, (w, h, k) in enumerate(((.032, .170, 0), (.028, .158, 2), (.024, .142, 3))):   # three lying down with a candle on them
        with c.at((.232 + .004 * i, 0, .0285 + (0, .0325, .0610)[i]), az=(4, -5, 3)[i]):
            y0 = -.170 + .006 * i; dp = .134 - .010 * i; a, b = cols[k]; c.box((0, y0 + dp / 2 + .004, .0035), (h - .008, dp - .008, w - .007), lambda x, y, z: mix(paint(len(x), 0xF3E8CE), 0xC9B48A, .7 * (np.sin(z * 2600) > .2)), .001)
            for z in (0, w - .0038): c.box((0, y0 + dp / 2, z), (h, dp, .0038), lumpy(a, b, .5, 55), .0016)
            c.P(lambda x, y, z, y0=y0, w=w, h=h: smax(np.abs(np.hypot((y - y0 - .006) / .75, z - w / 2) - w / 2 + .0016) - .0018, np.maximum(y - y0 - .006, np.abs(x) - h / 2), .001), lumpy(a, b, .5, 55), (-h / 2, h / 2, y0 - .008, y0 + .008, 0, w));
            for q in (-.32, .32): c.P(lambda x, y, z, q=q, y0=y0, w=w, h=h: np.hypot(np.hypot((y - y0 - .006) / .75, z - w / 2) - w / 2 - .0004, x - h * q) - .0018 + 9 * np.maximum(y - y0 - .004, 0), 0xE0B455, (h * q - .004, h * q + .004, y0 - .010, y0 + .006, 0, w), .0008)
    k = p.part('Candle', 700, .0016)
    with k.at((.240, -.104, .1145)):
        k.lathe([(0, .001), (.026, .001), (.031, .006), (.029, .008), (.018, .005), (0, .005)], lumpy(0xDCAE50, 0xA27628, .5, 70), r=.0014); k.torus((.034, 0, .008), .0080, .0020, 0xDCAE50, axis=1)
        k.cyl((0, 0, .004), .0125, .048, lumpy(0xF8EDD4, 0xE4D0A6, .4, 70), .003); k.line([(.010, -.008, .050), (.0125, -.009, .038), (.0130, -.0095, .026)], .0030, 0xF8EDD4, .0022); k.rod((0, 0, .050), (.001, 0, .0585), .0011, 0x2A201A)
def pot(c, prof, col, soil_z, soil_r):
    c.lathe(prof, col, r=.003); c.P(lambda x, y, z: smax(np.hypot(x, y) - soil_r, np.abs(z - soil_z) - .010 - .0025 * noise(x, y, z, 130), .003), lumpy(0x4A3020, 0x2A190E, .7, 170), (-soil_r, soil_r, -soil_r, soil_r, soil_z - .012, soil_z + .015))
@prop('room', 'Decor_plantTall', .0040)
def plant_tall(p):   # a rubber plant: broad, glossy, a red bud at each tip
    c = p.part('Pot', 1300, .0035); terra = lambda x, y, z: mix(lumpy(0xC06C42, 0x8E4628, .45, 24)(x, y, z), 0xE6C6A6, .30 * ss(noise(x, y, z, 14), .35, 1))
    pot(c, [(0, .020), (.108, .020), (.118, .028), (.140, .196), (.158, .200), (.161, .252), (.150, .258), (.136, .252), (.130, .200), (0, .190)], terra, .234, .134)
    c.lathe([(0, .001), (.130, .001), (.152, .014), (.154, .026), (.146, .026), (.134, .014), (0, .012)], terra, r=.003)
    for i in range(16): a = i * 2.4; r = .035 + .085 * ((i * 7) % 10) / 10; c.ball((r * math.cos(a), r * math.sin(a), .245), (.014, .010, .008), grain(0x8A5C38, 0x5A3820, 0), .002)
    g = p.part('Leaves', 6500, .0034); rs = random_.Random(4)
    for s, (lean, az, H) in enumerate(((.03, 40, .92), (.12, 160, .72), (.13, 285, .78), (.10, 30, .56))):
        a = math.radians(az); T = curve([(.02 * math.cos(a), .02 * math.sin(a), .235), (lean * .45 * math.cos(a), lean * .45 * math.sin(a), .235 + (H - .235) * .5), (lean * math.cos(a), lean * math.sin(a), H)], 10)
        g.line(T[::5], .0105, grain(0x7A5A3A, 0x523A22, 2), .0065); n = 9 - 2 * (s > 1) + (s == 0) * 2
        for i in range(n):
            t = .26 + .74 * (i + .5) / n; q = T[int(t * (len(T) - 1))]; yaw = az + i * 137.5 + rs.uniform(-12, 12); L = .205 * (1.0 - .32 * t) * rs.uniform(.92, 1.08); up = 12 + 42 * t
            k = rs.random(); y = math.radians(yaw); b = q + np.array([math.cos(y) * .030, math.sin(y) * .030, .014]); g.rod(q, b, .0038, 0x7E9A4A); leaf(g, b, yaw, up, L, L * .30, 0x3F7A45 if k < .6 else 0x5A9450, 0x214E2E, .30, .0042)
        g.line([T[-1], T[-1] + np.array([.004, 0, .030]), T[-1] + np.array([.010 * math.cos(a), .010 * math.sin(a), .066])], .0085, 0xB0523A, .0022)
@prop('room', 'Decor_plantSmall', .0021)
def plant_small(p):   # a pothos: heart leaves splashed with gold, tumbling out of a blue glazed pot
    c = p.part('Pot', 900); glaze = lambda x, y, z: mix(mix(lumpy(0x5E8CA4, 0x3A6078, .5, 40)(x, y, z), 0xE9DFC6, .92 * ss(z + .006 * np.sin(np.arctan2(y, x) * 5), .108, .114)), 0xA4714A, .9 * ss(-z, -.022, -.014))
    pot(c, [(0, .012), (.062, .012), (.070, .018), (.092, .060), (.097, .100), (.094, .140), (.098, .150), (.090, .153), (.086, .140), (.086, .110), (0, .110)], glaze, .134, .087)
    c.lathe([(0, .001), (.090, .001), (.112, .010), (.114, .019), (.107, .019), (.092, .010), (0, .009)], glaze, r=.0022)
    g = p.part('Leaves', 4600, .0019); rs = random_.Random(9)
    def heart(q, yaw, pitch, L, gold):
        y = math.radians(yaw); leaf(g, q, yaw, pitch, L, L * .46, 0xA9BE58 if gold else 0x4F8F46, 0x3E7236 if gold else 0x2C5E30, .42, .0024, heart=1)
    for i in range(9): a = i * 2.4; r = .030 + .012 * (i % 3); q = (r * math.cos(a), r * math.sin(a), .170 + .006 * (i % 4)); g.line([(r * .4 * math.cos(a), r * .4 * math.sin(a), .138), q], .0024, 0x6E9440); heart(q, math.degrees(a), 30 + 6 * (i % 3), .056 + .006 * (i % 3), i % 4 == 0)
    for k, a0 in enumerate((.3, 1.7, 2.9, 4.1, 5.3)):   # the vines, over the rim and down
        end = (.045, .028, .060, .022, .040)[k]; V = curve([(.05 * math.cos(a0), .05 * math.sin(a0), .146), (.092 * math.cos(a0), .092 * math.sin(a0), .164), (.112 * math.cos(a0 + .1), .112 * math.sin(a0 + .1), .126), (.110 * math.cos(a0 + .25), .110 * math.sin(a0 + .25), end)], 8); g.line(V[::4], .0024, 0x6E9440)
        for i, j in enumerate(range(6, len(V), 5)): q = V[j]; heart(q, math.degrees(a0) + (38 if i % 2 else -38) + rs.uniform(-8, 8), 14 - 10 * i, .048 - .004 * i, (i + k) % 3 == 0)
@prop('room', 'Item_coat', .0030)
def coat(p):   # it hangs on the wall with its buttons to the room (+Y here)
    c = p.part('Coat', 5200); wool = lambda x, y, z: mix(lumpy(0x9A4034, 0x6E2A22, .45, 24)(x, y, z), 0xC0685A, .16 * (noise(x, y, z, 190) > .35)); fleece = lumpy(0xF1E5CC, 0xCDB78E, .6, 90)
    W = [[-.950, .216, .098], [-.70, .200, .088], [-.45, .180, .080], [-.25, .172, .074], [-.155, .150, .066], [-.105, .092, .056], [-.070, .055, .046]]; Z, Wx, Wy = np.array(W).T; Z0 = -.950
    with c.at((0, -.018, 0), az=180):
        def body(x, y, z):
            w, d = np.interp(z, Z, Wx), np.interp(z, Z, Wy); a = np.arctan2(y, x); f = ss(-z, .30, .95) * (.0100 * np.sin(a * 9 + 1) + .0055 * np.sin(a * 15 + z * 4)); yy = np.where(y > 0, y * 1.35, y)   # flatter at the back, where the wall is
            return smax(smax(((np.abs(x / w) ** 2.4 + np.abs(yy / d) ** 2.4) ** (1 / 2.4) - 1) * np.minimum(w, d) - f, Z0 - z + .004 * np.sin(x * 34), .008), z + .062, .012)
        c.P(body, wool, (-.24, .24, -.118, .090, -.955, -.055))
        for s in (1, -1):
            L = [(s * .128, .000, -.150), (s * .188, -.004, -.240), (s * .214, -.018, -.430), (s * .216, -.040, -.640)]
            c.P(lambda x, y, z, L=curve(L, 5): np.min([cap(x, y, z, L[i], L[i + 1], .050 - .0007 * i, .0493 - .0007 * i) for i in range(len(L) - 1)], 0) - .0030 * np.sin(z * 60 + x * 30) * ss(-z, .18, .4), wool, (min(q[0] for q in L) - .055, max(q[0] for q in L) + .055, -.096, .056, -.695, -.095), .010)
            c.P(lambda x, y, z, s=s: smax(np.abs(np.hypot(x - s * .216, y + .038) - .040) - .0150, np.abs(z + .655) - .026, .012) - .0030 * noise(x, y, z, 120), fleece, (s * .216 - .060, s * .216 + .060, -.098, .022, -.690, -.622))
            c.box((s * .100, -.090, -.735), (.108, .022, .125), wool, .010); c.box((s * .100, -.096, -.632), (.118, .024, .036), wool, .009); c.P(lambda x, y, z, s=s: np.hypot(z + .632 - 0, y + .1075) - .0010 + 9 * np.maximum(np.abs(x - s * .100) - .052, 0), 0xE6C48E, (s * .100 - .055, s * .100 + .055, -.112, -.100, -.636, -.628))
        c.P(lambda x, y, z: smax(np.hypot(np.hypot(x / 1.45, (y + .004) / 1.05) - .056, (z + .094 - .35 * (y + .02)) / 1.35) - .027 - .0036 * noise(x, y, z, 110), -.5, .001), fleece, (-.130, .130, -.110, .100, -.150, -.030), .006)
        c.P(lambda x, y, z: smax(np.abs(x) - .017, np.abs(y + np.interp(z, Z, Wy) + .004 + .004 * 0) - .009, .004), lumpy(0x7E3028, 0x5A1E18, .4, 40), (-.022, .022, -.124, -.040, -.925, -.170))
        for i in range(5):
            z = -.225 - i * .150; y = -np.interp(z, Z, Wy) - .016
            with c.at((.004, y, z), ay=8 * (-1) ** i): c.rod((-.030, 0, 0), (.030, 0, 0), .0078, grain(0xD9B27C, 0x9A7040, 0), .0050); c.rod((0, -.0055, 0), (0, .002, 0), .0040, 0x5A3820); c.line([(-.052, .010, -.006), (-.020, -.004, -.008), (.0, -.006, 0), (-.020, -.004, .008), (-.052, .010, .006)], .0028, 0x5A3820)
    c.line([(-.022, -.006, -.056), (-.012, -.002, -.010), (0, 0, .002), (.012, -.002, -.010), (.022, -.006, -.056)], .0040, 0x5A3820)


# ================================================================ the yard
@prop('yard', 'Prop_feeder', .0046)
def feeder(p):   # a little log house for the birds on a birch post
    c = p.part('Feeder', 5600)
    def birch(x, y, z): q = lumpy(0xEDE6DA, 0xCDC2B0, .4, 18)(x, y, z); a = np.arctan2(y, x); return mix(q, 0x3A322C, .85 * ss(np.sin(z * 42 + 2.2 * np.sin(a * 1.0 + z * 7)) * np.sin(a * 2 + z * 23), .55, .72))
    c.lathe([(0, 0), (.052, 0), (.045, .20), (.042, 1.0), (.045, 1.40), (0, 1.40)], birch, r=.002); c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.012), (.185, .175, .085)) - .008 * noise(x, y, z, 14), snow(), (-.21, .21, -.20, .20, -.02, .090), .020)
    for a in range(4):
        with c.at((0, 0, 0), az=45 + 90 * a): c.rod((.036, 0, 1.24), (.150, 0, 1.395), .015, walnut(0))
    c.box((0, 0, 1.396), (.400, .340, .034), oak(0), .008)
    for s in (1, -1): c.box((0, s * .163, 1.418), (.410, .018, .056), walnut(0), .007); c.box((s * .197, 0, 1.418), (.018, .340, .056), walnut(1), .007)
    c.rod((-.190, -.205, 1.400), (.190, -.205, 1.400), .0100, grain(0xB98A56, 0x7E5830, 0));
    for s in (1, -1): c.rod((s * .15, -.150, 1.400), (s * .15, -.205, 1.400), .0085, WOOD)
    for x in (-.168, .168):
        for y in (-.138, .138): c.rod((x, y, 1.42), (x, y, 1.690), .0135, birch)
    c.P(lambda x, y, z: ell(x, y, z, (0, .006, 1.428), (.165, .125, .048)) - .0035 * np.sin(x * 300 + 2 * np.sin(y * 200)) * np.sin(y * 310), lambda x, y, z: mix(mix(paint(len(x), 0xD9B25C), 0x3E2E22, .85 * (noise(x, y, z, 160) > .30)), 0xF2DFA2, .7 * (noise(x + 3, y, z, 190) > .45)), (-.168, .168, -.130, .140, 1.428, 1.486), .002)
    for s in (1, -1):   # the roof: rows of shingles under snow
        with c.at((0, 0, 1.812), ax=-s * 33.5):
            for i in range(4): c.box((0, s * (.034 + i * .055), -.020 - .004 * i), (.488 - .010 * (i % 2), .066, .016), lambda x, y, z, i=i: mix(grain(0x7A4A30, 0x4C2C1C, 1)(x, y, z), 0x2E1A10, .8 * (np.abs(((x / .061 + .5 * (i % 2)) % 1) - .5) > .46)), .005)
            c.P(lambda x, y, z, s=s: smax(smax(np.abs(x) - .236 - .010 * np.sin(y * 40), np.maximum(-s * y - .004, s * y - .196 - .016 * np.sin(x * 22) - .008 * np.sin(x * 47)), .020), np.abs(z - .012) - .018 - .004 * noise(x, y, z, 26), .018), snow(), (-.250, .250, min(-.010, s * .225), max(.010, s * .225), -.012, .040), .008)
    for s in (1, -1): c.P(lambda x, y, z, s=s: smax(smax(1.682 - z, z - 1.795 + .66 * np.abs(y), .003), np.abs(x - s * .176) - .010, .003), oak(1), (s * .176 - .012, s * .176 + .012, -.17, .17, 1.68, 1.80)); c.P(lambda x, y, z, s=s: np.hypot(np.hypot(y, z - 1.722) - .018, x - s * .188) - .004, walnut(1), (s * .188 - .006, s * .188 + .006, -.024, .024, 1.698, 1.746))
    c.ball((0, 0, 1.835), (.215, .034, .026), snow(), .012)
    c.line([(.110, .168, 1.655), (.110, .186, 1.640), (.110, .186, 1.560)], .0035, 0xC9A974); c.ball((.110, .186, 1.530), (.034, .034, .034), lambda x, y, z: mix(paint(len(x), 0xE9D9B0), 0x6A4A2C, .8 * (noise(x, y, z, 210) > .22)), .002, .003, 120)   # a fat ball on a string
@prop('yard', 'Prop_telescope', .0034)
def telescope(p):   # brass and navy on an oak tripod
    c = p.part('Tripod', 3000); brass = lumpy(0xDDB054, 0xA47A28, .5, 40); wd = grain(0x9A6638, 0x643E20, 2)
    HUB = np.array([0, 0, 1.030]); feet = [(-.352, -.200, 0), (.352, -.200, 0), (0, .408, 0)]
    for q in feet:
        q = np.array(q, float); u = q / np.linalg.norm(q); a, b = HUB + u * .040 - (0, 0, .015), q + (0, 0, .030); m = a + (b - a) * .56; n = np.cross(b - a, (0, 0, 1)); n /= np.linalg.norm(n)
        for s in (1, -1): c.rod(a + n * s * .020, m + n * s * .013, .0115, wd, .0110)
        c.rod(a + (b - a) * .50, b, .0140, wd, .0105); c.rod(m - n * .032, m + n * .032, .0078, brass); c.P(lambda x, y, z, m=m: ell(x, y, z, m, (.026, .026, .030)), brass, (m[0] - .03, m[0] + .03, m[1] - .03, m[1] + .03, m[2] - .03, m[2] + .03)); c.ball(m + n * .036, .0100, 0xE8C470)
        c.rod(b + (0, 0, .024), b - (0, 0, .032), .0150, brass, .0050); c.P(lambda x, y, z, q=q: ell(x, y, z, (q[0], q[1], 0), (.062, .058, .024)), snow(), (q[0] - .065, q[0] + .065, q[1] - .062, q[1] + .062, -.002, .026), .010)
        c.line([a + (b - a) * .60, (HUB * (1, 1, 0) + (b * .28)) * (1, 1, 0) + (0, 0, .415), (0, 0, .430)], .0042, brass)
    c.ball((0, 0, .430), (.020, .020, .014), 0xE8C470); c.lathe([(0, .985), (.046, .985), (.052, 1.000), (.052, 1.030), (.034, 1.044), (.030, 1.075), (0, 1.075)], brass, r=.003)
    for s in (1, -1): c.box((s * .060, 0, 1.050), (.014, .062, .115), brass, .006); c.rod((s * .052, 0, 1.130), (s * .080, 0, 1.130), .017, brass)
    c.box((0, 0, 1.048), (.130, .060, .016), brass, .005); c.rod((.082, 0, 1.130), (.104, 0, 1.130), .0205, lumpy(0xE8C470, 0xB08A34, .5, 60))
    t = p.part('Tube', 3000, .0030)
    with t.at((0, 0, 1.140), ax=90 - 34.4 + 180 - 0):   # its own z runs along the barrel, toward the sky
        pass
    ang = math.atan2(.4937, .7193); t.R = np.array(Matrix.Rotation(pi / 2 - ang, 3, 'X')); t.t = np.array([0, 0, 1.140])   # +z tipped toward -Y
    t.lathe([(0, -.385), (.034, -.385), (.036, -.330), (.044, -.300), (.0455, .395), (0, .395)], lambda x, y, z: mix(lumpy(0x2F416A, 0x1C2A4A, .45, 26)(x, y, z), 0xE0B455, .95 * (np.abs(z - .120) < .0022) + .95 * (np.abs(z - .128) < .0012)), r=.002)
    for z, h in ((-.310, .030), (-.075, .026), (.050, .026), (.275, .026)): t.lathe([(0, z), (.049, z), (.0515, z + .004), (.0515, z + h - .004), (.049, z + h), (0, z + h)], brass, r=.002)
    t.lathe([(.0500, .355), (.0565, .355), (.0590, .362), (.0590, .500), (.0610, .506), (.0560, .512), (.0500, .505)], brass, r=.002); t.lathe([(0, .392), (.0495, .392), (.0495, .432), (.030, .441), (0, .444)], lambda x, y, z: mix(mix(paint(len(x), 0x16283A), 0x5A88A8, ss(.02 - np.hypot(x + .016, y + .012), 0, .02)), 0x2F5570, .5 * ss(np.hypot(x, y), .02, .05)), r=.001)
    t.lathe([(0, -.430), (.020, -.430), (.022, -.424), (.022, -.380), (0, -.380)], brass, r=.002); t.torus((0, 0, -.372), .034, .0060, 0xE8C470)
    for s in (1, -1): t.rod((s * .034, 0, -.345), (s * .056, 0, -.345), .0130, lumpy(0xE8C470, 0xB08A34, .5, 60))   # the focus knobs
    with t.at((0, .080, 0)):   # the finder, over the barrel (+y of the tube's own frame is up)
        t.lathe([(0, -.105), (.0125, -.105), (.0125, .070), (.0170, .085), (.0170, .125), (0, .125)], brass, r=.0015); t.cyl((0, 0, -.128), .0085, .026, INK, .002); t.cyl((0, 0, .1235), .0140, .004, 0x16283A, .001)
        for z in (-.062, .052): t.rod((0, -.038, z), (0, 0, z), .0055, brass); t.torus((0, 0, z), .0150, .0032, 0xE8C470)
    e = p.part('Eyepiece', 600, .0022); e.R, e.t = t.R.copy(), t.t.copy()
    e.lathe([(0, -.438), (.0175, -.438), (.0175, -.428), (0, -.428)], brass, r=.0015)
    q = np.array([0, -.0, -.440]); e.ball(q, (.0215, .0215, .0215), brass); e.rod(q, q + (0, .026, -.036), .0135, brass); e.rod(q + (0, .026, -.036), q + (0, .036, -.050), .0165, INK, .0190)
    p.node('ScopeEye', (0, .393, .845))
@prop('yard', 'Prop_innsign', .0046)
def innsign(p):   # the board under its arm, a lantern's hook at the tip
    c = p.part('Post', 4200); wd = grain(0x7E5030, 0x4E2E1A, 2); iron = lumpy(0x3E3A40, 0x232126, .5, 40)
    c.P(lambda x, y, z: smax(smax(np.maximum(np.abs(x), np.abs(y)) - .060 - .003 * np.sin(z * 9), (np.abs(x) + np.abs(y)) * .7071 - .072, .004), np.maximum(-z, z - 2.30), .006), wd, (-.066, .066, -.066, .066, 0, 2.30)); c.box((0, 0, 2.285), (.156, .156, .040), walnut(0), .012); c.ball((0, 0, 2.340), (.050, .050, .040), walnut(0))
    c.P(lambda x, y, z: smin(ell(x, y, z, (0, 0, 2.352), (.088, .088, .060)), ell(x, y, z, (.012, 0, 2.395), (.052, .052, .040)), .03) - .003 * noise(x, y, z, 30), snow(), (-.096, .096, -.096, .096, 2.300, 2.440), .008); c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.02), (.20, .19, .115)) - .008 * noise(x, y, z, 13), snow(), (-.22, .22, -.21, .21, -.03, .105), .02)
    c.box((.580, 0, 2.040), (1.240, .080, .084), grain(0x7E5030, 0x4E2E1A, 0), .012); c.ball((1.205, 0, 2.082), (.034, .046, .048), walnut(0))
    c.line([(.030, 0, 1.735), (.150, 0, 1.800), (.300, 0, 1.915), (.390, 0, 2.050)], .030, walnut(0), .026); c.torus((.165, 0, 1.935), .052, .0100, iron, axis=1)
    c.P(lambda x, y, z: smax(smax(np.abs(x - .665) - .560 - .010 * np.sin(z * 50), np.abs(y) - .048 - .008 * np.sin(x * 17), .02), np.abs(z - 2.135) - .020 - .009 * np.sin(x * 11 + 1) - .004 * np.sin(x * 29), .018), snow(), (.080, 1.250, -.062, .062, 2.095, 2.180), .008)
    for x in (.330, .770):
        c.torus((x, 0, 2.030), .017, .0052, iron, axis=0)
        for i in range(6): z = 2.004 - i * .032; c.P(lambda x_, y, z_, x=x, z=z, i=i: np.hypot(np.hypot((x_ - x) if i % 2 else y, np.maximum(np.abs(z_ - z) - .012, 0)) - .0105, y if i % 2 else (x_ - x)) - .0040, iron, (x - .018, x + .018, -.018, .018, z - .032, z + .032), .001)
    c.line([(1.120, 0, 2.040), (1.120, 0, 1.985), (1.128, 0, 1.962), (1.120, 0, 1.942), (1.110, 0, 1.952)], .0052, iron)
    b = p.part('Board', 3400, .0036); X = .550
    T = [(-.330, -.170), (.330, -.170), (.330, .110), (.300, .130), (.250, .134), (.190, .150), (.110, .176), (0, .186), (-.110, .176), (-.190, .150), (-.250, .134), (-.300, .130), (-.330, .110)]
    b.slab(T, .046, grain(0x9C6438, 0x6A3E20, 0), (X, 0, 1.620), .006)
    P2 = np.array(T); b.P(lambda x, y, z: smax(np.abs(poly2(x - X, z - 1.620, P2) + .016) - .012, np.abs(y) - .034, .006), walnut(0), (X - .35, X + .35, -.036, .036, 1.43, 1.83))
    for s in (1, -1):
        with b.at((X, 0, 1.612), az=0 if s == 1 else 180):
            [b.text(w, (0, -.026, z), .088, lumpy(0xF6E4B4, 0xD2B06C, .4, 40), .0095, 'slab') for w, z in (("ADA'S", .058), ('CABIN', -.044))]
            for q in (-1, 1): b.slab([(-.030, -.050), (-.009, -.050), (-.009, -.066), (.009, -.066), (.009, -.050), (.030, -.050), (.014, -.016), (.023, -.016), (.009, .016), (.016, .016), (0, .058), (-.016, .016), (-.009, .016), (-.023, -.016), (-.014, -.016)], .018, lumpy(0x6C9A62, 0x3E6A42, .5, 40), (q * .235, -.026, .006), .003)
            b.line([(-.200, -.026, -.092), (-.100, -.028, -.104), (0, -.028, -.092), (.100, -.028, -.104), (.200, -.026, -.092)], .0052, 0xE0B455)
    b.P(lambda x, y, z: smax(np.abs(y) - .030, np.abs(poly2(x - X, z - 1.620, P2) - .008) - .013 - .004 * np.sin(x * 40), .012) + 9 * np.maximum(1.742 + .05 * np.cos((x - X) * 6) * 0 - z, 0), snow(), (X - .35, X + .35, -.040, .040, 1.735, 1.850), .006)
    p.node('LanternR', (1.12, 0, 1.94))
@prop('yard', 'Deco_sign', .0036)
def porch_sign(p):   # the board over the porch: a steaming bowl
    c = p.part('Sign', 3200); T = [(-.350, -.480), (.350, -.480), (.368, -.440), (.368, -.170), (.330, -.140), (.200, -.128), (.100, -.108), (0, -.100), (-.100, -.108), (-.200, -.128), (-.330, -.140), (-.368, -.170), (-.368, -.440)]
    c.slab(T, .046, grain(0x9C6438, 0x6A3E20, 0), (0, 0, 0), .006); P2 = np.array(T); c.P(lambda x, y, z: smax(np.abs(poly2(x, z, P2) + .015) - .011, np.abs(y) - .032, .006), walnut(0), (-.38, .38, -.034, .034, -.49, -.09))
    with c.at((0, -.024, -.330)):
        c.P(lambda x, y, z: smax(smax(np.hypot(x, z * 1.35) - .150, z, .004), np.abs(y) - .015, .005), lambda x, y, z: mix(paint(len(x), 0xF6EAD2), 0xB4473A, .95 * (np.abs(z + .030) < .007)), (-.152, .152, -.017, .017, -.115, .002)); c.box((0, 0, -.004), (.324, .040, .016), 0xF6EAD2, .007); c.box((0, 0, -.116), (.120, .030, .012), 0xF6EAD2, .004)
        for x in (-.075, 0, .075): c.line([(x, 0, .030), (x + .018, 0, .062), (x - .014, 0, .098), (x + .010, 0, .134 + (x == 0) * .02)], .0092, 0xFBF3E0, .0040)
        c.line([(.080, -.012, .010), (.170, -.012, .110)], .0085, oak(0)); c.ball((.182, -.012, .124), (.026, .010, .030), 0xC08E58)
    for x in (-.300, .300):
        for i in range(4): z = -.004 - i * .032; c.P(lambda x_, y, z_, x=x, z=z, i=i: np.hypot(np.hypot((x_ - x) if i % 2 else y, np.maximum(np.abs(z_ - z) - .010, 0)) - .0100, y if i % 2 else (x_ - x)) - .0040, IRON, (x - .018, x + .018, -.018, .018, z - .028, z + .028), .001)
        c.torus((x, 0, -.118), .012, .0045, IRON, axis=1)
@prop('yard', 'Prop_mailbox', .0036)
def mailbox(p):   # a red tin tunnel on a post, a robin's-egg flag side, snow on its back
    c = p.part('Box', 4200); red = lumpy(0xB4402E, 0x842A1E, .45, 20); wd = grain(0x7E5030, 0x4E2E1A, 2); H = 1.130
    c.P(lambda x, y, z: smax(smax(np.maximum(np.abs(x), np.abs(y)) - .050, (np.abs(x) + np.abs(y)) * .7071 - .060, .004), np.maximum(-z, z - 1.105), .004), wd, (-.055, .055, -.055, .055, 0, 1.105)); c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.02), (.175, .165, .100)) - .007 * noise(x, y, z, 14), snow(), (-.19, .19, -.18, .18, -.03, .088), .02)
    c.box((0, 0, 1.098), (.226, .500, .032), walnut(1), .008);
    for s in (1, -1): c.line([(0, s * .040, .930), (0, s * .100, 1.000), (0, s * .180, 1.100)], .020, wd)
    tun = lambda x, z, r: np.where(z > H + .140, np.hypot(x, z - H - .140) - r, np.maximum(np.abs(x) - r, H - z))
    c.P(lambda x, y, z: smax(tun(x, z, .130), np.abs(y) - .222, .010) - .0012 * noise(x, y, z, 30), red, (-.136, .136, -.226, .226, H, 1.406))
    for y in (-.150, .150): c.P(lambda x, y_, z, y=y: smax(np.abs(tun(x, z, .1315)) - .0040, np.abs(y_ - y) - .012, .003), lumpy(0x7E261C, 0x5A1812, .4, 30), (-.140, .140, y - .014, y + .014, H + .004, 1.410))
    c.P(lambda x, y, z: smax(tun(x, z, .137), np.abs(y + .2280) - .0085, .004), lumpy(0xC04A36, 0x8C2C20, .45, 26), (-.142, .142, -.240, -.216, H - .006, 1.412)); c.P(lambda x, y, z: smax(np.abs(tun(x, z, .112)) - .0040, np.abs(y + .2370) - .0040, .002), lumpy(0x8C2C20, 0x641C14, .4, 30), (-.120, .120, -.244, -.228, H + .014, 1.390))
    c.line([(-.024, -.238, 1.352), (-.022, -.256, 1.350), (.022, -.256, 1.350), (.024, -.238, 1.352)], .0055, 0xE0B455)
    c.box((0, -.2345, 1.1690), (.168, .012, .016), 0x3A1510, .004)   # the slot the letter stands in
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, z - H - .140) - .146) - .018 - .008 * np.cos(x * 12) - .003 * noise(x, y, z, 24), smax(np.abs(y) - .205 - .012 * np.sin(x * 40), np.abs(x) - .086 - .012 * np.sin(y * 21), .02), .018) + 9 * np.maximum(H + .19 - z, 0), snow(), (-.108, .108, -.225, .225, 1.340, 1.450), .008)
    f = p.part('FlagArm', 500, .0020, pivot=('Flag', (.142, .12, 1.22)))
    f.rod((.144, .120, 1.220), (.158, .120, 1.220), .0130, 0xE0B455); f.box((.151, -.040, 1.2125), (.0070, .330, .0150), 0xD94B34, .003); f.P(lambda x, y, z: smax(poly2(y, z, np.array([(-.222, 1.216), (-.122, 1.216), (-.122, 1.306), (-.222, 1.306), (-.200, 1.262)])) - .002, np.abs(x - .151) - .0045, .002), lumpy(0xE4553A, 0xB43624, .4, 40), (.145, .157, -.226, -.118, 1.212, 1.310))
    e = p.part('Letter', 500, .0018, pivot=('Envelope', (0, -.21, 1.17)))
    e.box((0, -.215, 1.1700), (.160, .110, .0090), lumpy(0xF8EFDC, 0xE2D2B2, .3, 60), .003)
    for s in (1, -1): e.line([(s * .076, -.164, 1.1795), (0, -.212, 1.1800)], .0014, 0xC8B48E)
    e.box((.056, -.246, 1.1785), (.028, .032, .0020), 0x4F7F96, .001); e.ball((0, -.212, 1.1800), (.0100, .0100, .0030), 0xB4402E)


# ================================================================ the outhouses
@prop('potty', 'Prop_portapotty', .0068)
def potty(p):
    T = [(0x9C7248, 0x6A4826), (0x8A6240, 0x5C3E22), (0xAC8050, 0x7A5630)]; TR = grain(0x6A4A30, 0x422A18, 0); TRz = grain(0x6A4A30, 0x422A18, 2); white = lumpy(0xF4EDE0, 0xD8CCB4, .3, 20)
    c = p.part('Cabin', 7500)
    c.box((0, 0, 0), (.900, .860, .050), TR, .010); boards(c, -.450, .450, .392, .428, .045, 2.070, 6, T)
    for s in (-1, 1):
        boards(c, s * .432 - .018, s * .432 + .018, -.428, .428, .045, 2.070, 6, T, 'y')
        for z in (.36, 1.62): c.box((s * .456, 0, z), (.024, .800, .070), grain(0x6A4A30, 0x422A18, 1), .008)
        c.box((s * .435, -.410, .045), (.072, .064, 2.045), TRz, .010); c.box((s * .454, 0, 1.838), (.026, .300, .042), 0x241812, .006)
        for i in range(3): c.box((s * .464, 0, 1.842 + i * .013), (.014, .300, .006), TR, .002)
    c.box((0, -.410, 1.932), (.900, .064, .153), TR, .010)
    # inside: the bench, a white seat with its lid up, paper on a peg, a pine tree on a string
    c.box((0, .175, .050), (.800, .420, .455), grain(*T[0], 0), .008); c.box((0, .170, .500), (.820, .460, .036), grain(*T[2], 0), .010)
    c.P(lambda x, y, z: np.hypot(np.hypot(x, (y - .180) / 1.02) - .118, (z - .548) / .62) - .040, white, (-.165, .165, .010, .350, .518, .580)); c.cyl((0, .180, .534), .085, .006, 0x17100C, .002)
    c.P(lambda x, y, z: smax(np.hypot(x, (z - .735) / 1.06) - .152, np.abs(y - .355 - .16 * (z - .57) * 0) - .013, .008), white, (-.156, .156, .338, .372, .570, .900))
    c.rod((.412, -.105, .850), (.412, .060, .850), .0070, BRASS);
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x - .360, z - .850) - .036) - .020, np.abs(y + .020) - .056, .004), lambda x, y, z: mix(paint(len(x), 0xFBF6EA), 0xD8CCB4, .6 * (np.sin(np.hypot(x - .360, z - .850) * 900) > .4)), (.300, .420, -.080, .040, .790, .910)); c.box((.306, -.020, .770), (.006, .108, .080), 0xFBF6EA, .002)
    c.line([(-.415, .100, 1.700), (-.360, .100, 1.690), (-.345, .100, 1.560)], .0030, 0xF4EDE0); c.slab([(-.050, 0), (-.010, 0), (-.010, -.020), (.010, -.020), (.010, 0), (.050, 0), (.026, .050), (.038, .050), (.016, .095), (.026, .095), (0, .150), (-.026, .095), (-.016, .095), (-.038, .050), (-.026, .050)], .012, lumpy(0x4E9A58, 0x2E6A3C, .4, 40), (-.345, .100, 1.400), .003)
    c.line([(-.415, -.100, 1.500), (-.390, -.100, 1.490), (-.385, -.100, 1.515)], .0070, BRASS)
    r = p.part('Roof', 3600, .0072)   # it slopes to the back, shingled, a deep quilt of snow on it
    with r.at((0, 0, 2.130), ax=-3.0):
        r.box((0, -.005, -.030), (1.050, 1.010, .040), TR, .010)
        for i in range(7): r.box((0, -.440 + i * .146, .006 + .002 * (6 - i)), (1.080, .176, .018), lambda x, y, z, i=i: mix(grain(0x6E5444, 0x443228, 1)(x, y, z), 0x2A1C14, .8 * (np.abs(((x / .135 + .5 * (i % 2)) % 1) - .5) > .47)), .006)
        r.box((0, -.515, -.045), (1.090, .036, .085), TR, .010)
        r.P(lambda x, y, z: smax(smax(np.abs(x) - .515 - .016 * np.sin(y * 13) - .008 * np.sin(y * 31), np.abs(y + .008) - .492 - .018 * np.sin(x * 11 + 1) - .010 * np.sin(x * 27), .05), np.abs(z - .050) - .036 - .012 * noise(x, y, z, 7), .045), snow(), (-.550, .550, -.535, .520, .005, .115), .015)
    r.cyl((.240, .220, 2.090), .035, .330, lumpy(0x6A6460, 0x46403C, .4, 24), .004); r.lathe([(0, 2.405), (.070, 2.405), (.066, 2.420), (.012, 2.455), (0, 2.458)], lumpy(0x5A5450, 0x38322E, .4, 24), (.240, .220, 0), .003); r.P(lambda x, y, z: ell(x, y, z, (.240, .220, 2.445), (.062, .062, .034)), snow(), (.17, .31, .15, .29, 2.420, 2.482), .008)
    d = p.part('Door', 4200, .0060, pivot=('PottyDoor', (-.40, -.42, 0)))
    MOON = lambda x, z: np.maximum(np.hypot(x, z - 1.780) - .086, -(np.hypot(x - .046, z - 1.800) - .070))
    w = .776 / 5
    for i in range(5):
        X = -.388 + (i + .5) * w; t = T[(i * 2 + 1) % 3]; g = grain(*t, 2)
        d.P(lambda x, y, z, X=X, i=i: smax(rbox(x, y, z, (X, -.419 + .003 * math.sin(i * 3), 1.000), (w / 2 - .002, .0165, .920), .007), -MOON(x, z), .003), g, (X - w / 2, X + w / 2, -.442, -.396, .078, 1.922), .0015)
    d.P(lambda x, y, z: smax(np.hypot(x, z - 1.780) - .110, np.abs(y + .4040) - .0050, .002), lambda x, y, z: mix(paint(len(x), 0xF2B95A), 0xFFE09A, 1 - ss(np.hypot(x, z - 1.78), 0, .09)), (-.112, .112, -.410, -.398, 1.668, 1.892))   # warm light behind the moon
    for z in (.345, 1.000, 1.625): d.box((0, -.4460, z - .035), (.760, .022, .074), TR, .008)
    d.P(lambda x, y, z: smax(np.abs((z - .682) * .776 - (x) * .630) - .034, np.abs(y + .4465) - .0095, .005) + 9 * np.maximum(np.abs(z - .682) - .290, 0), TR, (-.37, .37, -.458, -.436, .385, .975))
    for z in (.345, 1.625): d.line([(-.396, -.458, z), (-.330, -.4600, z), (-.230, -.4600, z)], .0110, IRON, .0060); d.ball((-.225, -.460, z), (.020, .006, .020), IRON); d.rod((-.400, -.452, z - .040), (-.400, -.452, z + .040), .0130, IRON)
    d.ball((.322, -.474, 1.000), (.026, .024, .026), lumpy(0xE4BC60, 0xA87C2C, .5, 60)); d.rod((.322, -.440, 1.000), (.322, -.470, 1.000), .0120, BRASS)
    d.box((.310, -.4480, 1.188), (.150, .012, .066), lumpy(0xE0B455, 0xA87C2C, .5, 50), .005)
    for name, x, col in (('PottySignFree', .285, 0x5FAE5C), ('PottySignBusy', .335, 0xCB3F2E)): q = p.part(name, 160, .0024, pivot=('PottyDoor', (-.40, -.42, 0))); q.box((x, -.4560, 1.200), (.044, .008, .042), lumpy(col, 0x2A2A20, .15, 60), .004)


# ================================================================ dry grass standing out of the snow
def tuft(p, n, H, spread, seeds, seed):
    """A clump: blades fanned out of a little drift, each bending under its own weight, a few with feathery seed heads."""
    c = p.part('Tuft', 2300 if n > 16 else 1700); rs = random_.Random(seed)
    c.P(lambda x, y, z: smax((z + .034 - .072 * np.exp(-((x - .010) / .088) ** 2 - ((y - .006) / .076) ** 2)) * .75 - .003 * noise(x, y, z, 24), -.040 - z, .004) + 9 * np.maximum(np.hypot(x, y) - .150, 0), snow(), (-.152, .152, -.152, .152, -.044, .050), .004)   # it thins out into the snow it stands in
    for i in range(n):
        a = i * 2.399 + rs.uniform(-.25, .25); t = (i + .5) / n; h = H * (1.0 - .50 * t) * rs.uniform(.86, 1.08); out = spread * (.18 + .82 * t) * rs.uniform(.85, 1.1); r0 = .012 + .034 * t
        D = np.array([math.cos(a), math.sin(a), 0]); b = D * r0; L = curve([b + (0, 0, .015), b + D * out * .22 + (0, 0, h * .55), b + D * out * .62 + (0, 0, h * .93), b + D * out + (0, 0, h * (.98 - .34 * t))], 5)
        k = rs.random(); col = (0xD9B66A, 0xC79A4E, 0xE6CB88, 0xAE8240)[int(k * 4)]; w0 = rs.uniform(.0078, .0105); N = len(L) - 1; side = np.array([-D[1], D[0], 0])
        def blade(x, y, z, L=L, w0=w0, side=side, N=N):   # flat across, thin through
            e = np.full(x.shape, 1e9)
            for j in range(N):
                p0, p1 = L[j], L[j + 1]; d = p1 - p0; m = float(d @ d); s = np.clip(((x - p0[0]) * d[0] + (y - p0[1]) * d[1] + (z - p0[2]) * d[2]) / m, 0, 1); u, v, w = x - p0[0] - d[0] * s, y - p0[1] - d[1] * s, z - p0[2] - d[2] * s
                q = u * side[0] + v * side[1]; o = np.sqrt(np.maximum(u * u + v * v + w * w - q * q, 0)); f = (j + s) / N; W = w0 * (1 - .82 * f ** 1.6); e = np.minimum(e, np.hypot(np.maximum(np.abs(q) - W + .0020, 0), o) - .0026)
            return e
        c.P(blade, lambda x, y, z, col=col, h=h: mix(mix(paint(len(x), col), 0x7A5828, .60 * ss(-z, -.075, -.02)), 0xF4E2AE, .55 * ss(z / h, .70, 1.0)), tuple(np.stack([L.min(0) - .009, L.max(0) + .009], 1).ravel()), .0012)
        if i % max(1, n // seeds) == 0 and i // max(1, n // seeds) < seeds:   # a seed head, nodding
            e, d = L[-1], L[-1] - L[-2]; d = d / np.linalg.norm(d)
            a = L[-3]; up = (L[-1] - a); c.P(lambda x, y, z, a=a, up=up: cap(x, y, z, a, a + up * 1.25, .0085, .0030) - .0022 * np.sin(x * 620 + z * 500) * np.sin(y * 620 - z * 400), lumpy(0xEAD6A6, 0xA97E44, .6, 260), tuple(np.stack([np.minimum(a, a + up * 1.25) - .012, np.maximum(a, a + up * 1.25) + .012], 1).ravel()), .002)
@prop('grass', 'Prop_grassA', .0019)
def grass_a(p): tuft(p, 26, .335, .130, 5, 3)
@prop('grass', 'Prop_grassB', .0019)
def grass_b(p): tuft(p, 18, .225, .112, 3, 8)


# ================================================================ what the guests carry (each hangs from its handle, at the origin)
SADDLE, SADDLE_D, TAN, TAN_D = 0x9A5E34, 0x683A1C, 0xC08A52, 0x8E5E30
def tinted(d=.35): return lumpy(0xFFFFFF, 0xC4BCB0, d, 34)
@prop('bags', 'Carry_basket', .0022)
def carry_basket(p):
    c = p.part('Basket', 2600)
    with c.at((0, 0, -.256)): basket(c, (0, 0, 0), .143, .104, .112, rows=6, n=26, wall=.009, handle=.140)
    c.ball((.040, .012, -.140), (.070, .040, .034), lambda x, y, z: mix(lumpy(0xD9964E, 0xA8642A, .5, 34)(x, y, z), 0xF6DDAE, .85 * (np.abs(((x - .04) * .9 + (y - .012) * .4) % .026 - .013) < .0030) * (z > -.125)), .004)
    c.ball((-.062, -.030, -.138), (.027, .027, .026), lumpy(0xC8402E, 0x8E2A1E, .5, 40)); c.ball((-.066, .030, -.140), (.026, .026, .025), lumpy(0xD9A93A, 0xA87A1E, .5, 40)); c.rod((-.062, -.030, -.116), (-.058, -.028, -.104), .0020, 0x5A3820)
    k = p.part('Cloth', 900, mat='CarryTint')   # a checked cloth tucked round, over the front edge
    def cloth(x, y, z):
        a = np.arctan2(y / .104, x / .143); q = np.hypot(x / .143, y / .104); hem = -.188 - .030 * np.cos(a * 2 + .6) - .004 * np.sin(a * 13)
        over = smax(np.abs((q - 1.055 - .020 * np.sin(a * 11)) * .118) - .0035, np.maximum(hem - z, z + .134), .004); top = smax(np.hypot((q - .98) * .118, (z + .134) / .8) - .0115 - .0018 * np.sin(a * 11), -.5, .001); return smax(np.minimum(over, top), y - .030, .01)
    k.P(cloth, check(0xFFFFFF, 0x9A9288, .028, (0, 1)), (-.168, .168, -.128, .040, -.224, -.112))
@prop('bags', 'Carry_bear', .0019)
def carry_bear(p):
    fur = lumpy(0xBE8450, 0x8E5A32, .5, 110); pale = lumpy(0xEBCB98, 0xC9A268, .4, 110); c = p.part('Bear', 2400); L = .0016
    c.ball((0, 0, -.140), (.052, .044, .060), fur, .010, L, 150); c.ball((0, -.034, -.142), (.034, .016, .040), pale, .004, .001, 150); c.ball((0, -.002, -.040), (.050, .046, .045), fur, .008, L, 150)
    for s in (1, -1):
        c.ball((s * .038, .002, .000), (.0200, .0120, .0200), fur, .005, .001, 150); c.ball((s * .038, -.009, -.001), (.0125, .0050, .0125), pale, .002); c.rod((s * .042, -.006, -.105), (s * .072, -.022, -.150), .0190, fur, .0170, .008); c.rod((s * .030, -.010, -.185), (s * .040, -.034, -.214), .0230, fur, .0220, .008); c.ball((s * .041, -.054, -.216), (.0165, .0060, .0180), pale, .003)
        c.ball((s * .0185, -.0450, -.032), (.0055, .0045, .0062), 0x1C1410, .001); c.ball((s * .0170, -.0490, -.0295), .0015, 0xFFFFFF, .0003); c.ball((s * .034, -.040, -.050), (.0080, .0040, .0060), 0xD98A6A, .003)
        c.ball((s * .0190, -.050, -.086), (.0170, .0080, .0125), lumpy(0xD8434A, 0x9E2A34, .5, 90), .003)
    c.ball((0, -.0400, -.052), (.0230, .0200, .0175), pale, .004); c.ball((0, -.0590, -.0450), (.0085, .0060, .0062), 0x2A1C16, .001); c.line([(0, -.0600, -.051), (0, -.0585, -.0600)], .0012, 0x2A1C16); c.line([(-.008, -.0565, -.0620), (0, -.0585, -.0600), (.008, -.0565, -.0620)], .0012, 0x2A1C16)
    c.torus((0, 0, -.086), .0400, .0070, lumpy(0xD8434A, 0x9E2A34, .5, 90), flat=1.5); c.ball((0, -.054, -.086), (.0075, .0065, .0080), 0xD8434A, .001); c.line([(-.030, -.040, -.150), (.018, -.048, -.158)], .0008, 0x8E5A32)
    c.box((.022, -.0490, -.160), (.026, .006, .024), lumpy(0x5F86A8, 0x3E6080, .4, 90), .002)   # a mended patch
@prop('bags', 'Carry_bucket', .0024)
def carry_bucket(p):
    c = p.part('Pail', 2400); tin = lambda x, y, z: mix(lumpy(0xA9B4B8, 0x7E8A90, .5, 30)(x, y, z), 0xD4DCDE, .35 * (noise(x, y, z, 55) > .35));
    c.lathe([(0, -.308), (.078, -.308), (.082, -.300), (.101, -.112), (.1045, -.106), (.1020, -.100), (.0960, -.106), (.0780, -.292), (0, -.296)], tin, r=.0020)
    for z in (-.270, -.205, -.140): c.torus((0, 0, z), np.interp(z, [-.300, -.112], [.082, .101]) + .001, .0034, tin)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .094, np.abs(z + .150) - .006 - .0016 * noise(x, y, z, 60), .003), lumpy(0x4E7A8E, 0x2E5266, .5, 40), (-.096, .096, -.096, .096, -.160, -.140))
    for x, y, a, h in ((-.034, .012, 20, 0x8FA6AE), (-.010, -.036, -35, 0xB08A5A)):   # two fish, tails up
        with c.at((x, y, -.150), ay=a): c.ball((0, 0, .010), (.017, .009, .034), lumpy(h, 0x5A6A70, .5, 90), .002); c.slab([(-.004, .040), (.004, .040), (.018, .068), (0, .060), (-.018, .068)], .005, lumpy(h, 0x5A6A70, .5, 90), (0, 0, 0), .0015); c.ball((.007, -.008, -.004), .0024, INK, .0005)
    for s in (1, -1): c.torus((s * .103, 0, -.120), .0110, .0036, STEEL_D, axis=0)
    c.line([(-.105, 0, -.120), (-.094, 0, -.050), (-.045, 0, -.012), (.045, 0, -.012), (.094, 0, -.050), (.105, 0, -.120)], .0032, STEEL_D); c.rod((-.030, 0, -.010), (.030, 0, -.010), .0100, oak(0))
    c.rod((.052, .018, -.250), (.078, .026, -.060), .0050, WALNUT); c.rod((.078, .026, -.060), (.100, .032, .118), .0030, 0x4A3026, .0018); c.rod((.060, .020, -.190), (.070, .023, -.120), .0095, lumpy(0xC89B66, 0x966A3A, .6, 220));
    with c.at((.076, .012, -.078), az=0): c.rod((0, .012, 0), (0, -.012, 0), .0200, lumpy(0xC0492F, 0x8E2E1E, .4, 60)); c.rod((0, -.014, 0), (.014, -.018, 0), .0026, STEEL); c.ball((.015, -.020, 0), .0050, INK)
@prop('bags', 'Carry_canvas', .0030)
def carry_canvas(p):
    c = p.part('Canvas', 2600);
    c.box((0, 0, -.462), (.520, .036, .404), lumpy(0xE2D4B6, 0xBBA57C, .5, 22), .008, sag=.003)
    def paintish(x, z): return mix(paint(len(x), 0xBFD8E2), 0x5F8AA8, ss(z, -.26, -.10))
    c.P(lambda x, y, z: smax(poly2(x, z, np.array([(-.258, -.066), (-.100, -.066), (-.150, -.140), (-.258, -.190)])), np.abs(y + .0195) - .0030, .002), lambda x, y, z: paintish(x, z), (-.262, -.096, -.024, -.014, -.194, -.062))   # the wrapping has slipped off one corner of the picture
    for i, (x, z, h) in enumerate(((.150, -.330, 0xC0492F), (.184, -.300, 0x3F6E9B), (.140, -.285, 0xE0A73E))): c.ball((x, -.0195, z), (.017, .0045, .013), h, .002, .001, 120)
    for x in (-.150, .150): strap(c, (x, [(-.022, -.466), (-.0225, -.262), (-.022, -.056), (0, -.052), (.022, -.056), (.0225, -.262), (.022, -.466), (0, -.470), (-.022, -.466)]), .011, 0x9A7648, .0024)
    c.rod((-.264, -.0215, -.262), (.264, -.0215, -.262), .0038, 0xB08C58); c.rod((-.264, .0215, -.262), (.264, .0215, -.262), .0038, 0xB08C58); c.ball((0, -.025, -.262), (.010, .007, .010), 0xB08C58); grip(c, .080, -.060, .002, .0085, leather())
    for x0, x1 in ((-.040, -.072), (.040, .072), (0, 0)): c.rod((x0, .050, .066), (x1, .050, -.664), .0095, oak(2), .0080)   # the easel, folded and strapped on behind
    c.box((0, .050, -.352), (.170, .018, .022), oak(0), .004); c.box((0, .050, -.182), (.120, .034, .030), leather(), .006)
@prop('bags', 'Carry_case', .0026)
def carry_case(p):   # a fiddle's case: the shape says what is in it
    c = p.part('Case', 2600); O = []; prof = [(-.340, .070), (-.325, .094), (-.270, .108), (-.200, .106), (-.120, .088), (-.050, .082), (.020, .080), (.090, .066), (.160, .050), (.300, .046), (.336, .040), (.342, .018)]
    O = [(x, w) for x, w in curve([(x, w, 0) for x, w in prof], 4)[:, :2]]; O = O + [(x, -w) for x, w in O[::-1]]; O = np.array(O); C = np.array([0, -.170])
    f = lambda x, z: poly2(x, (z - C[1]) / 1.03, O); hide = lumpy(0x5E3C26, 0x3A2214, .5, 26)
    c.P(lambda x, y, z: smax(f(x, z), np.abs(y) - .050, .018) - .0010 * noise(x, y, z, 40), hide, (-.348, .348, -.054, .054, -.290, -.052)); c.P(lambda x, y, z: np.hypot(np.maximum(np.abs(f(x, z) + .001) - .003, 0), y) - .0038, 0x2A1810, (-.352, .352, -.006, .006, -.294, -.048)); c.P(lambda x, y, z: smax(np.abs(f(x, z) + .012) - .0018, np.abs(np.abs(y) - .0480) - .0030, .001), stripes(0xD9B27C, 0x5E3C26, .012, 0, .35), (-.345, .345, -.054, .054, -.288, -.054), .001)
    for x in (-.205, -.030, .130): c.box((x, 0, (-.0795 if x < -.1 else -.1050 if x < .1 else -.1290)), (.026, .108, .0225), lumpy(0xE0B455, 0xA87C2C, .5, 70), .004)
    grip(c, .062, -.092, .002, .0085, leather(0x4A2E1C, 0x2A180E), x=-.030);
    for s in (1, -1): c.ball((-.030 + s * .062, 0, -.088), (.012, .012, .010), 0xE0B455)
    c.box((-.205, -.052, -.205), (.060, .006, .042), 0xF2E4C4, .002); c.box((-.150, -.052, -.225), (.050, .005, .050), 0xB4473A, .002); c.ball((.060, -.052, -.170), (.022, .004, .022), 0x4F7F96)   # travel labels
@prop('bags', 'Carry_doctorbag', .0022)
def carry_doctorbag(p):
    c = p.part('Bag', 2600); hide = lumpy(0x3E2C2A, 0x1E1414, .5, 26)
    def body(x, y, z): w = np.interp(z, [-.262, -.20, -.10, -.076], [.170, .172, .160, .150]); d = np.interp(z, [-.262, -.215, -.12, -.078], [.080, .094, .050, .022]); return smax(((np.abs(x / w) ** 5 + np.abs(y / d) ** 3) ** .28 - 1) * .07 - .0018 * noise(x, y, z, 40), np.maximum(-.262 - z, z + .076), .010)
    c.P(body, hide, (-.178, .178, -.100, .100, -.264, -.074)); c.box((0, 0, -.267), (.318, .140, .014), lumpy(0x241817, 0x120B0B, .4, 30), .008)
    for s in (1, -1): c.rod((-.158, s * .010, -.075), (.158, s * .010, -.075), .0068, lumpy(0xE4BC60, 0xA87C2C, .5, 60)); strap(c, (s * .100, [(-.022, -.090), (-.052, -.125), (-.092, -.190), (-.094, -.248)]), .024, 0x6A4430, .0030); frame_buckle(c, (s * .100, -.0905, -.172), .0150, .0110)
    for s in (1, -1): c.ball((s * .146, -.066, -.264), (.010, .010, .010), 0xE4BC60); c.ball((s * .158, 0, -.078), (.012, .020, .012), 0xE4BC60)
    c.box((0, -.016, -.100), (.038, .016, .030), 0xE4BC60, .004); c.ball((0, -.026, -.085), (.0065, .0030, .0065), 0x5A3A12); grip(c, .070, -.072, .002, .0090, hide)
    c.P(lambda x, y, z: np.minimum(smax(np.abs(x) - .0065, np.abs(z + .195) - .020, .001), smax(np.abs(x) - .020, np.abs(z + .195) - .0065, .001)) * 1.0 + 9 * np.maximum(np.abs(y + .0935) - .0060, 0), 0xF2E4C4, (-.022, .022, -.100, -.087, -.217, -.173));
@prop('bags', 'Carry_duffel', .0026)
def carry_duffel(p):
    k = p.part('Body', 1500, mat='CarryTint')
    k.P(lambda x, y, z: smax(np.hypot(y, z + .170) - .101 - .0040 * np.sin(x * 48 + 3 * np.sin(np.arctan2(y, z + .17) * 2)) * ss(.21 - np.abs(x), 0, .1) - .0020 * noise(x, y, z, 30), np.abs(x) - .204, .040), tinted(.45), (-.214, .214, -.110, .110, -.280, -.062))
    c = p.part('Trim', 2200); hide = leather(SADDLE, SADDLE_D)
    for s in (1, -1): c.P(lambda x, y, z, s=s: smax(np.hypot(y, z + .170) - .084, np.abs(x - s * .204) - .0085, .006), hide, (s * .204 - .010, s * .204 + .010, -.09, .09, -.262, -.078)); c.torus((s * .2140, 0, -.170), .022, .0045, 0xE0B455, axis=0, flat=1)
    for x in (-.098, .098):
        c.P(lambda x_, y, z, x=x: smax(np.abs(np.hypot(y, z + .170) - .1060) - .0040, np.abs(x_ - x) - .0130, .002), hide, (x - .014, x + .014, -.112, .112, -.282, -.058), .001); frame_buckle(c, (x, -.1130, -.170), .0160, .0110)
    for y in (-.040, .040): c.line([(-.098, y * 1.9, -.092), (-.080, y * 1.2, -.030), (-.030, y * .25, -.002), (.030, y * .25, -.002), (.080, y * 1.2, -.030), (.098, y * 1.9, -.092)], .0068, hide)
    c.rod((-.034, 0, 0), (.034, 0, 0), .0125, hide); c.rod((-.170, 0, -.0660), (.170, 0, -.0660), .0040, stripes(0xD8C48C, 0x5A4630, .007)); c.box((.150, -.004, -.085), (.010, .008, .026), 0xE0B455, .002)
    c.box((.030, -.106, -.200), (.054, .010, .036), 0xF2E4C4, .003)
@prop('bags', 'Carry_knit', .0021)
def carry_knit(p):
    c = p.part('Basket', 2400);
    with c.at((0, 0, -.261)): basket(c, (0, 0, 0), .134, .134, .118, rows=6, n=26, wall=.009, handle=.136, flare=.20)
    y = p.part('Yarn', 2000, .0017)
    for (x, yy, z, r), h, d in (((-.046, -.022, -.148, .048), 0x9CCB9C, 0x6A9C70), ((.050, -.030, -.150, .046), 0xE09A92, 0xB0665E), ((.006, .050, -.146, .047), 0xF4E9D2, 0xCDBB94)):
        wind = lambda x_, y_, z_, x=x, yy=yy, z=z: np.maximum(np.sin((x_ - x) * 520 + (z_ - z) * 260), np.sin((yy - y_) * 480 + (z_ - z) * 380) * (((x_ - x) + (y_ - yy)) > 0)); y.P(lambda x_, y_, z_, x=x, yy=yy, z=z, r=r, wind=wind: ell(x_, y_, z_, (x, yy, z), (r, r, r)) - .0018 * wind(x_, y_, z_), lambda x_, y_, z_, h=h, d=d, wind=wind: mix(paint(len(x_), h), d, .75 * ss(-wind(x_, y_, z_), -.35, .6)), (x - r - .003, x + r + .003, yy - r - .003, yy + r + .003, z - r - .003, z + r + .003), .001)
    for a, b in (((-.074, -.030, -.170), (.036, -.004, .020)), ((.060, -.034, -.175), (-.046, .000, .024))): y.rod(a, b, .0032, oak(0), .0026); y.ball(b, .0085, 0xB4473A)
    y.P(lambda x, yy, z: smax(np.abs(yy + .138 + .010 * np.sin(x * 40)) - .0050 - .0012 * np.sin(x * 420) * np.sin(z * 420), np.maximum(np.abs(x - .040) - .040, np.abs(z + .180) - .048), .004), stripes(0x9CCB9C, 0xF4E9D2, .024, 2, .5), (-.002, .082, -.158, -.120, -.230, -.130)); y.line([(.040, -.138, -.134), (.030, -.125, -.118), (.010, -.080, -.120)], .0060, 0x9CCB9C)   # a scarf begun, over the edge
@prop('bags', 'Carry_mailbag', .0027)
def carry_mailbag(p):
    c = p.part('Bag', 3400); hide, dk = leather(0x8A5230, 0x5A321A), leather(0x6A3C22, 0x42220F)
    c.P(lambda x, y, z: smax(((np.abs(x / .206) ** 5 + np.abs(y / np.interp(z, [-.57, -.50, -.30], [.066, .076, .062])) ** 3) ** .26 - 1) * .066 - .0030 * noise(x, y, z, 18), np.maximum(-.568 - z, z + .272), .014), hide, (-.216, .216, -.085, .085, -.572, -.268))
    FL = np.array([(-.212, -.262), (.212, -.262), (.214, -.380), (.180, -.428), (.090, -.452), (0, -.460), (-.090, -.452), (-.180, -.428), (-.214, -.380)]); c.P(lambda x, y, z: smax(poly2(x, z, FL) - .002, np.abs(y + .0780 + .010 * ss(-z, .28, .36) - .05 * np.maximum(z + .30, 0) * 8 * .3) - .0055, .003), dk, (-.218, .218, -.104, -.050, -.466, -.256)); c.box((0, -.032, -.276), (.418, .080, .014), dk, .006)
    c.P(lambda x, y, z: smax(np.abs(poly2(x, z, FL) + .011) - .0012, np.abs(y + .0930) - .0030, .001), 0xE0BC84, (-.21, .21, -.097, -.086, -.452, -.290), .0008)
    for s in (1, -1): strap(c, (s * .108, [(-.0935, -.330), (-.0960, -.400), (-.0950, -.452), (-.0890, -.490)]), .022, hide, .0032); frame_buckle(c, (s * .108, -.1010, -.448), .0155, .0120)
    c.P(lambda x, y, z: np.hypot(np.hypot(x, z + .372) - .030, y + .0960) - .0062, lumpy(0xE4BC60, 0xA87C2C, .5, 60), (-.040, .040, -.104, -.088, -.412, -.332)); c.line([(.028, -.096, -.386), (.052, -.097, -.372), (.066, -.097, -.352)], .0062, 0xE4BC60, .0150); c.rod((-.028, -.096, -.360), (-.056, -.096, -.350), .0050, 0xE4BC60, .0065)   # the post horn
    for x, a, h, k in ((-.135, -9, 0xF8EFDC, 0xB4402E), (-.030, 5, 0xEBD9B4, 0x3F6388), (.078, -4, 0xF8EFDC, 0x5F7F4C), (.150, 11, 0xDCE4E4, 0xB4402E)):
        with c.at((x, .010, -.300), ay=a): c.box((0, 0, 0), (.094, .010, .092), h, .003); c.box((.032, -.0060, .062), (.018, .003, .020), k, .001)
    c.line([(-.196, 0, -.290), (-.150, 0, -.150), (-.070, 0, -.030), (0, 0, 0), (.070, 0, -.030), (.150, 0, -.150), (.196, 0, -.290)], .0095, dk, n=7)
@prop('bags', 'Carry_poles', .0024)
def carry_poles(p):
    c = p.part('Poles', 2400)
    for s, y in ((1, .006), (-1, -.006)):
        a, b = np.array([s * .019, y, -.060]), np.array([s * .026, y, -.945]); c.rod(a, b, .0088, lambda x, y, z: mix(lumpy(0xC8452F, 0x942C1E, .4, 26)(x, y, z), 0xF4E6C8, .95 * ((np.abs(z + .300) < .012) | (np.abs(z + .335) < .012) | (np.abs(z + .620) < .012))), .0070)
        c.P(lambda x, y_, z, s=s, y=y: smax(np.hypot(x - s * .018, y_ - y) - .0160 - .0016 * np.sin(z * 380), np.abs(z + .032) - .060, .008), leather(0x5A3820, 0x3A2010), (s * .018 - .020, s * .018 + .020, y - .020, y + .020, -.094, .032)); c.ball((s * .018, y, .026), (.0180, .0180, .0090), 0x33221A)
        q = np.array([s * .0255, y, -.862]); c.torus(q, .036, .0052, leather(0x6A4428, 0x42260F)); c.rod(q + (0, 0, .010), q - (0, 0, .010), .0120, 0x33221A)
        for k in range(4): t = k * pi / 2 + .4; c.rod(q, q + (.036 * math.cos(t), .036 * math.sin(t), 0), .0030, TAN)
        c.rod((s * .026, y, -.935), (s * .0265, y, -.980), .0070, STEEL, .0022); c.line([(s * .018, y - .010, .020), (s * .022, y - .040, -.004), (s * .020, y - .046, -.036), (s * .018, y - .014, -.020)], .0036, HIDE)
@prop('bags', 'Carry_satchel', .0021)
def carry_satchel(p):
    c = p.part('Satchel', 2800); hide, dk = leather(0xA0653A, 0x6C3E1E), leather(0x7A4726, 0x4C2A12)
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, -.176), (.150, .046, .108), .020), -.5, .001) - .0020 * noise(x, y, z, 26), hide, (-.156, .156, -.052, .052, -.290, -.062))
    F = np.array([(-.154, -.056), (.154, -.056), (.156, -.150), (.140, -.186), (.070, -.200), (0, -.206), (-.070, -.200), (-.140, -.186), (-.156, -.150)]); c.P(lambda x, y, z: smax(poly2(x, z, F) - .002, np.abs(y + .0520 - .22 * np.maximum(z + .080, 0)) - .0048, .003), dk, (-.160, .160, -.060, -.030, -.212, -.052)); c.box((0, -.012, -.070), (.306, .082, .013), dk, .006); c.P(lambda x, y, z: smax(np.abs(poly2(x, z, F) + .010) - .0010, np.abs(y + .0560) - .0026, .001), 0xE4C48E, (-.152, .152, -.060, -.050, -.202, -.090), .0008)
    for s in (1, -1): strap(c, (s * .076, [(-.0575, -.110), (-.0600, -.170), (-.0560, -.214), (-.0520, -.244)]), .019, hide, .0030); frame_buckle(c, (s * .076, -.0645, -.200), .0135, .0105)
    grip(c, .072, -.064, .001, .0085, dk);
    for s in (1, -1): c.torus((s * .074, 0, -.060), .0110, .0030, 0xE0B455, axis=1)
    for x, a, h in ((-.080, -7, 0xF8EFDC), (.060, 6, 0xEBD9A4)):
        with c.at((x, .020, -.120), ay=a): c.box((0, 0, 0), (.092, .006, .092), h, .002)
    c.rod((.118, .024, -.120), (.128, .020, -.020), .0110, lumpy(0xF4E6C4, 0xD0B880, .5, 40)); c.torus((.124, .022, -.056), .0115, .0022, 0xB4402E)   # a rolled map
@prop('bags', 'Carry_suitcase', .0026)
def carry_suitcase(p):
    k = p.part('Body', 1100, mat='CarryTint'); k.P(lambda x, y, z: rbox(x, y, z, (0, 0, -.190), (.208, .062, .146), .020) - .0014 * noise(x, y, z, 26), tinted(.40), (-.212, .212, -.066, .066, -.340, -.042))
    c = p.part('Trim', 3000); hide = leather(SADDLE, SADDLE_D); gold = lumpy(0xE4BC60, 0xA87C2C, .5, 60)
    c.P(lambda x, y, z: smax(np.abs(rbox(x, y, z, (0, 0, -.190), (.208, .062, .146), .020)) - .0030, np.abs(z + .106) - .0030, .001), 0x3A2214, (-.214, .214, -.068, .068, -.112, -.100), .001)
    for sx in (1, -1):
        for sz in (1, -1): c.P(lambda x, y, z, sx=sx, sz=sz: smax(np.abs(rbox(x, y, z, (0, 0, -.190), (.208, .062, .146), .020) - .001) - .0040, np.sqrt((x - sx * .208) ** 2 + (z + .190 - sz * .146) ** 2) - .052, .003), hide, (min(sx * .150, sx * .216), max(sx * .150, sx * .216), -.070, .070, -.190 + sz * .146 - .056, -.190 + sz * .146 + .056), .001); [c.ball((sx * .186, y, -.190 + sz * .124), (.0055, .0030, .0055), 0xE4BC60, .001) for y in (-.067, .067)]
    for x in (-.120, .120): c.P(lambda x_, y, z, x=x: smax(np.abs(rbox(x_, y, z, (0, 0, -.190), (.208, .062, .146), .020) - .002) - .0042, np.abs(x_ - x) - .0125, .002), hide, (x - .014, x + .014, -.072, .072, -.345, -.036), .001); frame_buckle(c, (x, -.0700, -.150), .0155, .0110)
    for s in (1, -1): c.box((s * .066, -.066, -.122), (.026, .010, .032), gold, .003)
    grip(c, .056, -.044, .003, .0092, hide)
    for s in (1, -1): c.torus((s * .056, 0, -.044), .0100, .0032, 0xE0B455, axis=1)
    # labels from where it has been
    c.ball((-.040, -.0625, -.215), (.036, .0035, .030), lambda x, y, z: mix(paint(len(x), 0x4F7F96), 0xF4E6C8, .95 * (np.abs(np.hypot((x + .04) / .036, (z + .215) / .030) - .82) < .05) + .95 * (z < -.222) * (np.abs(x + .04) < .02) * (z > -.228)), .001)
    with c.at((.045, -.0625, -.275), ay=-9): c.box((0, 0, 0), (.066, .005, .044), lambda x, y, z: mix(paint(len(x), 0xF4E2B8), 0xC0492F, .9 * (z > .030) + .9 * ((np.abs(x) < .020 * np.clip(1 - (z - .006) / .022, 0, 1)) & (z > .006))), .002)
@prop('bags', 'Carry_toolbox', .0023)
def carry_toolbox(p):
    k = p.part('Body', 1300, mat='CarryTint'); k.box((0, 0, -.200), (.360, .150, .118), tinted(.4), .010)
    k.P(lambda x, y, z: smax(smax(z + .078 - .032 - .0, np.abs(y) * .55 + z + .034 - .026, .010), np.maximum(-.080 - z, np.abs(x) - .182), .006), tinted(.4), (-.186, .186, -.080, .080, -.082, -.040))
    c = p.part('Trim', 1900); st = lumpy(0xB4BABC, 0x82898C, .5, 40); c.box((0, 0, -.0840), (.368, .158, .0060), 0x3A3634, .002)
    for s in (1, -1): c.box((s * .110, -.078, -.112), (.030, .012, .044), st, .004); c.ball((s * .110, -.086, -.098), (.006, .004, .006), 0xE4BC60); c.box((s * .058, 0, -.050), (.022, .030, .014), st, .004); [c.ball((s * .160, y, z), (.0060, .0040, .0060), st, .001) for y in (-.0755,) for z in (-.182, -.120)]
    c.line([(-.058, 0, -.040), (-.054, 0, -.010), (-.040, 0, -.001), (.040, 0, -.001), (.054, 0, -.010), (.058, 0, -.040)], .0048, st); c.rod((-.034, 0, -.001), (.034, 0, -.001), .0100, oak(0))
    with c.at((0, -.0765, -.158)):   # a hammer and spanner crossed, painted on
        for a in (-42, 42):
            with c.at((0, 0, 0), ay=a): c.rod((0, 0, -.026), (0, 0, .022), .0034, 0xF4E6C8); c.box((0, 0, .018), (.024, .006, .011), 0xF4E6C8, .002)
@prop('bags', 'Carry_tube', .0021)
def carry_tube(p):
    k = p.part('Body', 700, mat='CarryTint');     k.P(lambda x, y, z: smax(np.hypot(y, z + .080) - .0445, np.abs(x) - .278, .003), tinted(.4), (-.280, .280, -.046, .046, -.126, -.034))
    c = p.part('Trim', 1700); gold = lumpy(0xE4BC60, 0xA87C2C, .5, 60); hide = leather(SADDLE, SADDLE_D); tube = lambda x0, x1, r, col, e=.004: c.P(lambda x, y, z: smax(np.hypot(y, z + .080) - r, np.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2, e), col, (x0, x1, -r, r, -.080 - r, -.080 + r))
    for s in (1, -1): a, b = sorted((s * .254, s * .300)); tube(a, b, .0495, gold); c.torus((s * .256, 0, -.080), .0490, .0036, gold, axis=0); c.ball((s * .300, 0, -.080), (.0060, .0220, .0220), gold); a, b = sorted((s * .150, s * .178)); tube(a, b, .0478, hide, .002); frame_buckle(c, (s * .164, -.0500, -.080), .0150, .0110)
    c.line([(-.164, 0, -.036), (-.120, 0, -.008), (0, 0, 0), (.120, 0, -.008), (.164, 0, -.036)], .0080, hide, n=7)
    c.P(lambda x, y, z: smax(np.hypot(y, z + .080) - .0456, np.abs(x) - .066, .002) + 9 * np.maximum(y + .018, 0), lambda x, y, z: mix(mix(paint(len(x), 0xF2E4C0), 0x5F86A8, .8 * (noise(x, y, z, 45) > .15)), 0xB4402E, .95 * (np.abs(z + .080 + .012 * np.sin(x * 60)) < .0016) * (np.sin(x * 500) > 0)), (-.068, .068, -.047, -.014, -.126, -.034))   # a chart on its label


# ================================================================ keepsakes and what hangs over the mantel
@prop('keeps', 'Keep_bird', .0011)
def bird(p):   # a robin whittled from birch, the knife's flats still on it
    c = p.part('Bird', 2200); wd = lambda x, y, z: mix(grain(0xD6AC74, 0xA67A46, 0)(x, y, z), 0xE6C48E, .5 * (noise(x, y, z, 130) > .3)); dk = grain(0x96683E, 0x64422A, 0)
    c.lathe([(0, .001), (.036, .001), (.0375, .004), (.0360, .009), (.030, .0115), (0, .0115)], walnut(0), r=.0008)
    facet = lambda x, y, z: .0011 * np.round(2.2 * np.sin(x * 260 + z * 120)) / 2.2 * np.sin(z * 210 + y * 160)
    def d(x, y, z): return smin(smin(ell(x, y, z, (-.006, 0, .054), (.042, .025, .027)), ell(x, y, z, (.034, 0, .076), (.0200, .0180, .0185)), .020), cap(x, y, z, (-.034, 0, .060), (-.082, 0, .066), .0120, .0055), .016) + facet(x, y, z)
    c.P(d, lambda x, y, z: mix(wd(x, y, z), 0xCB5630, .95 * ss(.0215 - np.sqrt((x - .032) ** 2 * .55 + (z - .055) ** 2 * .75 + y * y * .30), -.001, .001)), (-.090, .056, -.030, .030, .024, .098))
    for s in (1, -1):
        with c.at((-.008, s * .0205, .060), ax=s * 14, ay=10): c.ball((0, 0, 0), (.0330, .0060, .0150), dk, .001); [c.line([(-.010 - i * .007, s * .0056, .006 - i * .002), (-.030 - i * .002, s * .0050, -.001 - i * .003)], .0012, 0x4E321C) for i in range(3)]
        c.ball((.0425, s * .0145, .0800), .0036, 0x16100C, .0006); c.ball((.0440, s * .0168, .0815), .0010, 0xFFFFFF, .0002); c.line([(-.002, s * .010, .032), (.002, s * .011, .020), (.004, s * .011, .0115)], .0018, IRON); c.line([(.014, s * .013, .0125), (.004, s * .011, .0125), (-.006, s * .010, .0125)], .0016, IRON)
    c.rod((.050, 0, .0755), (.0660, 0, .0735), .0056, 0xE0A03A, .0010); [c.line([(-.066, y, .0705), (-.084, y * 1.3, .0705)], .0010, 0x4E321C) for y in (-.004, .004)]
def dome(r, z, lo=-.62):   # a glass ball, its bottom open
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=r, location=(0, 0, 0)); o = bpy.context.active_object; me = o.data
    import bmesh; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < lo * r - 1e-5], context='VERTS'); bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, z)); bm.to_mesh(me); bm.free(); bpy.ops.object.shade_smooth(); return o
@prop('keeps', 'Keep_globe', .0010)
def globe(p):
    c = p.part('Globe', 2600)
    c.lathe([(0, .001), (.048, .001), (.0495, .005), (.0470, .010), (.0420, .014), (.0410, .026), (.0440, .032), (.0430, .036), (0, .036)], walnut(0), r=.0008); c.torus((0, 0, .0365), .0405, .0026, 0xE0B455); c.box((0, -.0445, .0145), (.034, .006, .011), 0xE0B455, .0016)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .040), (.0385, .0385, .014)) - .0010 * noise(x, y, z, 120), .036 - z, .001), lumpy(0xFAFCFE, 0xD4E2F0, .4, 60), (-.040, .040, -.040, .040, .036, .058))
    c.box((-.004, 0, .050), (.026, .020, .0165), lambda x, y, z: mix(paint(len(x), 0x8E5A34), 0x54321C, .8 * (np.sin(z * 1900) > .3)), .001)
    for s in (1, -1):
        with c.at((-.004, 0, .0800), ax=-s * 40): c.box((0, s * .0088, -.0022), (.033, .0190, .0052), 0xFAFCFE, .0018)
    c.box((-.004, -.0104, .0520), (.0056, .0014, .0100), 0xA03A2C, .0005)
    for x in (-.012, .005): c.box((x, -.0104, .0560), (.0048, .0014, .0050), 0xFFD466, .0005)
    c.box((.004, .005, .072), (.005, .005, .014), 0x8A7A74, .001)
    for x, y, h in ((.024, -.006, .034), (-.026, .008, .030), (.017, .017, .040), (-.022, -.016, .020)):
        z = .046; c.rod((x, y, z), (x, y, z + .008), .0015, 0x5A3820)
        for i in range(3): r = h * .28 * (1 - .27 * i); a = z + .004 + h * .25 * i; c.lathe([(0, a), (r, a), (.0008, a + h * .42), (0, a + h * .42)], lambda x_, y_, z_, a=a: mix(paint(len(x_), 0x3E7A4C), 0xF4F8FC, .9 * ss(noise(x_, y_, z_, 520), .25, .4)), (x, y, 0), .0006)
    rs = random_.Random(2)
    for i in range(26): a, r, z = rs.uniform(0, tau), rs.uniform(.010, .033), rs.uniform(.066, .106); r = min(r, math.sqrt(max(0, .040 ** 2 - (z - .078) ** 2)) - .002); c.ball((r * math.cos(a), r * math.sin(a), z), .0011, 0xFFFFFF, .0002)
    p.glass('GlobeGlass', lambda: dome(.0450, .0780, -.88), (.86, .93, 1.0), .22)
@prop('keeps', 'Keep_mouse', .0011)
def mouse(p):   # knitted, for Biscuit: stripes, felt ears, a long pink tail
    c = p.part('Mouse', 2000); kn = lambda x, y, z: np.sin(x * 900) * np.sin(np.arctan2(y, z - .024) * 22 + (np.floor(x * 900 / pi) % 2) * pi)
    d = lambda x, y, z: smax(smin(ell(x, y, z, (-.008, 0, .024), (.040, .029, .0265)), ell(x, y, z, (.024, 0, .023), (.026, .0205, .0190)), .02) - .0010 * kn(x, y, z), .0004 - z, .003)
    c.P(d, lambda x, y, z: mix(mix(lumpy(0x94A2B0, 0x667482, .4, 80)(x, y, z), 0xF2E8D4, .95 * (np.sin(x * 330 + .5) > .25) * (x < .012)), 0x4A5662, .35 * (kn(x, y, z) < -.55)), (-.052, .054, -.033, .033, 0, .054))
    for s in (1, -1):
        with c.at((.016, s * .0155, .044), ax=-s * 24, ay=-10): c.ball((0, 0, .004), (.0055, .0125, .0135), 0x94A2B0, .002); c.ball((.0040, 0, .004), (.0030, .0090, .0098), 0xF0A8A8, .0008)
        c.ball((.0375, s * .0145, .0325), .0042, 0x16100C, .0005); c.ball((.0398, s * .0174, .0345), .0011, 0xFFFFFF, .0002)
        for i in range(3): c.line([(.044, s * .006, .022), (.050, s * .015, .024 + (i - 1) * .004), (.053, s * .022, .026 + (i - 1) * .007)], .0008, 0x3A3230, .0006)
    c.ball((.0480, 0, .0245), (.0048, .0050, .0044), 0xE88A8E, .001); c.line([(-.044, 0, .014), (-.062, -.006, .006), (-.074, -.022, .004), (-.066, -.038, .004), (-.052, -.044, .004)], .0036, stripes(0xE99A9C, 0xC46A70, .006, 0), .0022)
@prop('keeps', 'Find_watch', .0008)
def watch(p):   # Emil's pocket watch, its face to -Y
    c = p.part('Watch', 2600); gold = lumpy(0xE2B250, 0xA67828, .5, 130); R = lambda x, z: np.hypot(x, z)
    c.P(lambda x, y, z: smax(R(x, z) - .0310, np.abs(y) - .0072, .005), gold, (-.032, .032, -.0082, .0082, -.032, .032)); c.P(lambda x, y, z: np.hypot(R(x, z) - .0288, y + .0070) - .0030 - .0003 * np.sin(np.arctan2(x, z) * 60), gold, (-.033, .033, -.0110, -.003, -.033, .033)); c.P(lambda x, y, z: smax(np.abs(R(x, z) - .018) - .0009, np.abs(y - .0078) - .0008, .0005), 0x9A6E22, (-.020, .020, .006, .009, -.020, .020))
    def dial(x, y, z):
        a = np.arctan2(x, z); r = R(x, z); q = lumpy(0xFAF4E4, 0xE8DCC0, .3, 90)(x, y, z); h = np.abs(((a / tau * 12 + .5) % 1) - .5) * tau / 12 * r; m = np.abs(((a / tau * 60 + .5) % 1) - .5) * tau / 60 * r
        q = mix(q, 0x1E2638, .95 * (((h < .0011) & (r > .0178) & (r < .0232)) | ((m < .0004) & (r > .0240) & (r < .0255)))); s = np.hypot(x, z + .0112); return mix(mix(q, 0x9A6E22, .9 * (np.abs(s - .0056) < .0005)), 0x1E2638, .9 * (np.abs(x) < .0004) * (z < -.0112) * (z > -.0160))
    c.P(lambda x, y, z: smax(R(x, z) - .0272, np.abs(y + .0065) - .0016, .0006), dial, (-.028, .028, -.0085, -.0045, -.028, .028))
    for a, L, w in ((-55, .0135, .0012), (62, .0200, .0009)): t = math.radians(a); c.rod((0, -.0090, 0), (L * math.sin(t), -.0090, L * math.cos(t)), w, 0x1E2A44, w * .6, .0003)
    c.ball((0, -.0094, 0), (.0022, .0012, .0022), 0xE2B250, .0003); c.cyl((0, 0, .0300), .0040, .0055, gold, .0008); c.lathe([(0, .0350), (.0056, .0350), (.0062, .0365), (.0062, .0400), (.0050, .0416), (0, .0416)], gold, r=.0004, ribs=20, rib=.0005); c.torus((0, 0, .0480), .0092, .0016, gold, axis=0)
    for i in range(7): x, y, z = .002 + i * .0050, -.004 + .0022 * math.sin(i * 1.4), .0575 + .0016 * math.cos(i * 1.9); c.torus((x, y, z), .0036, .0010, gold, axis=1 if i % 2 else 2)
@prop('keeps', 'Find_boot', .0015)
def boot(p):   # Ada's bootprint-maker, full of pond water once
    c = p.part('Boot', 1700); hide = lambda x, y, z: mix(lumpy(0x74492B, 0x48290F, .55, 34)(x, y, z), 0x5F7A4A, .6 * ss(noise(x, y, z, 42), .55, .8) * (z < .05))
    c.P(lambda x, y, z: smax(smin(smax(np.hypot(x + .006 + .02 * (z - .06), y / .92) - .0345 - .05 * np.maximum(z - .09, 0), .02 - z, .01), ell(x, y, z, (.066, 0, .020), (.060, .036, .032)), .028) + .0020 * np.sin(z * 170) * bump(z, .055, .022) * (x > 0), -(np.hypot(x + .008, y / .92) - .0290 + 9 * np.maximum(.100 - z, 0)), .003) + 9 * np.maximum(z - .136 - .006 * np.sin(y * 60), 0), hide, (-.052, .130, -.042, .042, -.010, .140))
    c.P(lambda x, y, z: smax(np.where(x > .030, ell(x, y, 0 * z, (.072, 0, 0), (.060, .040, 1)), np.hypot(np.maximum(np.abs(x + .008) - .026, 0), y) - .036), np.abs(z + .0095) - .0088, .003), lumpy(0x3A2A22, 0x1E1410, .5, 60), (-.050, .133, -.041, .041, -.0185, 0)); c.box((-.014, 0, -.019), (.052, .066, .008), 0x241812, .003)
    for i in range(4): z = .050 + i * .020; x = .031 - .002 * i; c.line([(x, -.017, z), (x + .010, 0, z + .006), (x, .017, z + .011)], .0024, 0xD0A868); c.line([(x, .017, z), (x + .010, 0, z + .006), (x, -.017, z + .011)], .0024, 0xD0A868)
    c.line([(.036, 0, .128), (.052, -.016, .112), (.056, -.026, .086)], .0022, 0xD0A868); c.line([(-.030, -.030, .100), (-.020, -.040, .070), (.004, -.040, .040), (.016, -.040, .010)], .0040, 0x6E8E4A, .0022)   # pondweed
@prop('keeps', 'Find_bottle', .0011)
def bottle(p):   # Ada's note, rolled up inside
    c = p.part('Note', 1000); c.lathe([(0, .137), (.0092, .137), (.0112, .1575), (0, .1580)], lumpy(0xC89B66, 0x966A3A, .6, 220), r=.0010);
    with c.at((0, 0, .014), ay=7): c.rod((0, 0, .006), (0, 0, .076), .0110, lambda x, y, z: mix(lumpy(0xF8EDD0, 0xDCC698, .5, 60)(x, y, z), 0xB99A62, .6 * (np.hypot(x, y) < .008))); c.torus((0, 0, .040), .0114, .0018, 0xB4402E); [c.line([(0, -.011, .040), (s * .007, -.013, .046), (s * .009, -.013, .038), (0, -.012, .040)], .0012, 0xB4402E) for s in (1, -1)]
    def glass():
        P = [(.0001, .001), (.026, .001), (.0315, .005), (.0320, .012), (.0320, .082), (.029, .096), (.018, .110), (.0118, .118), (.0112, .134), (.0135, .136), (.0135, .141), (.0100, .142)]; n = 28; v = [(r * math.cos(i * tau / n), r * math.sin(i * tau / n), z) for r, z in P for i in range(n)]; f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(P) - 1) for i in range(n)]
        me = bpy.data.meshes.new('b'); me.from_pydata(v, [], f); o = bpy.data.objects.new('b', me); bpy.context.collection.objects.link(o); only(o); bpy.ops.object.shade_smooth(); return o
    p.glass('BottleGlass', glass, (.62, .86, .74), .34)
@prop('keeps', 'Deco_sword', .0024)
def sword(p):   # a knight's own, on two iron hooks over an oak board
    c = p.part('Board', 2300, .0030); O = [(-.560, -.060), (-.545, -.085), (-.500, -.100), (.500, -.100), (.545, -.085), (.560, -.060), (.560, .060), (.545, .085), (.500, .100), (-.500, .100), (-.545, .085), (-.560, .060)]
    c.slab(O, .028, walnut(0), (0, -.014, 0), .004); P2 = np.array(O); c.P(lambda x, y, z: smax(np.abs(poly2(x, z, P2) + .020) - .0045, np.abs(y + .0280) - .0040, .002), lumpy(0xDDB054, 0xA47A28, .5, 60), (-.56, .56, -.034, -.022, -.10, .10))
    for s in (1, -1): c.ball((s * .520, -.030, 0), (.013, .008, .013), 0xE4BC60)
    for x in (-.300, .260): c.line([(x, -.024, -.044), (x, -.060, -.046), (x, -.100, -.040), (x, -.108, -.012), (x, -.106, .004)], .0078, lumpy(0x3E3A40, 0x232126, .5, 60), .0060); c.box((x, -.030, -.066), (.030, .010, .044), IRON, .004)
    s_ = p.part('Sword', 3200, .0018); Y = -.0745; steel = lambda x, y, z: mix(lumpy(0xDCE4EA, 0xA9B4BE, .4, 24)(x, y, z), 0x8E9AA6, .75 * (np.abs(z) < .0052) * (x < .30)); gold = lumpy(0xE8BE5C, 0xAC7E2A, .5, 70)
    def blade(x, y, z): w = np.where(x < .43, .0265 - .010 * np.clip((x + .23) / .66, 0, 1), np.maximum(.0165 * (1 - ((x - .43) / .092)), 0)); t = .0062 * np.clip(1 - np.abs(z) / np.maximum(w, 1e-4), 0, 1) + .0014 - .0022 * np.exp(-(z / .0045) ** 2) * (x < .30); return smax(smax(np.abs(z) - w, np.abs(y - Y) - t, .001), np.maximum(-.235 - x, x - .521), .001)
    s_.P(blade, steel, (-.236, .522, Y - .010, Y + .010, -.028, .028)); s_.box((-.224, Y, -.0170), (.024, .034, .034), gold, .006)
    s_.line([(-.268, Y, -.110), (-.246, Y, -.075), (-.240, Y, 0), (-.246, Y, .075), (-.268, Y, .110)], .0112, gold, n=6); [s_.ball((-.271, Y, q * .114), (.0165, .0130, .0150), gold) for q in (1, -1)]; s_.ball((-.243, Y - .012, 0), (.0110, .0060, .0110), 0xB42C34, .001)
    s_.rod((-.252, Y, 0), (-.436, Y, 0), .0165, lambda x, y, z: mix(leather(0x6E3A26, 0x42200F)(x, y, z), 0xE8BE5C, .95 * (np.abs(((x * 1.0 + .010 * np.arctan2(y - Y, z) / pi) / .0200) % 1 - .5) < .09)), .0145)
    s_.P(lambda x, y, z: smax(np.hypot(x + .456, z) - .0300, np.abs(y - Y) - .0125, .006), gold, (-.488, -.424, Y - .014, Y + .014, -.031, .031)); s_.ball((-.456, Y - .0125, 0), (.0150, .0060, .0150), lambda x, y, z: mix(paint(len(x), 0xB42C34), 0xF08A8E, 1 - ss(np.hypot(x + .461, z - .005), .001, .005)))
    s_.line([(-.470, Y - .006, -.024), (-.480, Y - .010, -.060), (-.476, Y - .006, -.096)], .0036, 0xC03A32); s_.ball((-.476, Y - .006, -.098), .0088, 0xE8BE5C); s_.P(lambda x, y, z: smax(np.hypot(x + .476, y - Y + .006) - .0085 - .10 * (-.102 - z) - .0012 * np.sin(np.arctan2(y - Y + .006, x + .476) * 14), np.maximum(z + .102, -.150 - z), .002), stripes(0xC83E34, 0x8E2420, .004, 0), (-.492, -.460, Y - .024, Y + .012, -.150, -.100))


# ================================================================ the first night (docs/superpowers/specs/2026-12-26-first-night-design.md): what you buy at Pruitt's, and what wakes the inn
def wheat_(c, p): [c.ball((p[0] + s * .008, p[1], p[2] + k * .013), (.0065, .005, .010), 0xD9A23C) for s in (-1, 1) for k in (-1, 0, 1)]; c.rod((p[0], p[1], p[2] - .03), (p[0], p[1], p[2] + .024), .003, 0xB07C2A)
def inked(col, txt, at, size, ink, up=False):   # letters printed flat on what they stand on, never raised (Kevin, 2026-12-26); at: their middle, on the front (or lying, on top)
    f = word(txt, size, os.path.join(HERE, 'fonts', FONTS['round'])); base = col if callable(col) else (lambda x, y, z: paint(len(x), col))
    return lambda x, y, z: mix(base(x, y, z), ink, ((z > at[2]) if up else (y < at[1])) * (1 - ss(f(x - at[0], (y - at[1]) if up else (z - at[2])), -.0003, .0005)))
@prop('groceries', 'Grocery_flour', .0018)
def flour_sack(p):   # build_grocery_inside.py's shelf sack, on its own
    c = p.part('Sack', 1100); col = lumpy(0xF1EAD8, 0xD2C6A8, .5, 14); top = lumpy(0xF1EAD8, 0xCBBE9C, .6, 14)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .100), (.066, .042, .100), .020) - .0035 * noise(x, y, z, 48), inked(col, 'FLOUR', (0, -.030, .058), .022, 0x3E6E9E), (-.072, .072, -.048, .048, 0, .205), .004); c.rod((-.052, 0, .204), (.052, 0, .204), .017, top, k=.008)
    c.line([(-.050, -.017, .208), (0, -.019, .204), (.050, -.017, .208)], .0022, 0xC9BB98); wheat_(c, (0, -.044, .118))
@prop('groceries', 'Grocery_oats', .0018)
def oats_box(p):
    c = p.part('Box', 1000); w, d, h = .130, .080, .205; blue = lumpy(0x3E6E9E, 0x2C5278, .4, 14)
    c.box((0, 0, 0), (w, d, h), inked(blue, 'OATS', (0, -d / 2 + .010, h * .20), .030, CREAM), .010, .002, .001); c.box((0, 0, h - .030), (w + .003, d + .003, .012), 0x2C5278, .004); c.box((0, -d / 2, h * .36), (w - .030, .010, h * .40), CREAM, .006); c.box((0, d / 2, h * .20), (w - .034, .008, h * .50), CREAM, .006)
    q = (0, -d / 2 - .006, h * .56); c.slab([(-.030, .012), (-.022, -.014), (.022, -.014), (.030, .012)], .012, 0x3E6E9E, q, .003); c.ball((q[0], q[1], q[2] + .014), (.026, .007, .010), 0xE9C98A)
def carrot_(c, a, yaw, pitch, L=.150, r=.0165, tops=True, seed=0):   # one carrot, its shoulder at a, its tip away along yaw (down by pitch); leaves the other way
    with c.at(a, ay=pitch, az=yaw):
        def d(x, y, z): t = np.clip(x / L, 0, 1); return smax(np.hypot(y, z) - (r * (1 - t) ** .62 + .0018) + .0009 * (np.sin(x * 300 + 2 * np.sin(np.arctan2(y, z) * 2 + seed)) > .82), np.abs(x - L / 2) - L / 2 - .002, .008)
        c.P(d, lambda x, y, z: mix(lumpy(0xE27A28, 0xB9531A, .4, 70)(x, y, z), 0xA3481A, .6 * (np.sin(x * 300 + 2 * np.sin(np.arctan2(y, z) * 2 + seed)) > .80)), (-.004, L + .004, -r - .004, r + .004, -r - .004, r + .004))
        if tops:
            for i, (yy, zz, l) in enumerate(((-.018, .010, .062), (.018, .012, .058), (.002, .026, .066))):
                e = np.array([-l, yy, zz]); c.line([(0, 0, 0), e * .5 + (0, 0, .006), e], .0032, 0x5E8E3E, .0018)
                for t in (.5, .72, .92, 1.08):
                    for s in (1, -1): c.ball(e * t + np.array([0, s * .0070, .004]), (.0078, .0066, .0056), lumpy(0x6FA046, 0x40702C, .6, 150), .003)
@prop('groceries', 'Grocery_carrots', .0016)
def bunch(p):   # three, tied with string; lying along x, tops to -x
    c = p.part('Bunch', 2600)
    for i, (y, z, yaw, L) in enumerate(((-.020, .018, 7, .150), (.021, .018, -8, .158), (0, .047, 1, .146))): carrot_(c, (-.060, y, z), yaw, 4 if i == 2 else 0, L, seed=i * 2.1)
    c.P(lambda x, y, z: np.hypot(np.hypot(np.maximum(np.abs(y) - .008, 0), z - .034) - .0335, x + .046) - .0030, lumpy(0xD9C7A0, 0xA98F5E, .5, 200), (-.054, -.038, -.060, .060, -.004, .072)); c.ball((-.046, -.012, .068), (.006, .009, .005), 0xD9C7A0); [c.line([(-.046, -.012, .068), (-.040 + s * .010, -.030, .066), (-.044 + s * .020, -.044, .054)], .0022, 0xD9C7A0) for s in (0, 1)]
@prop('groceries', 'Grocery_crate', .0034)
def carrot_crate(p):   # the shop's crate of them, tipped to the shop on two feet
    c = p.part('Crate', 5200); W, D = .52, .40; rng = np.random.default_rng(4)
    for x in (-W / 2 + .03, W / 2 - .03):
        c.box((x, .14, 0), (.045, .045, .36), oak(2), .010); c.box((x, -.13, 0), (.045, .045, .24), oak(2), .010)
    c.rod((-W / 2 + .03, -.13, .10), (W / 2 - .03, -.13, .10), .014, OAK_D)
    with c.at((0, 0, .27), ax=20):
        c.box((0, 0, 0), (W, D, .020), oak(), .006)
        for k in range(2): [c.box((0, s * D / 2, .022 + k * .068), (W + .02, .018, .058), oak(), .006) for s in (1, -1)]; [c.box((s * W / 2, 0, .022 + k * .068), (.018, D, .058), oak(1), .006) for s in (1, -1)]
        c.box((0, 0, .02), (W - .03, D - .03, .055), lumpy(STRAW, STRAW_D, .8, 60), .010, sag=.004)
        for lay in range(2):
            for i in range(7 - lay): carrot_(c, ((i - (6 - lay) / 2) * .068 + rng.uniform(-.006, .006), .055 + rng.uniform(-.012, .012), .102 + lay * .036), -90 + rng.uniform(-9, 9), 2, .185, .024, True, i + lay * 3)
        c.box((0, -D / 2 - .012, .035), (.20, .010, .075), inked(CREAM, 'CARROTS', (0, -D / 2 - .012, .073), .028, 0xB9531A), .008)
@prop('groceries', 'Grocery_basket', .0019)
def shop_basket(p): market_basket(p.part('Basket', 5200), p.part('HandleCore', 1500, .0018))   # the shop's own (Kevin, 2026-12-26); the stack by its door is props_grocery's
@prop('groceries', 'Grocery_bag', .0016)
def paper_bag(p):   # brown paper, open, its rim pinked; two string handles that meet in the hand
    c = p.part('Bag', 2600); W, D, H = .137, .092, .270; pa, pd = 0xC89B64, 0x9A7040
    def d(x, y, z):
        q = .0010 * noise(x, y, z, 18); x, y = x + q + .0030 * np.sign(x) * np.exp(-(y / .012) ** 2) * (np.abs(x) > W * .8), y + q; w = 1 + .05 * z / H   # creased and dented, both faces together
        out = np.maximum(np.maximum(np.abs(x) - W * w, np.abs(y) - D * w), -z); inn = np.maximum(np.maximum(np.abs(x) - W * w + .0062, np.abs(y) - D * w + .0062), .008 - z)
        return smax(smax(out, -inn, .002), z - H + .006 * np.abs(((x + y) / .018) % 1 - .5) * 2, .001)
    font = os.path.join(HERE, 'fonts', FONTS['round']); name, kind = word("PRUITT'S", .029, font), word('GROCERY', .018, font)   # printed on, flat (Kevin, 2026-12-26)
    def printed(x, y, z):
        t, front = paper(x, y, z), y < -D * .9; ink = lambda f, z0: front * (1 - ss(f(x, z - z0), -.0004, .0006))
        return mix(mix(t, RED, ink(name, .165)), 0x3F7050, ink(kind, .128))
    paper = lambda x, y, z: mix(mix(lumpy(pa, pd, .5, 9)(x, y, z), 0xE0BC88, .4 * ss(noise(x, y, z, 26), .2, .9)), pd, .35 * (np.exp(-((z - H * .34) / .003) ** 2) + np.exp(-((np.abs(np.abs(x) - W) + np.abs(y)) / .004) ** 2)))
    c.P(d, printed, (-W - .016, W + .016, -D - .014, D + .014, -.002, H + .002), .002)
    h = p.part('HandleCore', 700, .0020)
    for s in (1, -1): h.line([(-.050, s * D * 1.04, H - .035), (-.050, s * D * 1.02, H + .010), (-.040, s * .022, H + .075), (0, s * .0055, H + .092), (.040, s * .022, H + .075), (.050, s * D * 1.02, H + .010), (.050, s * D * 1.04, H - .035)], .0052, lumpy(0xE6D3A8, 0xB79C68, .7, 180), n=7)
@prop('groceries', 'Grocery_coins', .0010)
def coins(p):   # what you owe Walt, in a little heap
    c = p.part('Coins', 420)
    for x, y, z, r, k in ((0, 0, 0, .017, 0xD9A53C), (.026, .010, 0, .015, 0xC98A34), (-.022, .014, 0, .015, 0xE2B450), (.004, -.026, 0, .016, 0xC98A34), (.002, .002, .0056, .016, 0xE2B450), (.004, 0, .0112, .015, 0xD9A53C)): c.cyl((x, y, z), r, .0052, k, .0014, .0006); c.cyl((x, y, z + .0040), r * .62, .0020, 0xF0CC70, .0006, .0004)
@prop('coin', 'Grocery_coin', .00022)
def coin(p):   # one of them: struck gold with a milled edge, a raised rim and a ring of beads; the cabin in the snow on one side, a snowflake on the other
    c = p.part('Coin', 420); R, M = .0165, .0026; on = lambda d: 1 - ss(d, -.00022, .00022)
    def cabin(x, y):
        y = y + .0012; u = np.abs(x); wall = np.maximum(u - .0052, np.abs(y + .0016) - .0026); roof = np.maximum(-(y - .0008), (y - .0066) * .74 + u * .67)
        gaps = np.minimum(np.maximum(np.abs(x - .0016) - .0011, np.abs(y + .0022) - .0020), np.maximum(np.abs(x + .0024) - .0011, np.abs(y + .0012) - .0011))
        stack = np.maximum(np.abs(x - .0030) - .0008, np.abs(y - .0052) - .0022); snow = np.abs(y + .0054 - .0004 * np.sin(x * 900)) - .0006 + .5 * np.maximum(u - .0095, 0)
        pine = np.min([np.maximum(-(y - q), (y - q - .0034) * .55 + np.abs(u - .0086) * .84) for q in (-.0042, -.0020, .0002)], 0)
        return np.maximum(np.maximum(on(np.minimum(wall, stack)) * .8, on(roof)) * (1 - .9 * on(gaps)), np.maximum(on(snow) * .7, on(pine) * .85))
    def flake(x, y):
        r = np.hypot(x, y); a = np.abs((np.arctan2(y, x) / tau * 6) % 1 - .5) * tau / 6; u, v = r * np.cos(a), r * np.sin(a)
        arm = np.maximum(v - .00062, u - .0108); twigs = np.min([np.maximum(np.abs((v - (u - q) * 1.5) * .55) - .00050, np.maximum(u - q - w, q - u)) for q, w in ((.0036, .0016), (.0064, .0020))], 0)
        return on(np.minimum(np.minimum(arm, twigs), r - .0016))
    def high(x, y, z):   # 0 the sunk field .. 1 the rim's top
        r = np.hypot(x, y); bead = np.hypot(r - .0128, ((np.arctan2(y, x) / tau * 40) % 1 - .5) * tau / 40 * .0128); top = np.where(z > M, cabin(x, y), flake(x, y))
        return np.maximum(ss(r, .0138, .0143), np.maximum(.75 * (1 - ss(bead, .0002, .00078)), .85 * top * (r < .0120)))
    def d(x, y, z): r = np.hypot(x, y); return smax(r - R + .00026 * (1 - np.abs(np.sin(np.arctan2(y, x) * 45))), np.abs(z - M) - .0015 - .0011 * high(x, y, z), .0007)
    c.P(d, lambda x, y, z: mix(mix(paint(len(x), 0xC9892E), 0xF2BC48, ss(high(x, y, z), .05, .6)), 0xFFE79C, .9 * ss(high(x, y, z), .6, 1)), (-R, R, -R, R, 0, 2 * M), .0001)
@prop('groceries', 'Wake_match', .0008)
def match(p):   # a long fireside match, standing on its end
    c = p.part('Match', 500); c.box((0, 0, 0), (.0056, .0056, .118), lumpy(0xE8CE9C, 0xC9A468, .5, 160), .0012); c.ball((0, 0, .121), (.0062, .0062, .0092), 0xB5342A, .002)
@prop('groceries', 'Wake_matchbox', .0012)
def matchbox(p):   # lying flat, its drawer comes out along +x
    c = p.part('Sleeve', 900); W, D, H = .140, .062, .030; red = lumpy(0xB5432F, 0x86301F, .4, 30)
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, H / 2), (W / 2, D / 2, H / 2), .004), -rbox(x, y, z, (0, 0, H / 2), (W, D / 2 - .0034, H / 2 - .0034), .002), .001), red, (-W / 2, W / 2, -D / 2, D / 2, 0, H))
    [c.box((0, s * D / 2, .006), (W - .010, .0024, H - .012), 0x3A2A26, .001) for s in (1, -1)]
    with c.at((0, 0, H)): c.flat([(-.052, -.021), (.052, -.021), (.052, .021), (-.052, .021)], .0012, inked(CREAM, 'ADA', (-.016, .000, -.001), .021, 0x86301F, up=True)); c.ball((.034, 0, .001), (.009, .013, .0030), 0xE9963A); c.ball((.032, -.001, .003), (.005, .008, .0024), 0xF6D070)
    e = p.part('Drawer', 700, pivot=('DrawerAt', (0, 0, 0))); w = W / 2 - .001
    e.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, H / 2 - .001), (w, D / 2 - .0050, H / 2 - .0055), .002), -rbox(x, y, z, (0, 0, H / 2 + .008), (w - .004, D / 2 - .0085, H / 2 - .002), .002), .001), lumpy(0xEAD9B2, 0xC7AE7C, .5, 40), (-w, w, -D / 2, D / 2, 0, H))
    for i in range(6): y = (i - 2.5) * .0078; e.box((-.004, y, .010 + .003 * (i % 2)), (.108, .0046, .0046), 0xE8CE9C, .001); e.ball((.054, y, .0125 + .003 * (i % 2)), (.0058, .0040, .0042), 0xB5342A)
@prop('groceries', 'Wake_leaf', .0016)
def dry_leaf(p):   # a dry maple leaf blown in, curled; lying flat
    c = p.part('Leaf', 160); P = []
    for a, r in ((-90, .012), (-62, .026), (-40, .020), (-15, .044), (8, .024), (28, .046), (50, .024), (90, .056)): P.append((r * math.cos(math.radians(a)), r * math.sin(math.radians(a))))
    P = np.array(P + [(-x, y) for x, y in P[1:-1][::-1]]); up = lambda x, y: .012 * (x / .045) ** 2 + .010 * (y / .05) ** 2 * (y > 0) + .003 * np.sin(x * 90)
    c.P(lambda x, y, z: smax(poly2(x, y, P) - .002, np.abs(z - up(x, y) - .002) - .0020, .001), lambda x, y, z: mix(lumpy(0xC2702E, 0x8E4420, .7, 40)(x, y, z), 0x6E3418, .7 * (np.minimum(np.abs(x), np.abs(np.abs(x) - np.abs(y) * .9)) < .0016)), (-.052, .052, -.016, .060, -.004, .034)); c.line([(0, -.008, .002), (.004, -.026, .003), (.002, -.040, .008)], .0018, 0x6E3418)


@prop('keys', 'Wake_keys', .0008)
def car_keys(p):   # the wagon's, hanging from the top of their ring (Christian, 2026-12-26): two keys and Ada's carved cat on a loop of red wool
    c = p.part('Keys', 2400); brass = lumpy(0xE0B04E, 0xA67A28, .5, 130); steel = lumpy(0xC9D0D6, 0x8E989F, .4, 120); R = .0165
    c.torus((0, 0, -R), R, .0017, steel, axis=1)
    def key(ang, y, col, L, teeth):
        with c.at((0, y, -2 * R + .002), ay=ang):
            c.P(lambda x, y, z: smax(smax(np.hypot(x, z + .0125) - .0125, np.abs(y) - .0017, .001), .0042 - np.hypot(x, z + .0065), .0008), col, (-.014, .014, -.003, .003, -.027, .001))
            c.box((0, 0, -.024 - L), (.0062, .0032, L + .002), col, .0010)
            for i, w in enumerate(teeth): c.box((.0042, 0, -.024 - L + .003 + i * .0062), (w, .0030, .0036), col, .0006)
    key(30, -.0035, brass, .042, (.007, .005, .008, .005, .007)); key(-30, .0035, steel, .036, (.005, .008, .006, .008))
    c.rod((0, -.001, -2 * R + .002), (.001, -.008, -.046), .0015, 0xB4402E)
    wood_ = lumpy(0xC98F52, 0x8A5A2C, .6, 60); y = -.0125   # the cat: a round head with ears and two dots for eyes
    k = .80; F = lambda z: (z + .058) / k   # the head's own height, from its middle
    c.P(lambda x, yy, z: smin(smax(np.hypot(x / k * .92, F(z)) - .0165, np.abs(yy - y) - .0040, .003), smax(np.abs(np.abs(x / k) - .0100) + (F(z) - .0120) * .55 - .0056, np.maximum(np.abs(yy - y) - .0036, .0095 - F(z)), .002), .002), wood_, (-.018, .018, y - .006, y + .006, -.076, -.034))
    [c.ball((s * .0046, y - .0042, -.0568), (.0017, .0012, .0021), 0x2A1C14, .0004) for s in (1, -1)]; c.ball((0, y - .0044, -.0615), (.0018, .0012, .0013), 0xB4402E, .0004)
@prop('keys', 'Wake_keyhook', .0014)
def key_hook(p):   # the board by the door they hang on, its back flat on the wall at y 0; a hook in the middle, 24 mm out
    c = p.part('Hook', 1500); W, H, T = .105, .062, .016; brass = lumpy(0xD9A648, 0x94701F, .5, 120)
    c.box((0, -T / 2, -H * .30), (2 * W, T, H), walnut(0), .007)
    for x in (-.066, 0, .066):
        c.ball((x, -T, -.0005), (.0085, .0040, .0085), brass, .001); c.line([(x, -T, -.0005), (x, -T - .010, -.0050), (x, -T - .018, -.0040), (x, -T - .021, .0050)], .0027, brass, .0022)


# ================================================================ the tall plant by the bed
@prop('plant', 'Item_bigplant', .0050)
def big_plant(p):   # a fig as tall as a guest, broad leaves up three stems, in a woven basket (Christian, 2026-12-27: instead of the Christmas tree)
    c = p.part('Basket', 3200, .0042); H, ROW = .36, .030; R = lambda z: .172 + .046 * np.sin(pi * np.clip(z / H, 0, 1) * .82)
    def weave(x, y, z): k = np.floor(z / ROW); return np.sin(np.arctan2(y, x) * 20 + pi * k) * np.cos(pi * (z / ROW - k - .5))
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - R(z)) - .011 - .0055 * weave(x, y, z), np.abs(z - H / 2) - H / 2, .008),
        lambda x, y, z: mix(mix(lumpy(0xC79A5C, 0x9A6C38, .5, 30)(x, y, z), 0xE6C68C, .55 * ss(weave(x, y, z), .1, 1)), 0x5E3E20, .55 * ss(-weave(x, y, z), .2, 1)), (-.24, .24, -.24, .24, 0, H + .01))
    c.torus((0, 0, H), .197, .016, grain(0xB98A4E, 0x7E5630, 0)); c.cyl((0, 0, 0), .172, .020, 0x7E5630, .006)
    for g in (-1, 1): c.line(curve([(g * .196, -.055, H - .05), (g * .232, -.045, H + .035), (g * .236, 0, H + .062), (g * .232, .045, H + .035), (g * .196, .055, H - .05)], 4), .0105, grain(0xB98A4E, 0x7E5630, 0))
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .20, np.abs(z - .305) - .014 - .004 * noise(x, y, z, 70), .004), lumpy(0x4A3020, 0x2A190E, .7, 120), (-.20, .20, -.20, .20, .28, .335))
    for i in range(20): a = i * 2.4; r = .05 + .12 * ((i * 7) % 10) / 10; c.ball((r * math.cos(a), r * math.sin(a), .320), (.019, .014, .010), grain(0x8A5C38, 0x5A3820, 0), .002)
    g = p.part('NoColLeaves', 20000, .0046); rs = random_.Random(12)
    for s, (lean, az, top, n) in enumerate(((.05, 70, 1.80, 25), (.17, 200, 1.50, 20), (.18, 325, 1.22, 17))):
        a = math.radians(az); u = np.array([math.cos(a), math.sin(a), 0]); T = curve([u * .030 + (0, 0, .30), u * (.03 + lean * .35) + (.012, -.010, .30 + (top - .30) * .35), u * (.03 + lean * .75) + (-.010, .012, .30 + (top - .30) * .70), u * (.03 + lean) + (0, 0, top)], 10)
        g.line(T[::4], .0185, grain(0x8A6A48, 0x5A4028, 2), .0095)
        for i in range(n):
            t = .24 + .76 * (i + .4) / n; q = T[int(t * (len(T) - 1))]; yaw = az + i * 137.5 + rs.uniform(-14, 14); L = .330 * (1.06 - .34 * t) * rs.uniform(.90, 1.10); up = 8 + 50 * t ** 2 + rs.uniform(-6, 6); y = math.radians(yaw)
            b = q + np.array([math.cos(y) * .046, math.sin(y) * .046, .022]); g.rod(q, b, .0062, 0x7E9A4A, .0050); young = t > .86
            leaf(g, b, yaw, up, L, L * .36, 0x74A84C if young else 0x3E7A40 if rs.random() < .6 else 0x558F48, 0x3E7236 if young else 0x22502C, .34, .0062, roll=rs.uniform(-12, 12))
        for k in range(3): leaf(g, T[-1], az + 120 * k + 40, 66, .13, .036, 0x8ABA58, 0x4E8038, .12, .0060)   # the new ones at the tip


# ================================================================ the birds (Christian, 2026-12-27: "remodel the birds in clay")
def fowl(p, body, head, neck, wing, tail, leg, beak, eye, cols, feet, tris):
    """A rolled body, a ball of a head, pinched beak, pressed-in feathers. Facing -Y, its feet on z 0. The pivots are the ones birds.gd and town_birds.gd turn:
    Head, Tail, WingL (-X), WingR. body/head: (middle, radii); neck/wing/tail: where they pivot; wing also its size; beak: (length, thickness)."""
    (BC, BR), (HC, HR) = body, head; (WX, WY, WZ), (WL, WH) = wing; bodyc, headc, wingc, tailc = cols
    c = p.part('Body', tris)
    def d(x, y, z):
        e = smin(ell(x, y, z, BC, BR), cap(x, y, z, (0, BC[1] + BR[1] * .55, BC[2] + BR[2] * .05), (0, tail[1] + .01, tail[2]), BR[0] * .55, BR[0] * .26), BR[0] * .5)   # the rump runs into the tail
        return smin(e, cap(x, y, z, (0, BC[1] - BR[1] * .45, BC[2] + BR[2] * .3), (0, (neck[1] + HC[1]) / 2, (neck[2] + HC[2]) / 2 - HR[2] * .25), BR[0] * .62, HR[0] * .74), BR[0] * .5) - BR[0] * .022 * noise(x, y, z, 1.2 / BR[0])
    m = BR[0] * .5; c.P(d, bodyc, (-BR[0] - m, BR[0] + m, HC[1] - m, tail[1] + m, BC[2] - BR[2] - m, HC[2] + m))
    c = p.part('Legs', tris // 6)   # their own, so that a bird in the air can draw them in
    for g in (-1, 1):   # of wire, three toes forward and one back
        x = g * leg[0]; f = (x * 1.15, leg[1] - .1 * leg[2], leg[3] * 1.1); c.rod((x, leg[1], leg[2]), f, leg[3], feet, k=.001)
        for a in (-32, 0, 32, 180): r = math.radians(a); L = leg[4] * (.7 if a == 180 else 1); c.rod(f, (f[0] + math.sin(r) * L, f[1] - math.cos(r) * L, leg[3] * .8), leg[3] * .95, feet, leg[3] * .6, k=.001)
    h = p.part('HeadClay', tris // 2, pivot=('Head', neck)); h.P(lambda x, y, z: ell(x, y, z, HC, HR) - HR[0] * .02 * noise(x, y, z, 1.5 / HR[0]), headc, (-HR[0] * 1.2, HR[0] * 1.2, HC[1] - HR[1] * 1.2, HC[1] + HR[1] * 1.2, HC[2] - HR[2] * 1.2, HC[2] + HR[2] * 1.2))
    y = HC[1] - HR[1] * .86; z = HC[2] - HR[2] * .10; h.line([(0, y + beak[0] * .25, z), (0, y - beak[0] * .45, z - beak[1] * .05), (0, y - beak[0], z - beak[1] * .55)], beak[1], beak[2], beak[1] * .30, k=beak[1] * .25)
    for g in (-1, 1):
        q = np.array([g * .74, -.60, .22]); q = q / np.linalg.norm(q); e = tuple(np.array(HC) + q * np.array(HR) * .92); h.ball(e, (eye, eye, eye), 0x17110F, .0004); w = tuple(np.array(e) + np.array([g * .55, -.55, .62]) * eye * .82); h.ball(w, (eye * .30,) * 3, 0xFFF8EA, .0002)
    t = p.part('TailClay', tris // 5, pivot=('Tail', tail)); TL, TW = p.tail_size
    def fan(x, y, z): u = (y - tail[1]) / TL; w = TW * (.62 + .38 * np.clip(u, 0, 1)); q = tail[2] - .30 * (y - tail[1]); return smax(smax(np.abs(x) - w, np.abs(y - tail[1] - TL * .42) - TL * .58, TW * .5), np.abs(z - q) - TW * .20 - TW * .05 * np.cos(x / TW * 3 * pi), TW * .12)
    t.P(fan, tailc, (-TW * 1.4, TW * 1.4, tail[1] - TL * .3, tail[1] + TL * 1.1, tail[2] - TL * .5, tail[2] + TL * .25))
    for g, n in ((-1, 'L'), (1, 'R')):   # a folded wing: a flat teardrop, its tip to the tail, the feathers' edges pressed in
        w = p.part('Wing%sClay' % n, tris // 3, pivot=('Wing' + n, (g * WX, WY, WZ)))
        def leafw(x, y, z, g=g):
            u = np.clip((y - WY + WL * .28) / WL, 0, 1); half = WH * np.sin(pi * np.clip(.10 + .86 * u, 0, 1)) ** .7 * (1 - .35 * u); mid = WZ - WH * .30 - WL * .10 * u; X = g * x - WX + .10 * WL * u ** 2 - BR[0] * .02
            v = (z - mid) / WH; groove = WH * .035 * ss(u, .30, .45) * (np.cos((v * 2.6 + u * 1.2) * tau) > .80)
            return smax(smax(np.abs(z - mid) - half, np.abs(y - WY - WL * .22) - WL * .5, WH * .3), np.abs(X) - WH * .24 + groove, WH * .22)
        w.P(leafw, lambda x, y, z: wingc(x, y, z, np.clip((y - WY + WL * .28) / WL, 0, 1), (z - WZ + WH * .3) / WH), tuple(sorted((g * (WX - WL * .22 - WH * .5), g * (WX + WH * .6)))) + (WY - WL * .36, WY + WL * .80, WZ - WH * 1.7, WZ + WH * .9))
@prop('birds', 'Prop_bird', .0013)
def chickadee(p):   # black cap and bib, white cheeks, buff sides
    HC, HR = (0, -.046, .117), (.0345, .0345, .0325); p.tail_size = (.062, .0125)
    def headc(x, y, z):
        a = lumpy(0x2B2A2E, 0x1B1A1E, .4, 90)(x, y, z); u = (z - HC[2]) / HR[2]; return mix(a, 0xF4F1EA, ss(.16 - u, 0, .10) * ss(u, -.62, -.52) * ss(np.abs(x) / HR[0], .22, .36))
    def bodyc(x, y, z): return mix(mix(mix(lumpy(0x8B939C, 0x6F7883, .5, 60)(x, y, z), 0xE9D3AE, ss(.078 - z, -.006, .012)), 0xF6EEDF, ss(.024 - np.abs(x), 0, .012) * ss(.070 - z, 0, .012)), 0x2B2A2E, ss(-y, .038, .046) * ss(z, .072, .080))
    def wingc(x, y, z, u, v): return mix(lumpy(0x6E7884, 0x4E5762, .5, 80)(x, y, z), 0xDDE2E6, .8 * (np.abs(u - .42) < .035) + .5 * (u > .5) * (np.abs(v + .55) < .10))
    fowl(p, ((0, .004, .063), (.0405, .053, .0395)), (HC, HR), (0, -.04, .10), ((.040, 0, .09), (.092, .0215)), (0, .06, .06), (.016, .004, .034, .0026, .017), (.017, .0062, 0x3A3436), .0062, (bodyc, headc, wingc, lumpy(0x5F6873, 0x454D57, .5, 90)), 0x4A4348, 3000)
@prop('birds', 'Prop_pigeon', .0022)
def pigeon(p):   # blue-grey, a green and plum neck, two dark bars on the wing
    HC, HR = (0, -.108, .236), (.0325, .0365, .0325); p.tail_size = (.125, .030)
    sheen = lambda x, y, z: mix(paint(len(x), 0x4E8C74), 0x8A5A8C, ss(np.sin(z * 90 + x * 25), -.5, .6))
    headc = lambda x, y, z: mix(lumpy(0x66738A, 0x515C72, .5, 60)(x, y, z), 0x4E8C74, .7 * ss(.214 - z, 0, .010))
    bodyc = lambda x, y, z: np.where((ss(-y, .055, .080) * ss(z, .135, .160) > .5)[:, None], sheen(x, y, z), lumpy(0x9BA6B6, 0x7F8A9C, .5, 40)(x, y, z))
    wingc = lambda x, y, z, u, v: mix(mix(lumpy(0xB4BDC9, 0x98A2B1, .5, 45)(x, y, z), 0x3B414D, 1.0 * ((np.abs(u - .50 + .10 * v) < .035) | (np.abs(u - .66 + .10 * v) < .035))), 0x4A515E, ss(u, .84, .90))
    fowl(p, ((0, .004, .128), (.066, .100, .064)), (HC, HR), (0, -.084, .212), ((.060, -.03, .155), (.235, .050)), (0, .11, .132), (.027, .006, .070, .0052, .034), (.030, .0082, 0x4A4550), .0068, (bodyc, headc, wingc, lambda x, y, z: mix(lumpy(0x8994A4, 0x707B8C, .5, 50)(x, y, z), 0x3B414D, ss(y, .200, .206))), 0xC4604E, 3400)
@prop('birds', 'Prop_crow', .0026)
def crow(p):   # black with a blue light in it, a heavy bill
    HC, HR = (0, -.142, .292), (.041, .050, .0405); p.tail_size = (.165, .034); ink = lumpy(0x2C2F3A, 0x1D1F28, .5, 40)
    fowl(p, ((0, .006, .172), (.071, .122, .070)), (HC, HR), (0, -.108, .268), ((.066, -.04, .212), (.315, .058)), (0, .15, .184), (.030, .010, .110, .0062, .044), (.066, .0145, 0x24242B), .0075, (ink, ink, lambda x, y, z, u, v: mix(lumpy(0x343A4C, 0x20232E, .5, 40)(x, y, z), 0x4B5570, .5 * (np.cos((v * 2.6 + u * 1.2) * tau) > .45)), ink), 0x2A282C, 3400)


# ================================================================ the firewood and the chopping block (Christian, 2026-12-27)
# A log's cut ends: year rings round a heart a little off the middle, and drying cracks running out from it. u, v across the log.
def rings(u, v, pale=0xDDB27A, dark=0xA8733F, step=.017, cracks=((.4, .8), (2.6, .6), (4.5, .7)), R=.105):
    u, v = u - .06 * R, v + .05 * R; r = np.hypot(u, v); a = np.arctan2(v, u); w = r + .003 * np.sin(a * 3 + 1) + .0018 * np.sin(a * 7)
    q = mix(paint(len(u), pale), dark, .62 * ss(np.sin(w / step * tau), .25, .95)); q = mix(q, dark, .55 * ss(.16 * R - r, 0, .05 * R))
    for b, L in cracks: q = mix(q, 0x4A2E1A, .85 * (np.abs(np.angle(np.exp(1j * (a - b)))) * r < .0022 * (1 - r / (L * R))) * (r < L * R))
    return q
BARK = {'': (0x6E4A32, 0x3E281B), 'birch': (0xEDE6DA, 0xCFC4B4)}
def bark_tone(kind, l, u, v):   # l along the log
    a = np.arctan2(v, u); h, d = BARK[kind]; q = mix(paint(len(l), h), d, .5 * ss(noise(l * .35, u, v, 60), -.1, .9))
    if not kind: return mix(q, 0x7F8A55, .42 * ss(noise(l + 2, u, v, 11) + .7 * noise(l, u, v, 47) + .4 * noise(l, u, v, 110), .75, 1.05))   # a little moss, in crumbs
    n = np.floor(l / .034); s = np.abs(np.sin(n * 12.9898 + 3) * 437.5453) % 1; c = np.abs(np.angle(np.exp(1j * (a - s * tau)))); w = .35 + .7 * ((s * 7.3) % 1)   # birch: short dark dashes round it
    return mix(q, 0x4B4038, .85 * ss(w - c, 0, .1) * (np.abs(l - (n + .5) * .034 - .008 * (s - .5)) < .0032))
def furrow(kind, l, u, v): return 0 if kind else .0045 * ss(np.sin(np.arctan2(v, u) * 13 + 1.3 * np.sin(l * 17) + 2 * noise(l * .4, u, v, 12)), .15, .9)
def round_log(c, kind, L=.225, R=.107):
    def d(x, y, z): r = np.hypot(y, z); e = r - R + furrow(kind, x, y, z) - .003 * noise(x, y, z, 14); return smax(e, np.abs(x) - L, .007)
    def col(x, y, z): r = np.hypot(y, z); return mix2(bark_tone(kind, x, y, z), rings(y, z, *((0xEBD3A6, 0xC39A62) if kind else ())), (np.abs(x) > L - .004) & (r < R - .011))
    c.P(d, col, (-L, L, -R - .006, R + .006, -R - .006, R + .006))
    if not kind:
        for x, a in ((-.07, .9), (.11, 3.4)):   # where a branch was
            q = np.array([x, R * math.cos(a), R * math.sin(a)]); o = np.array([.006, .010 * math.cos(a), .010 * math.sin(a)]); c.rod(q * (1, .9, .9), q + o, .020, lambda X, Y, Z: bark_tone('', X, Y, Z), .015, k=.012); c.ball(q + o * 1.25, .0115, 0xCF9F66, .003)
def mix2(a, b, m): m = m.astype(float)[:, None]; return a * (1 - m) + b * m
def wedge(c, kind, L, R, half, turn=0.0):
    """A piece split off a round, its length along X, its heart on the axis and its bark out along +Z; `half`: half its angle."""
    n = [np.array([math.cos(half), s * -math.sin(half)]) for s in (1, -1)]   # the two split faces' normals, in (y, z), leaning out
    def faces(x, y, z): f = [s * y * math.cos(half) - z * math.sin(half) for s in (1, -1)]; return np.maximum(*f) - .0035 * noise(x * .3, y, z, 45) - .0016 * np.sin(z * 240 + 3 * np.sin(x * 14))
    def d(x, y, z): e = np.hypot(y, z) - R + furrow(kind, x + turn, y, z) - .003 * noise(x + turn, y, z, 14); return smax(smax(e, faces(x, y, z), .008), np.abs(x) - L, .006)
    pale, dark = (0xF0DDB6, 0xD2B07C) if kind else (0xDDB07A, 0xB27F4A)
    def col(x, y, z):
        r = np.hypot(y, z); fresh = mix(paint(len(x), pale), dark, .7 * ss(np.sin(r * 330 + 1.6 * np.sin(x * 9 + turn * 40) + noise(x * .25, y, z, 40)), .1, .95))
        q = mix2(fresh, rings(y, z, pale, dark, cracks=(), R=R), np.abs(x) > L - .004); return mix2(q, bark_tone(kind, x + turn, y, z), r > R - .012)
    w = R * math.sin(min(half, pi / 2)) + .008; c.P(d, col, (-L, L, -w, w, -.012, R + .006))
for name_, kind_ in (('Item_log', ''), ('Item_birchlog', 'birch')):
    @prop('wood', name_, .0036)
    def log_(p, kind=kind_): round_log(p.part('LogBark', 1100), kind)
for name_, kind_ in (('Item_split', ''), ('Item_birchsplit', 'birch')):
    @prop('wood', name_, .0032)
    def split_(p, kind=kind_):   # a third of the block's log on its end, its middle on 0, its bark out along +X: the game throws three of them
        c = p.part('SplitPiece', 520); R = .107
        with c.at((-.551 * R, 0, 0), ay=90): wedge(c, kind, .225, R, tau / 6)
@prop('wood', 'Item_firewood', .0030)
def firewood(p):   # three pieces as the mitten holds them: two bark down, one bark up in the valley between
    c = p.part('SplitWood', 2000)
    for (x, y, z), ax, L, R, h, t in (((.010, -.064, .046), 158, .205, .112, .40, 0), ((-.014, .064, .046), -157, .198, .108, .39, .3), ((0, .002, .052), 3, .212, .110, .40, .7)):
        with c.at((x, y, z), ax=ax): wedge(c, '', L, R, h * 2 / 2 + .02, t)
@prop('wood', 'Item_stump', .0062)
def stump(p):   # the old round everything is split on. Its top is flat at .555: logs stand on it (chopping.gd, StumpTop)
    T, R = .555, .325; c = p.part('StumpTrunk', 3600); roots = ((.3, .16), (1.7, .12), (2.9, .17), (4.1, .13), (5.3, .15))
    def d(x, y, z):
        a = np.arctan2(y, x); r = np.hypot(x, y); low = ss(.24 - z, 0, .26); arm = sum(L * np.exp(-(np.angle(np.exp(1j * (a - b))) / .30) ** 2) for b, L in roots)
        e = r - R - low * (.025 + arm) + .015 * ss(np.sin(a * 17 + 1.2 * np.sin(z * 11) + 1.6 * noise(x, y, z * .4, 7)), .1, .9) - .008 * noise(x, y, z, 7); return smax(e * .9, z - T + .004, .014)
    c.P(d, lambda x, y, z: mix(bark_tone('', z, x, y), 0x7F8A55, .5 * ss(noise(x, y, z, 7) + .6 * noise(x, y, z, 37) + .4 * noise(x, y, z, 90) + ss(.2 - z, 0, .3), .75, 1.15)), (-.55, .55, -.55, .55, -.06, T), .008)
    rs = np.random.default_rng(4)
    for k in range(9): a, r = rs.uniform(0, tau), rs.uniform(.42, .60); c.box((r * math.cos(a), r * math.sin(a), .0), (.055, .022, .012), 0xD9AE76, .004)   # chips on the snow
    t = p.part('StumpTop', 900, vox=.0042); bites = ((.10, .06, .5, .085), (-.12, .05, 1.1, .07), (.02, -.14, .15, .095), (-.05, -.03, 2.2, .06), (.15, -.07, 2.7, .05))
    def cut(x, y): return np.max([ss(L - np.abs((x - a) * math.cos(b) + (y - e) * math.sin(b)), 0, .015) * ss(.011 - np.abs(-(x - a) * math.sin(b) + (y - e) * math.cos(b)), 0, .010) for a, e, b, L in bites], 0)   # axe bites
    def top(x, y, z): return smax(np.hypot(x, y) - R + .024 - .010 * noise(x, y, z * 0, 7), np.abs(z - T + .012) - .012 + .008 * cut(x, y), .004)
    t.P(top, lambda x, y, z: mix(rings(x, y, 0xD3A56E, 0x9A683A, .030, ((.4, .9), (2.5, .75), (4.4, .85), (5.6, .5)), R), 0xF0D3A0, .8 * ss(cut(x, y), .1, .5)), (-R, R, -R, R, T - .026, T))


# ================================================================ the lanterns
def tin(h=0x3B4A4C, d=0x263234): return lumpy(h, d, .5, 40)
def flame(h, r, z):   # a candle's flame, its foot at z
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=1, location=(0, 0, 0)); o = bpy.context.active_object
    for v in o.data.vertices: t = (v.co.z + 1) / 2; k = r * (1.25 - .75 * t) * (1 if t < .5 else 1 - (t - .5) * .7); v.co = (v.co.x * k, v.co.y * k, z + t * h)
    bpy.ops.object.shade_smooth(); return o
def moved(o, at): o.data.transform(Matrix.Translation(Vector(at))); return o
def chimney(prof):   # a glass turned from (radius, height), open at both ends
    P = turned(prof, 4); n = 28; vs = [(r * math.cos(k * tau / n), r * math.sin(k * tau / n), z) for r, z in P for k in range(n)]
    me = bpy.data.meshes.new('g'); me.from_pydata(vs, [], [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(P) - 1) for k in range(n)]); me.update()
    o = bpy.data.objects.new('g', me); bpy.context.collection.objects.link(o); only(o); bpy.ops.object.shade_smooth(); return o
def tongue(h, r, z, lean=.0032):   # an oil lamp's flame, its foot at z: round and full low down, drawn out to a tip that leans and curls. UV's V runs up it (lantern_flame.gdshader)
    P = turned([(.30, 0), (.72, .07), (.97, .19), (1, .31), (.86, .46), (.60, .62), (.34, .78), (.14, .91), (0, 1)], 4); n = 20; vs = []
    for q, t in P: e = lean * (math.sin(t * 4.4 - .5) * t * 1.1 + .4 * t * t); vs += [(r * q * math.cos(k * tau / n) + e, r * q * .86 * math.sin(k * tau / n) - e * .35, z + t * h) for k in range(n)]
    me = bpy.data.meshes.new('f'); me.from_pydata(vs, [], [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(P) - 1) for k in range(n)] + [tuple(range(n))[::-1]]); uv = me.uv_layers.new(name='UVMap').data
    for l in me.loops: i, k = divmod(l.vertex_index, n); uv[l.index].uv = (k / n, P[i][1])
    me.update(); o = bpy.data.objects.new('f', me); bpy.context.collection.objects.link(o); only(o); bpy.ops.object.shade_smooth(); return o
@prop('lanterns', 'Item_lantern', .0009)
def lantern(p):   # the storm lantern: its foot on 0, the top of its bail at .293 where every hook expects it, its flame's middle at .100 where the lights stand
    IRON_ = 0x34302E; red = lumpy(0xB23A2A, 0x86281C, .45, 55); brass = lumpy(0xDCA443, 0xB27A28, .5, 90); c = p.part('LanternBody', 9000, pivot=None); ring = lambda n, r, a0=0.0: [(r * math.cos(a0 + i * tau / n), r * math.sin(a0 + i * tau / n)) for i in range(n)]
    c.lathe([(0, .002)] + turned([(.047, .002), (.0555, .0055), (.0575, .013), (.0565, .023), (.0520, .032), (.0430, .0385), (.0330, .0415)]) + [(0, .043)], red, r=.0015)             # the oil tank
    c.torus((0, 0, .0045), .0545, .0030, brass); c.torus((0, 0, .0285), .0545, .0020, brass)                                                                                        # its foot and its belt
    with c.at((.0335, -.0305, .0365), ax=24, ay=24): c.cyl((0, 0, 0), .0090, .0075, brass, .002); c.ball((0, 0, .0080), (.0040, .0040, .0026), brass)                              # the filler's cap
    c.lathe([(0, .040)] + turned([(.0330, .040), (.0345, .045), (.0320, .050), (.0350, .055), (.0365, .058)]) + [(0, .059)], brass, r=.0008)                                       # the gallery the globe sits in
    for x, y in ring(16, .0362): c.ball((x, y, .0600), (.0030, .0030, .0052), brass, .0015)                                                                                         # its crown of little teeth
    c.lathe([(0, .056)] + turned([(.0165, .057), (.0160, .0625), (.0115, .0680), (.0070, .0705)]) + [(0, .071)], brass, r=.0008)                                                    # the burner's dome, and the wick through it
    c.box((0, 0, .069), (.0100, .0042, .0085), lambda x, y, z: mix(paint(len(x), 0xEADCBE), 0x2A1A14, ss(z, .0730, .0758)), .0012, .0008)
    for s in (1, -1):   # the two air tubes
        c.line([(s * .046, 0, .030), (s * .0605, 0, .044), (s * .0655, 0, .070), (s * .0655, 0, .120), (s * .0630, 0, .158), (s * .0520, 0, .181), (s * .0340, 0, .1895), (s * .020, 0, .190)], .0053, red, n=6)
        c.torus((s * .0655, 0, .078), .0056, .0016, brass); c.torus((s * .0645, 0, .146), .0056, .0016, brass); c.ball((s * .0665, 0, .160), (.0052, .0060, .0060), brass)
    for x, y in [(u * math.cos(1.05), v * math.sin(1.05)) for u in (1, -1) for v in (1, -1)]: c.line([(.0375 * x, .0375 * y, .056), (.0478 * x, .0478 * y, .080), (.0488 * x, .0488 * y, .102), (.0450 * x, .0450 * y, .128), (.0365 * x, .0365 * y, .154)], .0015, IRON_)   # guard wires, clear of the flame from the front and as you hold it
    c.torus((0, 0, .0745), .0468, .0014, IRON_); c.torus((0, 0, .1345), .0435, .0014, IRON_)
    c.lathe([(0, .151), (.0330, .151)] + turned([(.0385, .1525), (.0425, .156), (.0405, .162), (.0320, .168), (.0265, .174), (.0258, .196)]) + [(0, .197)], red, r=.0010)           # the collar and the chimney
    c.torus((0, 0, .1545), .0415, .0021, brass)
    for x, y in ring(10, .0262, tau / 20): c.ball((x, y, .1795), (.0036, .0036, .0060), 0x2A1712, .0006)                                                                            # its vents
    c.lathe([(0, .196)] + turned([(.0340, .1950), (.0385, .1975), (.0360, .2030), (.0265, .2105), (.0160, .2155), (.0085, .2185)]) + [(0, .219)], red, r=.0012)                     # the hat
    c.torus((0, 0, .1975), .0376, .0018, brass); c.ball((0, 0, .2215), (.0066, .0066, .0056), brass, .002)
    b = p.part('LanternBail', 1300); b.line([(-.0690, 0, .160), (-.0770, 0, .200), (-.0790, 0, .246), (-.0715, 0, .278), (-.052, 0, .2835), (.052, 0, .2835), (.0715, 0, .278), (.0790, 0, .246), (.0770, 0, .200), (.0690, 0, .160)], .0023, IRON_, n=6)
    b.rod((-.050, 0, .2835), (.050, 0, .2835), .0095, walnut(0))   # straight, and as wide as a mitten
    for s in (1, -1): b.ball((s * .0695, 0, .160), .0046, brass); b.torus((s * .0480, 0, .2835), .0088, .0022, brass, axis=0)
    p.glass('LanternGlobe', lambda: chimney([(.0315, .0590), (.0330, .0605), (.0325, .0630), (.0385, .0730), (.0430, .0870), (.0440, .1000), (.0415, .1160), (.0365, .1320), (.0325, .1450), (.0320, .1520)]), (1.0, .93, .80), .12, 'LanternGlass')
    p.glass('LanternFlameMesh', lambda: tongue(.0535, .0122, .0740), (1.0, .72, .30), 1.0, 'LanternFlame')
@prop('lanterns', 'Drive_lantern', .0052)
def drive_lantern(p):   # the driveway's post: its crook out along -X (the game turns it over the lane), the lamp swinging from its hook
    c = p.part('LanternPost', 3200); LX, LZ = -.56, 1.62; bark = lambda x, y, z: bark_tone('', z, x, y); iron = lumpy(0x2F3437, 0x1E2224, .5, 50)
    def post(x, y, z): r = np.hypot(x - .012 * np.sin(z * 3), y); a = np.arctan2(y, x); return smax(r - .070 - .020 * ss(.30 - z, 0, .3) + .006 * ss(np.sin(a * 9 + np.sin(z * 9) + 2 * noise(x, y, z * .3, 14)), .1, .9) - .004 * noise(x, y, z, 12), np.abs(z - 1.0) - 1.07, .012)
    c.P(post, bark, (-.11, .11, -.11, .11, -.07, 2.07))
    c.ball((.02, 0, 2.085), (.092, .090, .042), snow(), .012, .006, 18); c.ball((.0, 0, .0), (.21, .19, .085), snow(), .03, .012, 9)
    c.line([(-.03, 0, 1.90), (-.18, 0, 2.0), (-.38, 0, 2.02), (-.52, 0, 1.97), (-.56, 0, 1.895)], .0165, iron, .0125, .004); c.line([(-.05, 0, 1.66), (-.16, 0, 1.80), (-.30, 0, 1.99)], .0125, iron, k=.004)
    c.line([(-.56, 0, 1.90), (-.566, 0, 1.868), (-.553, 0, 1.848), (-.540, 0, 1.862)], .0080, iron, k=.004); c.box((-.066, 0, 1.62), (.018, .07, .33), iron, .006)
    for z in (1.67, 1.90): c.ball((-.078, 0, z), .012, 0x59615F, .003)
    b = p.part('LampBody', 2600, vox=.0032)
    with b.at((LX, 0, LZ)):
        b.box((0, 0, -.142), (.182, .182, .026), tin(), .008); b.box((0, 0, -.120), (.150, .150, .012), tin(), .004)
        for x in (-1, 1):
            for y in (-1, 1): b.rod((x * .068, y * .068, -.115), (x * .068, y * .068, .100), .0092, tin())
        for z in (-.108, -.004, .098):
            for s in (-1, 1): b.rod((-.068, s * .068, z), (.068, s * .068, z), .0050 if z == -.004 else .0085, tin()); b.rod((s * .068, -.068, z), (s * .068, .068, z), .0050 if z == -.004 else .0085, tin())
        roof = lambda x, y, z: smax(smax(np.abs(x), np.abs(y), .02) - .108 + 1.02 * (z - .104), .104 - z, .008); b.P(roof, tin(0x4A5A58, 0x2C3837), (-.115, .115, -.115, .115, .100, .205), .003)
        b.cyl((0, 0, .180), .022, .022, tin(), .005); b.torus((0, 0, .226), .026, .0062, iron, axis=1)
        b.P(lambda x, y, z: smax(roof(x, y, z - .012) + .006 - .005 * noise(x, y, z, 22), .128 - z + .012 * noise(x, y, z * 0, 16), .01), snow(), (-.10, .10, -.10, .10, .112, .212), .006)
        b.cyl((0, 0, -.110), .026, .078, lumpy(0xF3E6CB, 0xD9C39A, .5, 60), .008); b.rod((0, 0, -.036), (0, 0, -.022), .0025, 0x3A2A20)
    def panes():
        vs, fs = [], []
        for ux, uy in ((1, 0), (-1, 0), (0, 1), (0, -1)): n = len(vs); vs += [(ux * .066 - uy * s * .062, uy * .066 + ux * s * .062, z) for s, z in ((-1, -.108), (1, -.108), (1, .098), (-1, .098))]; fs.append((n, n + 1, n + 2, n + 3))
        me = bpy.data.meshes.new('g'); me.from_pydata(vs, [], fs); me.update(); o = bpy.data.objects.new('g', me); bpy.context.collection.objects.link(o); return moved(o, (LX, 0, LZ))
    p.glass('LampPane', panes, (1.0, .84, .58), .30, 'LampGlass'); p.glass('LampFlame', lambda: moved(tongue(.074, .0165, -.027, .0042), (LX, 0, LZ)), (1.0, .82, .45), 1.0, 'LuminFlame'); p.node('LightAt', (LX, 0, LZ))


# ================================================================ the gramophone, and the chest the quilts and scarves are in (Christian, 2026-12-27)
BRASS_ = lambda: lumpy(0xD0A24A, 0x9A6E28, .45, 45)
@prop('parlour', 'Decor_gramophone', .0030)
def gramophone(p):   # the places and sizes of upgrades.py's: the disc, the arm and their pivots are vinyl_deck.gd's
    G = lambda x, y, z: (x, -z, y); TT, deck = .6, .755; W = lambda ax=0: grain(0x7A4B2E, 0x4A2B1A, ax); D = lambda ax=0: grain(0x54341F, 0x321D12, ax)
    c = p.part('GramCase', 9000); c.box((0, 0, TT - .04), (.52, .44, .04), W(), .014); c.box((0, 0, TT - .105), (.45, .37, .070), D(), .008)
    leg = [(.014, .002), (.022, .012), (.022, .040), (.015, .070), (.024, .100), (.026, .160), (.016, .195), (.020, .230), (.028, .400), (.026, .435), (.016, .465), (.025, .485), (.017, .503), (.027, .520), (.027, .562)]
    for x in (-.2, .2):
        for y in (-.16, .16): c.lathe([(0, .002)] + turned(leg, 4) + [(0, .562)], W(2), (x, y, 0), .002)
    c.box((0, 0, .125), (.43, .35, .024), D(), .009)
    for k, h in enumerate((0xA8412F, 0x3E6A7E, 0xD39A3E)):   # records in their sleeves, leaning on the back legs
        with c.at((-.012 + k * .012, .125 - k * .026, .146), ax=-6): c.box((0, 0, 0), (.31, .013, .31), lumpy(h, 0x3A2A22, .22, 30), .004); c.P(lambda x, y, z: smax(np.abs(np.hypot(x, z - .16) - .075) - .006, np.abs(y + .0065) - .0016, .001), 0xF1E4C8, (-.09, .09, -.009, -.004, .07, .25))
    c.box((0, 0, TT), (.38, .34, .028), D(), .010); c.box((0, 0, TT + .022), (.34, .30, .120), W(), .008); c.box((0, 0, TT + .136), (.36, .32, .019), D(), .008)
    for x in (-1, 1):
        for y in (-1, 1): c.box((x * .161, y * .141, TT + .026), (.030, .030, .112), BRASS_(), .008)
    c.slab([(.050 * math.cos(a), .020 * math.sin(a)) for a in np.linspace(0, tau, 28)[:-1]], .008, BRASS_(), (0, -.152, TT + .080), .003)
    for s in (-1, 1): c.line([(s * .070, -.152, TT + .080), (s * .095, -.153, TT + .098), (s * .118, -.153, TT + .082), (s * .100, -.153, TT + .066)], .0036, BRASS_(), .002)   # a scroll each side of the plate
    c.cyl((-.02, -.02, deck), .130, .0075, lumpy(0x2F6244, 0x1E422D, .5, 90), .002); c.rod((-.02, -.02, deck), (-.02, -.02, TT + .180), .0042, BRASS_())
    c.cyl(G(.098, deck, -.052), .0145, .006, BRASS_(), .002); c.cyl(G(.098, deck, -.052), .0085, .024, BRASS_(), .002)
    a, b = G(.17, TT + .092, .02), G(.186, TT + .092, .02); c.rod(a, b, .017, BRASS_(), .012)                                                                                     # the crank
    c.line([G(.182, TT + .092, .02), G(.199, TT + .092, .02), G(.205, TT + .075, .029), G(.207, TT + .055, .038), G(.224, TT + .052, .04)], .0070, BRASS_()); c.rod(G(.224, TT + .052, .04), G(.262, TT + .052, .04), .0115, W(), .0145)
    nx, nz = .115, -.105; t = np.array([.05, TT + .435, -.05]); ax = np.array([-.2, .42, .88]); ax /= np.linalg.norm(ax)
    h = p.part('GramHorn', 6500, .0028); h.cyl(G(nx, deck, nz), .042, .010, BRASS_(), .004); h.cyl(G(nx, deck, nz), .028, .022, BRASS_(), .006)
    for i in range(6): a = i * tau / 6 + .3; h.ball(G(nx + .034 * math.cos(a), deck + .0105, nz + .034 * math.sin(a)), .0055, BRASS_())
    h.line([G(*q) for q in ((nx, deck + .012, nz), (nx + .001, deck + .07, nz - .006), (nx + .003, deck + .14, nz - .012), (nx - .003, deck + .2, nz - .012), (nx - .022, deck + .247, nz + .008), tuple(t - ax * .02), tuple(t + ax * .02))], .0200, BRASS_(), .0245, .004)
    d3 = (ax[0], -ax[2], ax[1]); L = .27
    with h.at(G(*t), ay=math.degrees(math.acos(d3[2])), az=math.degrees(math.atan2(d3[1], d3[0]))):
        h.torus((0, 0, .014), .0265, .0085, BRASS_())
        def bell(x, y, z):   # nine petals, creased where they meet: how far outside its wall, and how far along it
            a = np.arctan2(y, x); f = np.abs(np.sin(a * 4.5)); q = np.clip((z - .02) / L, 0, 1.08); w = q ** 1.3 * (.13 * f ** .75 - .03)
            return (np.hypot(x, y) - (.023 + .035 * q + .112 * q ** 2.1) * (1 + w)) / np.sqrt(1 + ((.035 + .235 * q ** 1.1) / L) ** 2), q, z - .02 - L - .016 * f
        def wall(x, y, z): e, q, over = bell(x, y, z); return smax(smax(np.abs(e) - .0042 - .0036 * ss(q, .93, .99), over, .005), .02 - z, .003)
        def paint_(x, y, z):
            e, q, over = bell(x, y, z); out = BRASS_()(x, y, z); a = np.abs(np.sin(np.arctan2(y, x) * 4.5)); inn = mix(lumpy(0xB4532F, 0x7C3420, .5, 30)(x, y, z), 0xE0A052, .55 * ss(.30 - a, 0, .3) * ss(q, .15, .6))
            return mix2(out, inn, (e < -.001) & (q < .955))
        h.P(wall, paint_, (-.20, .20, -.20, .20, .015, .32), .004)
    disc = p.part('GramDisc', 1500, .0014, pivot=('Record', G(-.02, TT + .163, .02)))
    def vinyl(x, y, z): r = np.hypot(x + .02, y + .02); return smax(smax(r - .1200, np.abs(z - TT - .1645) - .0016 + .0004 * (np.sin(r * 850) > .3) * (r > .045), .001), .0062 - r, .0005)
    disc.P(vinyl, lambda x, y, z: mix(paint(len(x), 0x1D1B1E), 0x3A373D, .8 * ss(np.sin(np.hypot(x + .02, y + .02) * 850), .2, .9)), (-.142, .102, -.142, .102, TT + .162, TT + .167))
    lab = p.part('GramDiscLabel', 300, .0010, mat='GramLabel', pivot=('Record', G(-.02, TT + .163, .02)))   # white: the game gives it the record's colour
    def ink(x, y, z): r = np.hypot(x + .02, y + .02); return mix(paint(len(x), 0xFFFFFF), 0x6A625A, .8 * ((np.abs(r - .034) < .0012) | ((np.abs(y + .007) < .0022) & (np.abs(x + .02) < .020)) | ((np.abs(y + .033) < .0014) & (np.abs(x + .02) < .014))))
    lab.P(lambda x, y, z: smax(smax(np.hypot(x + .02, y + .02) - .0405, np.abs(z - TT - .1662) - .0010, .0006), .0062 - np.hypot(x + .02, y + .02), .0005), ink, (-.062, .022, -.062, .022, TT + .165, TT + .168))
    pv, hd = np.array(G(.098, deck + .031, -.052)), np.array(G(.017, deck + .0275, .062)); u = (hd - pv) / np.linalg.norm(hd - pv)
    m = p.part('GramTonearm', 900, .0014); m.rod(pv, hd, .0068, BRASS_(), .0058); m.cyl(pv - (0, 0, .009), .0150, .020, BRASS_(), .003); m.ball(pv + (0, 0, .013), .0060, BRASS_()); m.cyl(hd - (0, 0, .008), .0120, .018, BRASS_(), .003)
    b = p.part('GramSoundbox', 500, .0012); q = hd + u * .02
    with b.at(tuple(q), az=math.degrees(math.atan2(u[1], u[0]))): b.box((0, 0, -.009), (.040, .030, .018), BRASS_(), .005); b.box((0, 0, -.0145), (.022, .020, .009), 0x3A2A22, .003); b.torus((0, 0, .009), .009, .0018, 0x3A2A22)
    b.rod(q + u * .008 + (0, 0, -.0165), q + u * .008 + (0, 0, -.012), .0008, 0xC8CCD0, .002)
@prop('parlour', 'Item_chest', .0046)
def chest(p):   # what it holds shows: the corner of a quilt and the end of a scarf out from under the lid
    c = p.part('Chest', 5200); W, D, H = .74, .42, .38; iron = lumpy(0x3A3634, 0x24211F, .5, 40)
    c.box((0, 0, 0), (W + .03, D + .03, .040), grain(0x6A4128, 0x40261A, 0), .010)
    for i in range(4): t = (0x9A683F, 0x65401F) if i % 2 else (0x875632, 0x563419); c.box((0, 0, .032 + i * .086), (W, D, .084), grain(*t, 0), .010, sag=.0016)
    def lid(x, y, z): return smax(smax((np.sqrt((y / (D / 2 + .008)) ** 2 + ((z - H) / .115) ** 2) - 1) * .100, np.abs(x) - W / 2 - .008, .012), H + .004 - z, .008)
    seam = lambda x, y, z: .004 * np.exp(-((((y + D / 2) / (D / 4) + .5) % 1 - .5) * (D / 4) / .004) ** 2)
    c.P(lambda x, y, z: lid(x, y, z) + seam(x, y, z), lambda x, y, z: mix(grain(0x9A683F, 0x65401F, 0)(x, y, z), 0x3A2214, .7 * ss(seam(x, y, z), .001, .003)), (-W / 2 - .01, W / 2 + .01, -D / 2 - .01, D / 2 + .01, H, H + .12))
    for s in (-1, 1):
        x = s * (W / 2 - .085); c.box((x, 0, .01), (.040, D + .016, H - .012), iron, .006)
        c.P(lambda X, Y, Z, x=x: smax(np.abs(lid(X, Y, Z) - .002) - .005, np.abs(X - x) - .020, .003), iron, (x - .024, x + .024, -D / 2 - .02, D / 2 + .02, H, H + .13))
        for z in (.07, .20, .33):
            for y in (-1, 1): c.ball((x, y * (D / 2 + .009), z), (.0085, .005, .0085), 0x6B6560, .002)
        for y in (-1, 1):
            for z in (.020, H - .050): c.box((s * (W / 2 - .016), y * (D / 2 - .016), z), (.054, .054, .050), iron, .009)
        c.line([(s * (W / 2 + .004), -.055, .262), (s * (W / 2 + .026), -.040, .218), (s * (W / 2 + .028), .040, .218), (s * (W / 2 + .004), .055, .262)], .0085, lumpy(0x8A5733, 0x5A351D, .4, 60))   # rope handles
    c.box((0, -D / 2 - .006, H - .095), (.075, .016, .085), iron, .007); c.ball((0, -D / 2 - .015, H - .046), (.010, .005, .010), 0xC9A04A); c.box((0, -D / 2 - .012, H - .020), (.038, .016, .050), 0xC9A04A, .006)
    k = p.part('Cloth', 1500, .0032); f = -D / 2 - .011
    quilt_ = patchwork(.052, [(0xB9483B, 0xF2E4C8), (0xE9D3A0, 0xB9483B), (0x557A8C, 0xF2E8D2), (0xF0E6CE, 0x557A8C)], 4, top=0)
    k.P(lambda x, y, z: smax(np.abs(y - f - .004 * np.sin((x + .1) * 75) * ss(H - z, 0, .06)) - .0065, np.abs(x + .175) * .72 + (H - z) * .70 - .083, .006), lambda x, y, z: quilt_(x, z, z * 0), (-.300, -.050, f - .014, f + .012, H - .125, H + .012), .003)
    def wool(x, y, z): return mix(mix(lumpy(0x3F6B55, 0x2A4A3A, .5, 90)(x, y, z), 0xF0E4CE, .95 * (np.abs((z - H + .135) % .045 - .022) < .0065) * (z < H - .07)), 0x24382E, .25 * (np.sin((x + z) * 900) > .6))
    k.P(lambda x, y, z: smax(smax(np.abs(y - f - .003 * np.sin(x * 60 + z * 30)) - .0075, np.abs(x - .165 - .012 * np.sin(z * 22)) - .036, .005), H - .165 - z, .004), wool, (.105, .225, f - .014, f + .012, H - .168, H + .012), .003)
    for i in range(7): x = .137 + i * .0105; k.rod((x, f, H - .160), (x + .002, f - .002, H - .190), .0036, 0xF0E4CE, .0026)


# ================================================================ the axe and the shovel, after Kevin's own painted ones: the same size and frame, a grip a mitten closes round
def swept(at, a, b, n=2.4, lump=.0010):
    """A stick along Z: its middle's (x, y) and its half widths across x and y at each height; n: how square (2 is round)."""
    Z = np.array([q[0] for q in at]); S = curve([(q[1], q[2], q[0]) for q in at], 12); W = curve([(a_, b_, z) for z, a_, b_ in zip(Z, a, b)], 12)
    def d(x, y, z):
        cx, cy = np.interp(z, S[:, 2], S[:, 0]), np.interp(z, S[:, 2], S[:, 1]); A, B = np.interp(z, W[:, 2], W[:, 0]), np.interp(z, W[:, 2], W[:, 1])
        q = (np.abs((x - cx) / A) ** n + np.abs((y - cy) / B) ** n) ** (1 / n); return (q - 1) * np.minimum(A, B) - lump * noise(x, y, z * .3, 60)
    return d
def dents(x, y, z, s=.044):   # a smith's hammer: round shallow dents, each cell's in a place of its own, 0 to 1
    out = np.zeros(x.shape); i0, j0 = np.floor(x / s), np.floor(z / s)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            i, j = i0 + di, j0 + dj; h = np.abs(np.sin(i * 12.9898 + j * 78.233 + (y > 0) * 3.1) * 43758.5453) % 1; g = np.abs(np.sin(i * 39.3 + j * 11.1 + (y > 0) * 5.7) * 24634.63) % 1
            out = np.maximum(out, 1 - (np.hypot(x - (i + .2 + .6 * h) * s, z - (j + .2 + .6 * g) * s) / (s * (.34 + .24 * h))) ** 2)
    return np.clip(out, 0, 1)
@prop('journal', 'Item_journal', .0013)
def the_journal(p):   # open, facing -Y, each half in the frame of the notebook's live page (build_notebook.py): the gutter at x 0, the paper just behind the live sheet
    W, H, T = .1650, .1190, .0075; hide = lumpy(0x8A4430, 0x57271B, .5, 34); brass = lumpy(0xD9A648, 0xA87428, .45, 70)
    def rise(x): u = np.clip((np.abs(x) - .003) / .150, 0, 1); a = np.minimum(1, u / .2); return T * (1 - (1 - a) ** 3) * (1 + .12 * np.sin(pi * u)) * (1 - .05 * u)
    def paper(x, y, z): return mix(mix(lumpy(0xF1E2C2, 0xDDC59A, .4, 30)(x, y, z), 0xB99A6C, .55 * ss(np.sin(y * 4200 + 3 * noise(x, y, z, 20)), .2, .9) * np.maximum(ss(np.abs(x), .1530, .1550), ss(np.abs(z), .1050, .1066))), 0xB99A6C, .5 * (1 - ss(np.abs(x), .001, .010)))
    def seam(x, z):   # waxed thread along the hem: how near a stitch, 0 to 1
        ex, ez = np.abs(np.abs(x) - W + .0046), np.abs(np.abs(z) - H + .0046); long_ = np.abs(z) < H - .004; wide = np.abs(x) < W - .004
        a = np.where(long_, np.hypot(ex, np.maximum(np.abs((z / .0090) % 1 - .5) - .30, 0) * .0090), 1); b = np.where(wide, np.hypot(ez, np.maximum(np.abs((x / .0090) % 1 - .5) - .30, 0) * .0090), 1); return np.minimum(a, b)
    def half(name, s):   # a function, so each half keeps its own `s`
        c = p.part(name, 5200); mine = lambda x: -s * x
        def cover(x, y, z):
            d = rbox(x, y, z, (0, .0042, 0), (W, .0036, H), .0034) + .0005 * soft_noise(x * 42, y * 42, z * 42)
            hem = np.maximum(np.abs(x) - W, np.abs(z) - H); d -= .0007 * np.exp(-((hem + .0014) / .0016) ** 2)   # its edge turned over and pressed down
            spine = np.abs(np.abs(x) - .0135); return smax(smin(d + .0009 * np.exp(-(spine / .0013) ** 2) * (y > .004), seam(x, z) + np.maximum(np.abs(y - .0042) - .0040, 0) - .0008, .0008), mine(x), .0004)
        c.P(cover, lambda x, y, z: mix(mix(hide(x, y, z), 0xB36A4C, .4 * ss(np.maximum(np.abs(x) - W, np.abs(z) - H), -.0022, 0)), 0xEBD7A8, 1 - ss(seam(x, z), .0008, .0013)), ((0 if s > 0 else -W - .004), (W + .004 if s > 0 else 0), -.002, .011, -H - .004, H + .004), .0006)
        def block(x, y, z):
            w = .0008 * noise(x, y, z, 34); return smax(smax(smax(-y - rise(x) + .0007, y - .002, .001), rbox(x, y, z, (0, 0, 0), (.1562 + w, .05, .1076 + w), .0050), .0012), mine(x), .0004)
        c.P(block, paper, ((0 if s > 0 else -.159), (.159 if s > 0 else 0), -.0105, .003, -.110, .110), .0006)
        for t in (1, -1):   # brass over the corners, with a rivet
            def tip(x, y, z, t=t):
                a, b = W + .0014 - s * x, H + .0014 - t * z; o = np.minimum(np.minimum(a, b) * -1, 0); d = smax(smax(-a, -b, .004), a + b - .0300, .002); return smax(d, np.abs(y - .0042) - .0054, .0016)
            c.P(tip, brass, (*sorted((s * (W + .003), s * (W - .031))), -.004, .012, *sorted((t * (H + .003), t * (H - .031)))), .0006)
            for y in (-.0014, .0098): c.ball((s * (W - .0072), y, t * (H - .0072)), (.0026, .0012, .0026), 0xF0CB74, .0006)
        if s > 0:
            silk = lumpy(0xB93A33, 0x8A2423, .5, 40)   # the ribbon down the gutter, its end cut in a swallow's tail
            def ribbon(x, y, z): m = .0036 + .0030 * ss(-z, .100, .134); off = m + .0008 * np.sin(z * 60); yy = -.0040 + .0024 * ss(-z, .108, .125); return smax(smax(np.abs(y - yy) - .0009, np.abs(x - off) - .0034 - .0014 * ss(-z, .108, .134), .0008), np.maximum(z - .1060, -z - .1360 + .9 * np.maximum(.0045 - np.abs(x - off), 0)), .0006)
            c.P(ribbon, silk, (.0001, .014, -.007, .002, -.138, .108), .0004)
            def tongue(x, y, z):   # the strap that shuts it, bent round from the back
                q = np.stack([x, y], -1); pts = np.array([q_[:2] for q_ in curve([(W - .024, .0098, 0), (W + .004, .0100, 0), (W + .0170, .0068, 0), (W + .0185, .0010, 0), (W + .0120, -.0026, 0), (W + .0010, -.0026, 0)], 6)]); d = np.full(x.shape, 9.)
                for a, b in zip(pts[:-1], pts[1:]): e = b - a; h = np.clip(((q - a) @ e) / (e @ e), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - h[..., None] * e, axis=-1))
                return smax(d - .0016, np.abs(z - .004) - .0100, .0014)
            c.P(tongue, lambda x, y, z: mix(hide(x, y, z), 0xEBD7A8, .9 * (np.abs(np.abs(z - .004) - .0076) < .0008) * (np.sin(x * 1000 + y * 1000) > -.3)), (W - .028, W + .022, -.006, .014, -.008, .016), .0006)
            def frame(x, y, z): a = np.maximum(np.abs(x - W - .0095) - .0085, np.abs(z - .004) - .0135); return smax(np.hypot(a, y + .0046) - .0021, -9 * np.ones(x.shape), .001)
            c.P(frame, brass, (W - .003, W + .022, -.008, -.001, -.013, .021), .0004); c.rod((W + .0010, -.0058, .004), (W + .0170, -.0060, .004), .0015, 0xF0CB74, k=.0004)
    half('JournalL', -1); half('JournalR', 1)
@prop('held', 'Item_axe', .0016)
def the_axe(p):   # the butt at 0, the bit toward +X. `Wrap` is straight and even, .031 x .026: the mitten is made to it (Hands.SEATS_FP, keeper_arms.py mitt_round)
    wd = grain(0xC0733A, 0x8A4A22, 2, 60, .55); hd = p.part('AxeHandle', 1500)
    stick = swept([(0, .026, 0), (.035, .017, 0), (.080, .002, 0), (.170, 0, 0), (.265, .001, 0), (.400, .017, 0), (.520, .020, 0), (.640, .008, 0), (.750, .006, 0)],
                  [.030, .0335, .0285, .0275, .0275, .0300, .0330, .0330, .0320], [.0225, .0255, .0225, .0225, .0225, .0225, .0225, .0200, .0180])
    def body(x, y, z): return smax(smax(stick(x, y, z), z - .742, .008), .004 + .22 * (x - .02) - z, .010)
    def tone(x, y, z): return mix(mix(wd(x, y, z), 0xE0A364, .55 * np.maximum(ss(z, .728, .738), ss(-z, -.012 - .22 * (x - .02), -.004 - .22 * (x - .02)))), 0x5E3219, .35 * ss(noise(x, y, z, 26), .5, 1.1))
    hd.P(body, of(tone), (-.034, .062, -.032, .032, -.012, .744)); hd.box((.008, 0, .735), (.040, .0075, .010), 0x7A4A28, .002)   # the wedge
    w = p.part('Wrap', 1300); lea = lumpy(0x6E3B26, 0x44210F, .5, 60)
    def wrap(x, y, z):   # one strap wound round, each turn lying half over the last
        t = ((z + .010 * np.arctan2(y, x) / pi) / .0200) % 1; return smax(stick(x, y, z) - .0022 - .0026 * t ** .7 + .0010 * (t > .96), np.abs(z - .172) - .092, .003)
    w.P(wrap, lambda x, y, z: mix(lea(x, y, z), 0x2E150A, .7 * ss(np.abs(((z + .010 * np.arctan2(y, x) / pi) / .0200) % 1 - .5), .44, .5)), (-.040, .040, -.034, .034, .078, .266))
    for z in (.083, .261): w.torus((.001, 0, z), .0275, .0042, lea, flat=1.0)
    w.ball((.012, -.0265, .236), (.0060, .0040, .0060), GOLD, .001)   # a brass tack holds its end
    iron = lambda x, y, z: mix(lumpy(0x5B6068, 0x3A3E46, .6, 34)(x, y, z), 0x868D96, .30 * ss(-dents(x, y, z) * ss(x, -.076, -.052), -.45, -.02) * ss(soft_noise(x * 24, y * 24, z * 24), -.6, .8))
    h = p.part('AxeHead', 2800); O = [(-.076, .622), (-.076, .718)] + [tuple(q[:2]) for q in curve([(-.040, .722, 0), (.020, .725, 0), (.080, .737, 0), (.160, .760, 0)], 6)] + [tuple(q[:2]) for q in curve([(.180, .705, 0), (.183, .650, 0), (.174, .590, 0), (.150, .533, 0)], 6)] + [tuple(q[:2]) for q in curve([(.128, .546, 0), (.110, .590, 0), (.082, .620, 0), (.050, .627, 0), (.030, .612, 0), (.006, .592, 0), (-.018, .612, 0), (-.040, .624, 0)], 6)]
    P_ = np.array(O); half = lambda x: np.interp(x, [-.074, -.030, .010, .045, .110, .180], [.030, .036, .038, .026, .0145, .0050])
    def head(x, y, z): return smax(poly2(x, z, P_) - .003, np.abs(y) - half(x), .007) + .0014 * dents(x, y, z) * ss(x, -.076, -.052)
    h.P(lambda x, y, z: smax(head(x, y, z), x - .1545 - .020 * np.cos((z - .650) * 11), .0015), iron, (-.082, .184, -.044, .044, .536, .766), .003)
    for s in (1, -1): h.ball((-.050, s * .0325, .668), (.0085, .0040, .0085), 0x7D848D, .003)
    e = p.part('AxeHeadEdge', 700, mat='Edge')   # the ground bit: a material of its own, it catches the light in a swing (Hands._glint)
    R = lambda x, z: x - .1545 - .020 * np.cos((z - .650) * 11)
    e.P(lambda x, y, z: smax(smax(smax(poly2(x, z, np.array([(.120, .545), (.120, .770), (.166, .764), (.183, .735), (.190, .700), (.1915, .650), (.187, .605), (.176, .565), (.160, .530)])) - .002, np.abs(y) - np.maximum(.0092 - .34 * np.maximum(R(x, z), 0), .0012), .003), -R(x, z) - .003, .001), z - .742 - .30 * (x - .10), .004),
        lambda x, y, z: mix(lumpy(0xC7CED6, 0x9BA4AE, .4, 90)(x, y, z), 0xF3F6F8, .7 * ss(R(x, z), .006, .016)), (.118, .192, -.014, .014, .528, .772), .001)
@prop('held', 'Item_shovel', .0026)
def the_shovel(p):   # standing on its blade, the hollow toward -Y. The empties are the old one's: where the mittens, the ferrule and the snow go (hands.gd _build_shovel)
    F, Y, G = np.array([0, .121, .354]), np.array([0, .191, .957]), np.array([0, .228, 1.218]); red = lumpy(0x9C3427, 0x6B1F17, .5, 24); iron = lumpy(0x5A5F66, 0x3B3F46, .55, 50); c = p.part('ShovelBody', 6500)
    t = (Y - F) / np.linalg.norm(Y - F); wd = grain(0xD0A066, 0x97683A, 2, 60, .5); low = F - t * .05
    c.rod(low, Y + t * .010, .0205, wd, .0205, .003)
    # the blade: a pressed steel tray leaning with the shaft, its sides and back turned up, red paint worn to the metal at the lip
    lean = math.degrees(math.atan2(t[1], t[2]))
    with c.at((0, .014, 0), ax=-20):
        half = lambda z: np.interp(z, [0, .06, .28, .345], [.146, .149, .140, .112]); dish = lambda x, z: .052 * (np.abs(x) / half(z)) ** 5 + .046 * ss(z, .235, .345) ** 1.5 
        def tray(x, y, z): return smax(smax((np.abs(y + dish(x, z)) - .0050) * .62, np.abs(x) - half(z), .006), np.abs(z - .172 + .018 * (np.abs(x) / .14) ** 3 * ss(z, .2, .3)) - .172, .006) + .0009 * soft_noise(x * 30, y * 30, z * 30)
        def paint_(x, y, z): worn = np.maximum(ss(.021 + .008 * np.sin(x * 47) * np.sin(x * 113 + 1) - z, 0, .010), .9 * ss(soft_noise(x * 45, y * 45, z * 45) - 5 * z, .55, .85)); return mix(mix(red(x, y, z), 0xC4604A, .45 * ss(soft_noise(x * 12, y * 12, z * 12), -.2, 1)), 0x9AA1A9, .85 * worn)
        c.P(tray, paint_, (-.156, .156, -.115, .020, -.012, .352), .003)
        c.line([(0, -.004, .355), (0, -.010, .27), (0, .002, .185), (0, .010, .14)], .0235, iron, .0090, k=.010)   # the socket's tongue, down the blade
    c.rod(F - t * .045, F + t * .060, .0275, iron, .0270, .003); c.torus(F + t * .060, .0245, .0048, iron, k=.002)
    for k in (-.010, .036):
        for s in (1, -1): c.ball(F + t * k + np.array([s * .017, -.0215, 0]), .0052, 0x9198A0, .001)
    # the D: two bent arms, a turned bar between them
    for s in (1, -1): c.line([Y + (s * .012, 0, -.030), Y + (s * .021, .003, .030), Y + (s * .074, .016, .100), G + (s * .090, -.008, -.075), G + (s * .091, 0, .004)], .0140, grain(0xB98552, 0x86572F, 2, 60, .5), .0150, .004)
    c.rod(Y + (-.034, 0, -.004), Y + (.034, 0, -.004), .0064, 0x7D848D, k=.001)
    c.rod(G + (-.094, 0, 0), G + (.094, 0, 0), .0190, grain(0xD0A066, 0x97683A, 0, 60, .5), k=.003)
    for s in (1, -1): c.ball(G + (s * .099, 0, 0), (.0085, .0150, .0150), 0x8A5A32, .002)
    p.node('ShovelFerrule', tuple(F)); p.node('ShovelYoke', tuple(Y)); p.node('ShovelGripBar', tuple(G)); p.node('ShovelLoad', (0, -.025, -.024))   # (hands.gd turns the snow to lie in it)


# ================================================================ things you hold
@prop('tools', 'Item_broom', .0030)
def broom(p):   # Inge's flat broom: a peeled stick, straw fanned out and stitched, a cord loop to hang by. It stands on its straw at 0; the straw is a part of its own, it bends as you sweep (wake.gd _dress_straw)
    c = p.part('Broom', 1500); q = p.part('BroomStraw', 3900, mat='BroomStraw'); wd = grain(0xB98552, 0x86572F, 2)
    c.P(lambda x, y, z: smax(np.hypot(x - .004 * np.sin(z * 5), y - .002 * np.sin(z * 7 + 1)) - .0155 - .0016 * noise(x, y, z * .3, 40), np.abs(z - .825) - .465, .008), wd, (-.024, .024, -.024, .024, .355, 1.292))
    half = lambda z: np.interp(z, [0, .10, .20, .30, .37, .43], [.156, .150, .136, .105, .062, .034]); deep = lambda z: np.interp(z, [0, .22, .34, .43], [.040, .034, .032, .028])
    def straw(x, y, z): u = x / half(z); return np.sin(u * 46 + 2.2 * np.sin(z * 9 + u * 5) + 3 * np.sign(y)), u
    def head(x, y, z):
        s, u = straw(x, y, z); e = (np.hypot(x / half(z), y / deep(z)) - 1) * deep(z) * .8 + .0026 * ss(s, -.2, .9)
        return smax(e, np.maximum(z - .432, .004 + .010 * ss(np.sin(u * 23 + 1.3) + .6 * np.sin(u * 61), 0, 1.4) - z), .005)
    def tone(x, y, z): s, u = straw(x, y, z); return mix(mix(lumpy(0xDDB765, 0xBE9142, .5, 45)(x, y, z), 0x9A6F2E, .75 * ss(s, .1, .95)), 0xF0D48C, .55 * ss(np.sin(u * 17 + 2) - z * 1.6, .35, 1))
    q.P(head, tone, (-.162, .162, -.046, .046, 0, .436))
    for z in (.225, .268, .308):   # three rows of red stitching through the straw
        def row(x, y, zz, z=z): w, t = half(z), deep(z); h = np.hypot(x / w, y / t) + 1e-6; q = (h - 1) * h / (np.hypot(x / w ** 2, y / t ** 2) + 1e-6); return np.hypot(q, (zz - z - .003 * np.sin(x * 95)) * 1.0) - .0052
        q.P(row, lumpy(0xB5432F, 0x842A1C, .5, 120), (-.165, .165, -.048, .048, z - .012, z + .012), .0015)
    for k in range(6): c.torus((.001, 0, .378 + k * .0115), .040 - .0036 * k + .012 * (k == 0), .0062, lumpy(0xB5432F, 0x842A1C, .5, 120), flat=1.0)
    c.torus((.004, 0, 1.180), .0165, .0042, 0x8A5A32); c.line([(0, -.014, 1.262), (.016, -.030, 1.275), (.012, -.036, 1.252), (-.012, -.036, 1.250), (-.016, -.030, 1.274), (0, -.014, 1.264)], .0036, lumpy(0xE9D6AE, 0xC4A674, .5, 200))
@prop('tools', 'Item_fishbucket', .0026)
def fish_pail(p):   # the catch waits in it: its hollow is the old pail's, for the water and the fish (FishPail)
    c = p.part('FishPail', 3600); blue = lumpy(0x4F7F8C, 0x335A68, .5, 28); cream = lumpy(0xF3E8D0, 0xD9C6A0, .4, 40)
    def shell(x, y, z): return mix(mix(blue(x, y, z), 0xF3E8D0, 1.0 * (np.hypot(x, y) < np.interp(z, [.018, .258], [.1105, .1360]))), 0x6A4A32, .55 * ss(noise(x, y, z, 22) + .5 * noise(x, y, z, 70), .95, 1.25))   # enamel, chipped here and there
    c.lathe([(0, .004), (.110, .004), (.116, .014), (.141, .250), (.133, .256), (.108, .018), (0, .016)], shell, r=.0022); c.torus((0, 0, .256), .1385, .0070, lumpy(0x2F4F5C, 0x1F3843, .4, 60))
    c.torus((0, 0, .012), .1130, .0055, lumpy(0x2F4F5C, 0x1F3843, .4, 60))
    fish = np.array([(-.050, 0), (-.034, .017), (-.006, .023), (.022, .013), (.034, .004), (.056, .021), (.051, 0), (.056, -.021), (.034, -.004), (.022, -.013), (-.006, -.023), (-.034, -.017)])
    for turn in (0, 180):   # a cream fish on two sides
        def mark(x, y, z, a=math.radians(turn)): u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a); q = np.hypot(x, y); arc = np.arctan2(u, -v) * .13; return smax(smax(poly2(arc, z - .140, fish) - .002, np.abs(q - np.interp(z, [.014, .250], [.1175, .1430])) - .0030, .0012), v, .001)
        c.P(mark, lambda x, y, z: mix(cream(x, y, z), 0x2B2320, .95 * (np.hypot(np.abs(np.arctan2(x, -y)) % pi * .13 * np.sign(x) + .036, z - .146) < .0042)), (-.150, .150, -.150, .150, .108, .172), .001)
    for s in (1, -1): c.ball((s * .146, 0, .238), (.010, .017, .017), 0x3A4448, .003)
    c.line([(.150, 0, .240), (.146, 0, .300), (.105, 0, .352), (.040, 0, .369), (-.040, 0, .369), (-.105, 0, .352), (-.146, 0, .300), (-.150, 0, .240)], .0042, lumpy(0x3A4448, 0x23292C, .5, 60)); c.rod((-.036, 0, .370), (.036, 0, .370), .0125, grain(0xA9713F, 0x74481F, 0))
@prop('tools', 'Item_thermos', .0016)
def thermos(p):   # the green flask: hammered paint, a cream band with a pine, steel shoulders, a carrying handle on -X
    c = p.part('ThermosBody', 2600); steel = lumpy(0xB9BDB8, 0x8A908C, .4, 60); green = lumpy(0x3F6B4C, 0x284A34, .55, 55)
    c.lathe([(0, .002), (.042, .002), (.0455, .006), (.0455, .018), (0, .018)], steel, r=.0014); c.lathe([(0, .016), (.0455, .016), (.0460, .120), (.0455, .226), (0, .226)], green, r=.0012)
    c.torus((0, 0, .0175), .0456, .0030, steel); c.torus((0, 0, .227), .0452, .0024, steel); c.lathe([(0, .224)] + turned([(.0450, .228), (.0430, .246), (.0350, .262), (.0305, .270), (.0300, .290)]) + [(0, .290)], steel, r=.0014); c.torus((0, 0, .274), .0312, .0016, 0x8A908C); c.torus((0, 0, .283), .0312, .0016, 0x8A908C)
    c.torus((0, 0, .092), .0468, .0026, 0xB5432F); c.torus((0, 0, .150), .0468, .0026, 0xB5432F); c.lathe([(.040, .092), (.0474, .092), (.0474, .150), (.040, .150)], lumpy(0xF1E4C6, 0xD8C49A, .4, 60), r=.0008)
    def pine(x, y, z): a = np.arctan2(x, -y) * .0474; u = np.abs((a / .0330 + .5) % 1 - .5) * .0330; return smax(np.min([smax(u - .0105 * np.clip(1 - (z - .103 - o) / .016, 0, 1), np.abs(z - .103 - o - .0075) - .0080, .0008) for o in (0, .0105, .0210)], 0), np.abs(np.hypot(x, y) - .0480) - .0016, .0006)
    c.P(pine, lumpy(0x3F6B4C, 0x284A34, .4, 90), (-.051, .051, -.051, .051, .098, .146), .0006)
    c.line([(-.044, 0, .206), (-.060, 0, .204), (-.066, 0, .180), (-.066, 0, .070), (-.060, 0, .040), (-.044, 0, .037)], .0048, 0x6E4527, k=.002)
    for z in (.206, .037): c.ball((-.047, 0, z), (.0070, .0095, .0095), steel)
    s = p.part('ThermosStopper', 500); s.cyl((0, 0, .284), .0270, .0290, lumpy(0xB5432F, 0x842A1C, .45, 90), .006)
    for i in range(12): a = i * tau / 12; s.rod((.0265 * math.cos(a), .0265 * math.sin(a), .291), (.0265 * math.cos(a), .0265 * math.sin(a), .306), .0022, 0x9A3524)
@prop('tools', 'Item_thermoscup', .0013)
def thermos_cup(p):   # its lid turned over. The coffee stands at .058, .0395 wide (Liquids CupTea); the mitten holds CupHandle (lookout_bench.gd)
    c = p.part('CupBody', 1500); green = lumpy(0x3F6B4C, 0x284A34, .55, 70); steel = lumpy(0xC3C7C1, 0x959B96, .4, 80)
    c.lathe([(0, .002), (.036, .002), (.0425, .007), (.0440, .020), (.0440, .072), (.0410, .072), (.0402, .012), (.036, .007), (0, .007)], lambda x, y, z: np.where((np.hypot(x, y) < .0425)[:, None], steel(x, y, z), np.where((np.minimum(np.abs(z - .017), np.abs(z - .056)) < .0032)[:, None], paint(len(x), 0xF1E4C6), green(x, y, z))), r=.0009)
    c.torus((0, 0, .0725), .0425, .0024, steel);
    h = p.part('CupHandle', 500); h.line([(.0430, 0, .062), (.0580, 0, .0635), (.0670, 0, .050), (.0660, 0, .028), (.0570, 0, .015), (.0430, 0, .016)], .0044, 0x6E4527, n=6)
    def tea():
        n = 32; me = bpy.data.meshes.new('g'); me.from_pydata([(0, 0, 0)] + [(.0398 * math.cos(k * tau / n), .0398 * math.sin(k * tau / n), 0) for k in range(n)], [], [(0, k + 1, (k + 1) % n + 1) for k in range(n)]); me.update()
        o = bpy.data.objects.new('g', me); bpy.context.collection.objects.link(o); return moved(o, (0, 0, .058))
    p.glass('CupTea', tea, (.115, .058, .028), 1.0, 'ThermosCoffee')


# ================================================================ the driveway
def chain(c, x, z0, z1, col, r=.017):   # links from z1 down to z0
    n = max(1, round((z1 - z0) / .032))
    for i in range(n): z = z1 - (i + .5) * (z1 - z0) / n; c.P(lambda x_, y, z_, z=z, i=i: np.hypot(np.hypot((x_ - x) if i % 2 else y, np.maximum(np.abs(z_ - z) - .012, 0)) - .0110, y if i % 2 else (x_ - x)) - .0048, col, (x - .02, x + .02, -.02, .02, z - .034, z + .034), .001)
@prop('drive', 'Drive_sign', .0075)
def drive_sign(p):   # the inn's board at the road end, readable from both sides. SPost* and Lamp* stand still, the rest swings (driveway.gd _sign)
    bark = lambda x, y, z: bark_tone('', z, x, y); iron = lumpy(0x2F3437, 0x1E2224, .5, 50); c = p.part('SPosts', 5200); END = 0xD8AE74
    def log(q, l, r, f): return q - r + .008 * ss(np.sin(f[0] * 9 + np.sin(l * 9) + 1.5 * f[1]), .1, .9)
    for sx in (-1, 1):
        def post(x, y, z, sx=sx): u = x - sx * .95 - .008 * np.sin(z * 3); return smax(log(np.hypot(u, y), z, .084 + .022 * ss(.3 - z, 0, .3), (np.arctan2(y, u), noise(x, y, z * .3, 12))), np.abs(z - 1.13) - 1.24, .014)
        c.P(post, bark, (sx * .95 - .13, sx * .95 + .13, -.13, .13, -.11, 2.37)); c.ball((sx * .95, 0, 2.385), (.100, .098, .048), snow(), .012, .006, 18)
    def bar(x, y, z): return smax(log(np.hypot(y, z - 2.2), x, .074, (np.arctan2(z - 2.2, y), noise(x * .3, y, z, 12))), np.abs(x) - 1.255, .012)
    c.P(bar, lambda x, y, z: np.where((np.abs(x) > 1.246)[:, None], mix(paint(len(x), END), 0x9A683A, .7 * ss(np.sin(np.hypot(y, z - 2.2) * 420), .2, .9)), bark_tone('', x, y, z)), (-1.262, 1.262, -.082, .082, 2.118, 2.282))
    c.P(lambda x, y, z: smax(np.hypot(y * .9, z - 2.2) - .096 - .014 * np.sin(x * 9 + 1) - .006 * noise(x, y, z, 14), 2.236 + .012 * np.sin(x * 13) - z, .02) + 9 * np.maximum(np.abs(x) - 1.20, 0), snow(), (-1.21, 1.21, -.12, .12, 2.21, 2.32), .012)
    for sx in (-1, 1):   # rope lashings where the bar crosses
        for d in (-.022, 0, .022): c.torus((sx * .95 + d, 0, 2.2), .080, .011, lumpy(0xD9BF8E, 0xA98A58, .5, 80), axis=0)
    c.line([(0, 0, 2.27), (0, .02, 2.45), (0, -.12, 2.62), (0, -.30, 2.655), (0, -.42, 2.62), (0, -.462, 2.56)], .0150, iron); c.box((0, 0, 2.262), (.10, .10, .03), iron, .008)
    L = p.part('LampShade', 1400, .0042); T = 35; green = lumpy(0x2F6B4B, 0x1D4A33, .4, 40)
    with L.at((0, -.47, 2.52), ax=T):
        L.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - np.interp(z, [-.05, .02, .05], [.104, .062, .026])) * .8 - .0065, np.abs(z) - .052, .005), lambda x, y, z: np.where((np.hypot(x, y) < np.interp(z, [-.05, .02, .05], [.104, .062, .026]))[:, None], paint(len(x), 0xF6EAD0), green(x, y, z)), (-.115, .115, -.115, .115, -.055, .055))
        L.torus((0, 0, -.050), .105, .0080, 0xE0B455); L.ball((0, 0, .052), (.030, .030, .022), green)
    L.ball((0, -.505, 2.585), (.062, .046, .024), snow(), .008, .004, 30)
    p.glass('LampBulb', lambda: moved(flame(.056, .028, -.028), (0, -.482, 2.503)), (1.0, .88, .62), 1.0, 'LampGlass'); p.node('SignLightAt', (0, -.499, 2.479))
    BZ = 1.68; b = p.part('SBoard', 5600, .0042); O = [(-.75, -.215), (-.71, -.235), (.71, -.235), (.75, -.215), (.75, .150), (.70, .185), (.42, .200), (.24, .245), (0, .262), (-.24, .245), (-.42, .200), (-.70, .185), (-.75, .150)]; Q = np.array(O)
    b.slab(O, .060, grain(0x9C6438, 0x6A3E20, 0), (0, 0, BZ), .006); b.P(lambda x, y, z: smax(np.abs(poly2(x, z - BZ, Q) + .016) - .013, np.abs(y) - .043, .007), walnut(0), (-.77, .77, -.046, .046, BZ - .25, BZ + .28))
    cream = lumpy(0xF6E4B4, 0xD2B06C, .4, 40)
    for turn in (0, 180):
        with b.at((0, 0, BZ), az=turn):
            b.text("ADA'S CABIN", (0, -.030, .038), .116, cream, .0120, 'slab'); b.text('ROOMS   SOUP   A WARM FIRE', (0, -.030, -.118), .056, cream, .0085, 'round')
            b.line([(-.52, -.032, -.040), (-.26, -.034, -.054), (0, -.034, -.040), (.26, -.034, -.054), (.52, -.032, -.040)], .0062, 0xE0B455)
    b.P(lambda x, y, z: smax(np.abs(y) - .040, np.abs(poly2(x, z - BZ, Q) - .012) - .017 - .006 * np.sin(x * 24), .014) + 9 * np.maximum(BZ + .165 - z, 0), snow(), (-.77, .77, -.056, .056, BZ + .16, BZ + .31), .008)
    for x in (-.55, .55): b.torus((x, 0, BZ + .200), .016, .0055, iron, axis=0); chain(b, x, BZ + .205, 2.140, iron)
    for x in (-.30, .30): b.torus((x, 0, BZ - .248), .015, .0050, iron, axis=0); chain(b, x, BZ - .335, BZ - .250, iron)
    for nm, w, h, d in (('SignOpen', 'OPEN', 0x4D8152, 0x2F5A38), ('SignClosed', 'CLOSED', 0xB4402E, 0x842A1E)):   # only one of the two shows
        q = p.part(nm, 1700, .0036); q.box((0, 0, BZ - .525), (.78, .044, .200), of(lumpy(h, d, .45, 26)), .016)
        for turn in (0, 180):
            with q.at((0, 0, BZ - .425), az=turn): q.text(w, (0, -.022, 0), .120, cream, .0085, 'slab')
@prop('drive', 'Drive_marker', .0046)
def drive_marker(p):   # a snow stake: a peeled pole with an orange top and a white band
    c = p.part('Marker', 620); wd = grain(0x9A6B40, 0x6A4526, 2)
    def tone(x, y, z): z = z + .004 * np.sin(np.arctan2(y, x) * 3); return np.where((z > 1.25)[:, None], np.where((np.abs(z - 1.365) < .045)[:, None], lumpy(0xF6EEDC, 0xDCCDB0, .4, 60)(x, y, z), lumpy(0xE8702A, 0xB94E16, .45, 40)(x, y, z)), wd(x, y, z))
    c.P(lambda x, y, z: smax(np.hypot(x - .006 * np.sin(z * 4), y) - .0175 - .004 * (z > 1.25) - .0016 * noise(x, y, z * .4, 30), np.abs(z - .77) - .83, .012), tone, (-.034, .034, -.034, .034, -.06, 1.60)); c.ball((.004, 0, 1.600), (.027, .026, .016), snow(), .008)
def flagstone(name, seed):
    @prop('drive', name, .0048)
    def stone(p):   # a slab of the path: its top at .045 (driveway.gd beds it 2.5 cm in)
        c = p.part(name + 'Mesh', 620); r = np.random.default_rng(seed); n = 7; a = [(k + r.uniform(-.22, .22)) * tau / n for k in range(n)]; P = np.array([(r.uniform(.162, .200) * 1.02 * math.cos(t), r.uniform(.140, .172) * math.sin(t)) for t in a]); w = seed * 3.7
        top = lambda x, y: .043 + .006 * noise(x + w, y, x * 0, 9) - .010 * ss(poly2(x, y, P), -.05, 0)
        c.P(lambda x, y, z: smax(poly2(x, y, P) - .012 - .006 * noise(x + w, y, z, 14), smax(z - top(x, y), -.040 - z, .006), .022), lambda x, y, z: mix(paint(len(x), (0xA39B8F, 0x8F8A84, 0xB0A28C)[seed - 1]) * stone_tone_(x + w, y, z, 1.6)[:, None], 0x7F8A55, .45 * ss(noise(x + w, y, z, 11) + .6 * noise(x, y, z, 45), .7, 1.2)), (-.23, .23, -.20, .20, -.042, .056))
for _i in (1, 2, 3): flagstone('Drive_stone%d' % _i, _i)


# ================================================================ the pond
@prop('pond', 'Pond_dock2', .0068)
def dock(p):   # origin at the shore end, out along +Y for 1.8 m, its deck's top at .19 (you stand on it: pond.gd). Names starting Dock sound like boards (audio.gd)
    L, TOP = 1.8, .19; c = p.part('DockBody', 9000); rs = np.random.default_rng(5); beam = grain(0x6E4A30, 0x46301F, 0); beamz = lambda x, y, z: bark_tone('', z, x, y)
    for i in range(11):
        y0 = .06 + i * .162; w = .067 + rs.uniform(-.003, .003); a, b = -.485 + rs.uniform(-.026, .026), .485 + rs.uniform(-.026, .026); h, d = ((0xA9784C, 0x6F4828), (0x9A6A42, 0x623E24), (0xB48558, 0x7C5432))[(i * 2 + i // 3) % 3]; s = rs.uniform(0, 9); t = rs.uniform(-.012, .012)
        def plank(x, y, z, y0=y0, w=w, a=a, b=b, s=s, t=t): return rbox(x, y - t * x, z, ((a + b) / 2, y0, TOP - .020), ((b - a) / 2 + .006 * np.sin(y * 90 + s), w, .020), .011) + .0022 * ss(np.sin((y - y0) * 210 + 2.2 * np.sin(x * 5 + s)), .3, 1)
        c.P(plank, grain(h, d, 0, 90, .6), (a - .012, b + .012, y0 - w - .012, y0 + w + .012, TOP - .042, TOP + .004), .002)
        for sx in (-.36, .36):
            for dy in (-.036, .036): c.ball((sx + rs.uniform(-.006, .006), y0 + dy, TOP - .001), (.0080, .0080, .0042), 0x3A3E40, .001)
    for y in (.02, .90, 1.74): c.box((0, y, .058), (1.10, .085, .072), beam, .014)
    for sx in (-.36, .36): c.box((sx, L / 2, .080), (.078, L + .04, .072), grain(0x6E4A30, 0x46301F, 1), .014)
    for y, h in ((.02, .315), (.90, .150), (1.74, .315)):
        for sx in (-1, 1):
            X, Y = sx * .500 + rs.uniform(-.008, .008), y + rs.uniform(-.008, .008)
            c.P(lambda x, y_, z, X=X, Y=Y, h=h: smax(np.hypot(x - X, y_ - Y) - .058 + .005 * ss(np.sin(np.arctan2(y_ - Y, x - X) * 7 + 2 * np.sin(z * 9)), .1, .9) - .003 * noise(x, y_, z, 14), np.maximum(z - h, -.29 - z), .012), beamz, (X - .068, X + .068, Y - .068, Y + .068, -.29, h + .002))
            if h > .2:
                c.ball((X, Y, h + .014), (.074, .072, .034), snow(), .008, .005, 20)
                for k in range(3): c.torus((X, Y, .235 + k * .0145), .0600, .0082, lumpy(0xD9BF8E, 0xA98A58, .5, 90))
            c.ball((X, Y, .012), (.112, .106, .030), snow(), .02, .010, 16)
    for sx in (-1, 1):   # snow the wind left along the edges; the middle is trodden clear
        def drift(x, y, z, sx=sx): w = .058 + .040 * np.sin(y * 7 + sx * 2) + .020 * np.sin(y * 17 + sx); near = np.minimum(np.abs(y - .05), np.abs(y - 1.74)); w = w + .045 * (1 - ss(near, .04, .22)); return np.hypot((x - sx * .480) / np.maximum(w, .012), (z - TOP) / .026) * .022 - .022 + .05 * np.maximum(.022 - w, 0) + 9 * np.maximum(np.maximum(-.01 - y, y - 1.80), 0)
        c.P(drift, snow(), (sx * .478 - .15, sx * .478 + .15, -.012, 1.802, TOP - .030, TOP + .032), .004)
    q = p.part('DockRope', 900, .0040); rope = lumpy(0xD9BF8E, 0xA98A58, .5, 120)
    for k in range(4): q.torus((.27 + .004 * (k % 2), 1.50, TOP + .010 + k * .0135), .072 - .007 * k, .0098, rope)
    q.line([(.335, 1.50, TOP + .012), (.350, 1.60, TOP + .010), (.310, 1.69, TOP + .012), (.300, 1.71, TOP + .034)], .0092, rope); q.box((.30, 1.70, TOP), (.030, .030, .026), 0x3A3E40, .006); q.box((.30, 1.70, TOP + .022), (.135, .030, .020), 0x3A3E40, .009)
    m = p.part('LampPole', 1300, .0046)   # the crooked pole the lantern hangs from (pond.gd): its hook over (.33, 1.795), 1.34 up
    m.line([(.545, 1.740, .06), (.552, 1.745, .60), (.545, 1.750, 1.10), (.520, 1.752, 1.34), (.455, 1.765, 1.445), (.385, 1.782, 1.440), (.335, 1.794, 1.395)], .0270, beamz, .0150, .004); m.ball((.333, 1.795, 1.388), .0170, 0xA9784C, .003)
    m.torus((.330, 1.795, 1.355), .0150, .0040, 0x3A3E40, axis=1); m.P(lambda x, y, z: ell(x, y, z, (.432, 1.771, 1.470), (.074, .026, .017)) - .004 * noise(x, y, z, 24), snow(), (.35, .515, 1.74, 1.80, 1.445, 1.495), .006)
    for z in (.225, .240, .255, .285): m.torus((.528, 1.742, z), .0560, .0078, rope)
    p.node('DockLamp', (.33, 1.795, 1.17))
def shore(name, seed, size):
    @prop('pond', name, .0052)
    def stone(p):   # half under the snow, its own cap on
        c = p.part('StoneBody', 1100); r = np.random.default_rng(seed); w = seed * 2.3; cuts = [(r.uniform(0, tau), r.uniform(.2, 1.1), r.uniform(.62, .80)) for _ in range(6)]; sx, sy, sz = size
        def rock(x, y, z):
            u, v, t = x / sx, y / sy, (z - .035) / sz; e = np.sqrt(u * u + v * v + t * t) - 1
            for a, b, o in cuts: e = smax(e, u * math.cos(a) * math.cos(b) + v * math.sin(a) * math.cos(b) + t * math.sin(b) - o, .16)
            return e * min(size) * .9 - .008 * noise(x + w, y, z, 7) - .003 * noise(x + w, y, z, 24)
        def tone(x, y, z): k = lumpy((0x8E8B88, 0x9A9287, 0x84878A)[seed % 3], 0x65625F, .6, 14)(x + w, y, z); return mix(k, 0x6E7F45, .75 * ss(noise(x + w, y, z, 9) + .35 * noise(x, y, z, 30) + .5 * ss(.10 - z, 0, .10), .45, .75))
        c.P(rock, tone, (-sx * 1.1, sx * 1.1, -sy * 1.1, sy * 1.1, -.11, sz * 1.1 + .05), .008)
        c.P(lambda x, y, z: smax(rock(x, y, z - .016) - .006, sz * .60 + .035 + .016 * noise(x + w, y, z * 0, 11) - z, .02), snow(), (-sx * 1.1, sx * 1.1, -sy * 1.1, sy * 1.1, sz * .3, sz * 1.15 + .08), .008)
shore('Pond_stone1', 11, (.225, .180, .165)); shore('Pond_stone2', 12, (.185, .165, .155)); shore('Pond_stone3', 13, (.272, .192, .150))
def reeds(name, seed, n, lo, hi, tails, tris):
    @prop('pond', name, .0036)
    def clump(p):   # frozen reeds: stems, some snapped, dry leaves curling over, fat cattails with snow on their heads
        c = p.part('Reeds', tris); r = np.random.default_rng(seed); dry, dark = lumpy(0xC9A667, 0x97743E, .5, 60), lumpy(0xA5824A, 0x71552C, .5, 60)
        for k in range(n):
            a, d = r.uniform(0, tau), r.uniform(.01, .13); b = np.array([d * math.cos(a), d * math.sin(a), -.02]); h = r.uniform(lo, hi); l = np.array([r.uniform(-.10, .10), r.uniform(-.10, .10), 0]); up = np.array([0, 0, 1.0]); col = dry if k % 3 else dark
            if k % 4 == 3: c.line([b, b + l * .3 + up * h * .5, b + l * 1.5 + up * (h * .5 - .01), b + l * 2.0 + up * (h * .5 - .13)], .0076, col, .0050, .003); continue
            top = b + l + up * h; c.line([b, b + l * .25 + up * h * .45, b + l * .7 + up * h * .8, top], .0080, col, .0046, .003)
            if tails and k % 3 == 0:
                e = top - b - l * .7 - up * h * .8; e /= np.linalg.norm(e); c.rod(top - e * .125, top - e * .030, .0185, lumpy(0x7A4A28, 0x51301A, .6, 160), .0170, .003); c.ball(top - e * .012, (.0200, .0200, .0140), snow(), .004)
            elif k % 2:
                m = b + l * .8 + up * h * .55; s = np.array([l[1], -l[0], 0]); s = s / (np.linalg.norm(s) + 1e-6); q = b + l * 2.1 + up * h * .42; c.line([b, m, m + (q - m) * .5 + up * .03, q], .0082, dark if k % 4 == 1 else dry, .0034, .003)
        c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.03), (.150, .135, .045)) - .012 * noise(x + seed, y, z, 13), snow(), (-.19, .19, -.17, .17, -.07, .045), .012)
reeds('Pond_reedsA', 3, 13, .42, .74, True, 1300); reeds('Pond_reedsB', 8, 10, .18, .34, False, 700)
@prop('pond', 'Pond_stump', .0056)
def pond_stump(p):   # a sawn round to sit on by the brazier: .38 high, the front half of its top swept clear
    H, R = .38, .195; c = p.part('StumpBody', 2400); roots = ((.5, .10), (2.0, .08), (3.4, .11), (4.9, .09))
    def d(x, y, z): a = np.arctan2(y, x); low = ss(.17 - z, 0, .19); e = np.hypot(x, y) - R - low * (.02 + sum(L * np.exp(-(np.angle(np.exp(1j * (a - b))) / .33) ** 2) for b, L in roots)) + .010 * ss(np.sin(a * 13 + np.sin(z * 14) + 1.5 * noise(x, y, z * .4, 9)), .1, .9) - .005 * noise(x, y, z, 10); return smax(e * .9, z - H + .004, .010)
    c.P(d, lambda x, y, z: bark_tone('', z, x, y), (-.34, .34, -.34, .34, -.05, H), .006)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - R + .016 - .006 * noise(x, y, z * 0, 9), np.abs(z - H + .010) - .010, .004), lambda x, y, z: rings(x, y, 0xD3A56E, 0x9A683A, .024, ((.4, .9), (3.0, .75)), R), (-R, R, -R, R, H - .022, H + .002))
    c.P(lambda x, y, z: ell(x, y, z, (-.01, .105, H), (.165, .080, .046)) - .010 * noise(x, y, z, 15), snow(), (-.19, .17, .02, .20, H - .03, H + .062), .008)
@prop('pond', 'Pond_rack', .0048)
def rod_rack(p):   # Ada's rod rack at the dock's head: the rod leans between two pegs (pond.gd _build_rack sets it at RackRod)
    c = p.part('RackPost', 2600); wd = lambda x, y, z: bark_tone('', z, x, y)
    for s in (-1, 1):
        c.P(lambda x, y, z, s=s: smax(np.hypot(x - s * .22 - .006 * np.sin(z * 6), y) - .034 + .003 * ss(np.sin(np.arctan2(y, x - s * .22) * 7 + 2 * np.sin(z * 9)), .1, .9), np.abs(z - .46) - .49, .010), wd, (s * .22 - .046, s * .22 + .046, -.046, .046, -.03, .952)); c.ball((s * .22, 0, .958), (.048, .046, .026), snow(), .006, .003, 24)
        for k in range(3): c.torus((s * .22 + (k - 1) * .013, 0, .782), .0410, .0070, lumpy(0xD9BF8E, 0xA98A58, .5, 90), axis=0)
    c.rod((-.262, 0, .782), (.262, 0, .782), .0265, grain(0x8E6240, 0x5C3C24, 0))
    for x in (-.092, -.036): c.rod((x, -.010, .785), (x, -.066, .797), .0088, 0xC08E58)
    b = p.part('TackleBox', 1500, .0034); red = lumpy(0xA8412F, 0x7A2B1E, .5, 40); X = .08
    b.box((X, -.02, 0), (.244, .134, .096), red, .012); b.box((X, -.02, .096), (.252, .142, .028), lumpy(0x8E3425, 0x642217, .5, 40), .011)
    for x in (X - .078, X + .078): b.box((x, -.0905, .070), (.022, .010, .040), 0xD8A441, .003)
    b.line([(X - .040, -.02, .122), (X - .034, -.02, .146), (X + .034, -.02, .146), (X + .040, -.02, .122)], .0062, 0x3A3E40); b.P(lambda x, y, z: ell(x, y, z, (X + .06, .010, .124), (.070, .046, .014)) - .003 * noise(x, y, z, 28), snow(), (X - .02, X + .14, -.045, .065, .112, .144), .004)
    p.node('RackRod', (-.325, -.085, .045))
@prop('pond', 'Pond_brazier', .0050)
def brazier(p):   # a hammered iron bowl on three legs, split logs on a bed of coals; the fire itself is the game's, at BrazierFlames
    c = p.part('BrazierBowl', 3400); iron = lumpy(0x3B4042, 0x24282A, .55, 28)
    prof = np.array([(0, .505), (.14, .512), (.22, .560), (.28, .660), (.302, .735), (.290, .738), (.268, .670), (.208, .580), (.132, .536), (0, .530)])
    c.lathe(prof, iron, r=.0060); c.torus((0, 0, .737), .300, .0120, iron)
    for i in range(12): a = i * tau / 12; c.ball((.294 * math.cos(a), .294 * math.sin(a), .692), .0115, 0x5A6163, .002)
    for i in range(3):
        a = i * tau / 3; k, s = math.cos(a), math.sin(a); c.line([(k * .13, s * .13, .530), (k * .185, s * .185, .260), (k * .235, s * .235, .030), (k * .275, s * .275, .012)], .0185, iron, .0150, .008)
    c.torus((0, 0, .245), .185, .0085, iron)
    q = p.part('BrazierCoals', 1800, .0055); r = np.random.default_rng(4)
    for i in range(38): a, d = r.uniform(0, tau), .215 * r.uniform(0, 1) ** .5; h = r.uniform(.022, .034); q.ball((d * math.cos(a), d * math.sin(a), .600 + r.uniform(0, .018)), (h, h * .9, h * .75), (0x2C2726, 0x3A3231, 0x231F1E, 0x6E2C16)[i % 4], .006)
    for i, (a, t) in enumerate(((10, 7), (75, -6), (132, 9))):
        with q.at((0, 0, .655 + i * .022), az=a, ay=t): q.rod((-.150, 0, 0), (.150, 0, 0), .0330, lambda x, y, z: mix(bark_tone('', x, y, z), 0x1E1918, .80 * ss(.11 - np.abs(x), 0, .07)), .0350, .004)
    p.node('BrazierFlames', (0, 0, .68))


# ================================================================ the chopping block (Christian, 2026-12-28), its board and knife: sizes and origins of build_kitchen.py's
@prop('kitchen', 'Kitchen_block', .0036)
def chopping_block(p):
    W, D, T = .52, .44, .80; NX, NY = 6, 5; c = p.part('BlockTop', 1500, vox=.0028)
    PAL = np.array([rgb(h) for h in (0xD2A064, 0xB8814A, 0xDDB079, 0xC48E54)])
    def cell(x, y):
        u, v = (x + W / 2) / W * NX, (y + D / 2) / D * NY; i, j = np.clip(np.floor(u), 0, NX - 1), np.clip(np.floor(v), 0, NY - 1); return u - i - .5, v - j - .5, i, j
    def seam(x, y):   # 1 where two of its little blocks meet
        a, b, i, j = cell(x, y); e = np.minimum(np.where((np.abs(x) > W / 2 - .02) & (a * x > 0), 1, .5 - np.abs(a)) * W / NX, np.where((np.abs(y) > D / 2 - .02) & (b * y > 0), 1, .5 - np.abs(b)) * D / NY); return 1 - ss(e, .0008, .0052)
    cuts = ((.10, .05, .5, .06), (-.12, .09, .9, .05), (.02, -.12, .2, .07), (-.16, -.06, 2.3, .045), (.17, -.13, 2.7, .04), (.06, .15, .1, .05))
    def cut(x, y): return np.max([ss(L - np.abs((x - a) * math.cos(b) + (y - e) * math.sin(b)), 0, .012) * ss(.0065 - np.abs(-(x - a) * math.sin(b) + (y - e) * math.cos(b)), 0, .005) for a, e, b, L in cuts], 0)
    def top(x, y, z): return rbox(x, y, z, (0, 0, T - .048), (W / 2, D / 2, .048), .016) + .0042 * seam(x, y) + .0030 * cut(x, y) * (z > T - .02) - .0014 * noise(x, y, z, 26)
    def tone(x, y, z):   # end grain: rings round a middle that sits elsewhere in each
        a, b, i, j = cell(x, y); q = np.hypot(a - .55 * np.sin(i * 2.1 + j * 3.7), b - .55 * np.cos(i * 4.3 + j * 1.3)); o = PAL[((i * 2 + j + (i * j) % 3) % 4).astype(int)]
        o = mix(o, 0x8A5830, .42 * ss(np.sin(q * 34 + .6 * noise(x, y, z, 60)), .1, .9)); return mix(mix(o, 0x6E4224, .75 * seam(x, y)), 0xEBCB98, .55 * cut(x, y) * (z > T - .02))
    c.P(top, tone, (-W / 2, W / 2, -D / 2, D / 2, T - .098, T + .002))
    f = p.part('BlockFrame', 3400); dk, rail_ = grain(0x86573A, 0x5C3822, 2, 90, .55), lambda ax: grain(0x774B31, 0x53321F, ax, 90, .5)
    for sx in (-1, 1):
        for sy in (-1, 1): f.box((sx * (W / 2 - .048), sy * (D / 2 - .048), 0), (.072, .072, T - .088), dk, .016, .004, .0016)
        f.box((sx * (W / 2 - .048), 0, .615), (.040, D - .12, .078), rail_(1), .012, .005, .0012); f.box((sx * (W / 2 - .048), 0, .172), (.040, D - .12, .056), rail_(1), .012, .005, .0012)
    for sy in (-1, 1): f.box((0, sy * (D / 2 - .048), .615), (W - .12, .040, .078), rail_(0), .012, .005, .0012)
    for k in range(4): f.box((0, -.132 + k * .088, .222), (W - .050, .074, .024), grain((0xA06C45, 0x93603C)[k % 2], 0x6E452A, 0, 80, .5), .009, .001, .0012)
    for sx in (-1, 1):   # a peg through each front joint
        f.ball((sx * (W / 2 - .048), -(D / 2 - .010), .654), (.011, .007, .011), 0xC8955A, .001)
    b = p.part('BlockBowls', 1700, vox=.0026)
    def bowl(at, r, h, col, fill=None): b.cup(at, r, h, col, .011, r * .55, fill=fill, level=.6)
    bowl((-.090, .02, .245), .108, .080, lumpy(0x8FA3A6, 0x70868B, .5, 50)); bowl((-.090, .02, .272), .098, .080, lumpy(0xE9DFCC, 0xCDBFA6, .5, 50)); bowl((.130, -.03, .245), .078, .066, lumpy(0xBE5C44, 0x94402E, .5, 50))
    b.torus((-.090, .02, .338), .0945, .0050, 0x6E93A8, k=.001)
    t = p.part('BlockTowel', 1500, vox=.0024); X = W / 2 + .036
    t.rod((X, -.135, .735), (X, .135, .735), .0085, lumpy(0x4A4048, 0x2E282E, .5, 70))
    for y in (-.120, .120): t.rod((W / 2 - .012, y, .735), (X, y, .735), .0080, lumpy(0x4A4048, 0x2E282E, .5, 70))
    def cloth(L, x0):   # one side of the towel: soft folds down it
        return lambda x, y, z: smax(rbox(x, y, z, (x0 + .0035 * np.sin(y * 95) * ss(.74 - z, 0, .10), .015, .742 - L / 2), (.0062, .072, L / 2), .006) - .0006 * noise(x, y, z, 60), z - .748, .004)
    red = lambda x, y, z: mix(lumpy(0xEFE6D2, 0xD6C9AE, .45, 60)(x, y, z), 0xB4473C, np.maximum(ss(.0055 - np.abs(z - .572), 0, .002), ss(.0055 - np.abs(z - .594), 0, .002)))
    t.P(cloth(.200, X + .0135), red, (X + .002, X + .026, -.060, .090, .538, .752), .004); t.P(cloth(.150, X - .0125), red, (X - .024, X, -.060, .090, .588, .752), .004)
    t.P(lambda x, y, z: smax(np.abs(np.hypot(x - X, z - .738) - .0135) - .0055, np.maximum(.738 - z, np.abs(y - .015) - .072), .003), red, (X - .022, X + .022, -.060, .090, .735, .760), .004)
@prop('kitchen', 'Kitchen_board', .0020)
def chopping_board(p):   # three staves, a neck and a round grip with a hole: its top stays flat at .020 (PrepGame.TOP)
    c = p.part('Kitchen_boardClay', 1500); PAL = np.array([rgb(h) for h in (0xC58F56, 0xDBAA6E, 0xBB844C)])
    def d(x, y, z):
        q = rbox(x, y, z, (0, 0, .010), (.170, .105, .010), .006); g = smin(rbox(x, y, z, (-.238, 0, .010), (.088, .0165, .010), .008), smax(np.hypot(x + .318, y) - .0215, np.abs(z - .010) - .010, .006), .02)
        s_ = np.minimum(np.abs(y - .035), np.abs(y + .035)); return smax(smax(smin(q, g, .012), .0080 - np.hypot(x + .320, y), .004), np.abs(z - .010) - .010, .003) + .0014 * (1 - ss(s_, .0004, .0030)) * (np.abs(x) < .17)
    def col(x, y, z):
        i = np.clip(np.floor((y + .105) / .07), 0, 2).astype(int); o = np.where((x < -.172)[:, None], rgb(0xC9955E), PAL[i]); w = .004 * np.sin(x * 22 + i * 2) + .002 * np.sin(x * 55)
        o = mix(o, 0x8E5D34, .45 * ss(np.sin((y + w) * 520 + i * 2), .1, .95)); s_ = np.minimum(np.abs(y - .035), np.abs(y + .035)); return mix(o, 0x6E4527, .6 * (1 - ss(s_, .0004, .0030)) * (x > -.17))
    c.P(d, col, (-.342, .172, -.107, .107, -.001, .021))
@prop('kitchen', 'Kitchen_knife', .0011)
def kitchen_knife(p):   # on its side: a cook's knife, the board's own honey wood and hand-pressed steel (Christian, 2027-01-01)
    c = p.part('Knife', 3200, vox=.0008); ZM = .0064
    belly = lambda x: -.0202 + .0240 * np.clip((x - .070) / .088, 0, 1) ** 2.3   # the edge, straight by the heel and up to the point
    spine = lambda x: .0192 - .0004 * np.sin(x * 40) - .0150 * np.clip((x - .085) / .073, 0, 1) ** 1.9
    def blade(x, y, z):
        up = np.clip((y - belly(x)) / .030, 0, 1); thick = .0009 + .0018 * up ** .8   # from a thin edge up to the spine
        flat = smax(belly(x) - y, y - spine(x), .0012); return smax(smax(flat, np.abs(z - ZM) - thick - .0001 * noise(x, y, z, 110), .0012), np.maximum(-.010 - x, x - .1575), .0012)
    def steel(x, y, z):
        up = y - belly(x); o = lumpy(0xC4CDDA, 0xA3AEC0, .45, 45)(x, y, z); o = mix(o, 0xD3DAE4, .12 * ss(np.sin((x + .2 * y) * 900 + 2 * noise(x, y, z, 60)), .2, .95))
        o = mix(o, 0xFAFCFF, .95 * (1 - ss(up, .0042, .0062))); o = mix(o, 0x7D8593, .5 * np.exp(-((up - .0066) / .0009) ** 2)); return mix(o, 0xE2E5EA, .6 * ss(y - spine(x), -.0030, -.0008))
    c.P(blade, steel, (-.012, .160, -.023, .022, .001, .012))
    brass = lumpy(0xC99A55, 0x8E6632, .5, 110)
    c.P(lambda x, y, z: rbox(x, y, z, (-.0120, .0005, ZM), (.0070, .0140, .0064), .0042) - .0003 * noise(x, y, z, 120), brass, (-.021, -.003, -.016, .017, -.001, .014))
    def haft(x, y, z):   # swelling in the palm, a beak at the butt
        t = np.clip((-.018 - x) / .108, 0, 1); mid = .0010 - .0030 * np.sin(t * pi) + .0015 * t ** 4; tall = .0118 + .0016 * np.sin(t * pi) + .0026 * t ** 5; wide = .0060 + .0006 * np.sin(t * pi)
        e = ((np.abs(y - mid) / tall) ** 2.6 + (np.abs(z - ZM) / wide) ** 2.6) ** (1 / 2.6) - 1
        return smax(smax(e * .0060, -.126 - x, .006), x + .0165, .002) - .0003 * noise(x, y, z, 90)
    def wood(x, y, z):
        w = .0016 * np.sin(x * 60) + .0008 * np.sin(x * 140 + 1); o = lumpy(0xC58F56, 0xA87440, .4, 60)(x, y, z)
        return mix(o, 0x7E4E2A, .60 * ss(np.sin((y + z * .6 + w) * 1500), .1, .95))
    c.P(haft, wood, (-.130, -.014, -.018, .018, -.002, .016))
    for x in (-.040, -.070, -.100):
        for z, s_ in ((ZM + .0062, 1), (ZM - .0062, -1)): c.ball((x, -.0005, z), (.0034, .0034, .0013), brass, .0005)


# ================================================================ the grain shaken out on the cutting board (cut_board.gd; Christian, 2027-01-01), its origin under its middle
def grain_heap(p, hull, dark, crease, L, W, n, seed):   # a mound of single grains lying every way, loose ones round its foot
    R, H = .050, .026; c = p.part('Heap', 2600, vox=.0009); r = np.random.default_rng(seed)
    top = lambda q: H * np.maximum(1 - (q / R) ** 2, 0) ** .8
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, -.003), (R * .94, R * .88, H)) + .0006 * noise(x, y, z, 240), -z, .002), lumpy(dark, crease, .6, 200), (-R, R, -R, R, 0, H + .002))
    for i in range(n):
        stray = i > n * .86; q = R * (r.uniform(.96, 1.22) if stray else math.sqrt((i + .5) / (n * .86)) * .97); a = i * 2.39996 + r.uniform(-.2, .2); t = r.uniform(0, pi); u = r.uniform(.9, 1.15)
        x, y, z = q * math.cos(a), q * math.sin(a) * .94, W * .7 if stray else float(top(q)) + W * .35; d = np.array([math.cos(t), math.sin(t), r.uniform(-.35, .35) if not stray else 0]) * L * u
        c.line([np.array([x, y, z]) - d, (x, y, z + W * .15), np.array([x, y, z]) + d], W * u, lumpy(hull, dark, .55, 320), W * .55, .0004)
@prop('chop', 'Heap_oats', .0009)
def heap_oats(p): grain_heap(p, 0xEAD8AE, 0xBE9C64, 0x8E6E40, .0026, .0029, 400, 3)
@prop('chop', 'Heap_barley', .0009)
def heap_barley(p): grain_heap(p, 0xD9AE5C, 0x9A6E2C, 0x6E4A1C, .0021, .0030, 400, 8)


# ================================================================ the stove: the soup ladle and what the treats are made with. The tools are parts of their own, so a hand can work them (tool_hands.gd)
def doughy(h=0xEBCB90, d=0xD3A763): return lumpy(h, d, .45, 60)
def star5(r, k=.55, a=0.0): return [(math.sin(i * tau / 10 + a) * (r if i % 2 == 0 else r * k), math.cos(i * tau / 10 + a) * (r if i % 2 == 0 else r * k)) for i in range(10)]
@prop('stove', 'Kitchen_ladle', .0013)
def soup_ladle(p):   # origin at the cup's rim, in its middle; the handle rises on -X, its grip a straight round .0140 from z .15 to .26 (Cooking's hand)
    c = p.part('Ladle', 2200); wd = grain(0xB9804C, 0x7C4C28, 2, 90, .55); wet = lambda x, y, z: mix(wd(x, y, z), 0x6B3F22, .55 * ss(-z, -.030, .012))
    c.lathe(turned([(.0, -.036), (.020, -.034), (.035, -.021), (.0415, -.002), (.0405, .003), (.0365, .002), (.029, -.015), (.016, -.0265), (.0, -.0285)], 6), wet, r=.0016)
    stick = swept([(-.020, -.0300, 0), (.005, -.0385, 0), (.050, -.0345, 0), (.100, -.0310, 0), (.150, -.0300, 0), (.205, -.0300, 0), (.262, -.0300, 0), (.292, -.0300, 0)], [.0075, .0088, .0105, .0125, .0140, .0140, .0140, .0165], [.0105, .0125, .0115, .0125, .0140, .0140, .0140, .0165], 2.0, .0006)
    c.P(lambda x, y, z: smax(smax(stick(x, y, z), z - .296, .010), -.016 - z, .006), wet, (-.052, -.008, -.020, .020, -.020, .300), .010)
    for z in (.143, .147, .268, .272): c.torus((-.030, 0, z), .0140, .0016, 0x5E3820, k=.0008)   # turned rings either end of the grip
    c.line([(-.030, -.012, .288), (-.036, -.024, .300), (-.030, -.012, .332), (-.024, .010, .334), (-.026, .022, .302), (-.030, .012, .288)], .0026, lumpy(0x8E4A30, 0x5E2C1C, .5, 120))   # its leather loop
@prop('stove', 'Treat_cookieset', .0014)
def cookie_set(p):
    W, D = .290, .220; c = p.part('Tray', 1500, vox=.0020); tin = lambda x, y, z: mix(lumpy(0xAEB4BE, 0x868D9A, .45, 34)(x, y, z), 0xDDE1E6, .7 * ss(z, .0125, .0165))
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .010), (W / 2, D / 2, .010), .008), -rbox(x, y, z, (0, 0, .0245), (W / 2 - .008, D / 2 - .008, .0185), .008), .004), tin, (-.15, .15, -.115, .115, 0, .021))
    c.line([(-W / 2 + .010, -D / 2 + .002, .0185), (W / 2 - .010, -D / 2 + .002, .0185)], .0030, tin); c.line([(-W / 2 + .010, D / 2 - .002, .0185), (W / 2 - .010, D / 2 - .002, .0185)], .0030, tin)
    for s in (-1, 1): c.line([(s * (W / 2 - .002), -D / 2 + .010, .0185), (s * (W / 2 - .002), D / 2 - .010, .0185)], .0030, tin); c.line([(s * W / 2, -.040, .017), (s * (W / 2 + .017), -.030, .018), (s * (W / 2 + .017), .030, .018), (s * W / 2, .040, .017)], .0040, tin)
    d = p.part('Dough', 1700); chip = 0x4A2A1C
    for i, (x, y) in enumerate(((-.095, .055), (-.030, .058), (-.095, -.012))):
        d.ball((x, y, .0135), (.0275, .0270, .0090), doughy(), .001, .0014, 90)
        for k in range(6): a = k * 2.4 + i; q = .017 * math.sqrt((k + .5) / 6); d.ball((x + q * math.cos(a), y + q * math.sin(a), .0218 - 9 * q * q), (.0040, .0036, .0028), chip, .0006)
    for x, y, a in ((-.092, -.074, .2), (-.028, -.070, .7)): d.flat(star5(.029, .6, a), .0095, doughy(0xEFD29A, 0xD9B06C), (x, y, .0055), .0040, .001); [d.ball((x + .010 * math.cos(k * 1.9 + a), y + .010 * math.sin(k * 1.9 + a), .0150), .0018, (0xC4483C, 0x4C7F88, 0xF4EEDF)[k % 3], .0004) for k in range(6)]
    d.ball((.082, .042, .036), (.048, .044, .031), doughy(), .004, .0032, 40); d.ball((.066, .052, .057), (.024, .020, .014), doughy(), .014, .002, 60)
    b = p.part('Cutters', 1500, vox=.0011); brass = lumpy(0xD0A152, 0x9C7030, .5, 90); O = np.array(star5(.033, .56, .35))
    b.P(lambda x, y, z: smax(np.abs(poly2(x - .088, y + .058, O) - .001) - .0016, np.abs(z - .0145) - .0095, .001), brass, (.048, .128, -.098, -.018, .004, .025)); b.P(lambda x, y, z: smax(np.abs(poly2(x - .088, y + .058, O) - .002) - .0030, np.abs(z - .0232) - .0018, .001), brass, (.048, .128, -.098, -.018, .020, .026))
    for z, w in ((.0145, .0016), (.0232, .0030)): b.P(lambda x, y, z_, z=z, w=w: smax(np.abs(np.hypot(x - .030, y + .028) - .026) - w, np.abs(z_ - z) - (.0095 if w < .002 else .0018), .001), brass, (-.002, .062, -.060, .004, .004, .026))
    b.line([(.004, -.028, .023), (.016, -.028, .038), (.044, -.028, .038), (.056, -.028, .023)], .0028, brass)
@prop('stove', 'Treat_breadset', .0018)
def bread_set(p):
    c = p.part('BreadBoard', 1300); PAL = np.array([rgb(h) for h in (0xB57C46, 0xCB955A, 0xB9834E)])
    def d(x, y, z): s_ = np.minimum(np.abs(y - .040), np.abs(y + .040)); return smax(rbox(x, y, z, (0, 0, .011), (.142, .121, .011), .007) + .0016 * (1 - ss(s_, .0004, .0030)), .0105 - np.hypot(x - .118, y), .004)
    def tone(x, y, z):
        i = np.clip(np.floor((y + .121) / .0807), 0, 2).astype(int); w = .004 * np.sin(x * 20 + i * 2.2) + .002 * np.sin(x * 51); o = mix(PAL[i], 0x7F5230, .42 * ss(np.sin((y + w) * 470 + i * 2), .1, .95)); s_ = np.minimum(np.abs(y - .040), np.abs(y + .040)); o = mix(o, 0x67422A, .6 * (1 - ss(s_, .0004, .0030)))
        f = np.hypot((x + .025) / .095, (y + .030) / .062) + .24 * noise(x, y, z * 0, 60) + .10 * noise(x, y, z * 0, 190); return mix(o, 0xF1E6D2, .88 * (1 - ss(f, .72, 1.06)) * (z > .014))   # flour
    c.P(d, tone, (-.144, .144, -.123, .123, -.001, .023))
    s = p.part('Scoop', 900, vox=.0012); tin = lumpy(0xB4BAC4, 0x8A919E, .45, 60)
    with s.at((-.090, -.062, .0235), az=-24):   # a little flour scoop, some left in it
        s.P(lambda x, y, z: smax(smax(np.abs(np.hypot(y, z - .0185) - .0165) - .0018, z - .021 - .20 * np.maximum(-x, 0), .002), np.abs(x) - .030, .002), tin, (-.031, .031, -.020, .020, 0, .034)); s.ball((.029, 0, .0150), (.0035, .0160, .0140), tin, .002)
        s.rod((.030, 0, .0190), (.072, 0, .0210), .0062, grain(0x9A6238, 0x6A4024, 0, 160, .5), .0072); s.ball((-.002, 0, .0120), (.024, .0125, .0100), lumpy(0xF4EBDA, 0xDCCDB2, .5, 120), .001, .001, 150)
    r = p.part('RollingPin', 1500, pivot=('PinAt', (.010, .072, .0462)))   # along X in the hands: the ends are round, .0112, their middles .150 out
    with r.at((.010, .072, .0462)):
        wd = grain(0xDDB27A, 0xB07F48, 0, 110, .5)
        with r.at((0, 0, 0), ay=90): r.lathe([(0, -.110)] + turned([(.0190, -.110), (.0232, -.103), (.0240, -.050), (.0240, .050), (.0232, .103), (.0190, .110)], 4) + [(0, .110)], wd, r=.0008)
        for q in (-1, 1): r.line([(q * .105, 0, 0), (q * .118, 0, 0), (q * .150, 0, 0), (q * .180, 0, 0)], .0112, grain(0xA9693C, 0x74452A, 0, 150, .5), k=.0006); r.ball((q * .183, 0, 0), (.0095, .0136, .0136), 0x8A5230, .003); r.torus((q * .1125, 0, 0), .0100, .0030, 0x6A4024, axis=0, k=.0006)
@prop('stove', 'Treat_doughbowl', .0018)
def dough_bowl(p):
    c = p.part('DoughBowl', 1500); china = lumpy(0xF0E8D8, 0xD6C8AE, .4, 40); band = lambda x, y, z: mix(china(x, y, z), 0x4C7F88, .95 * np.maximum(ss(.0075 - np.abs(z - .072), 0, .002), ss(.0018 - np.abs(z - .058), 0, .001)))
    c.lathe([(0, .002), (.050, .002)] + turned([(.052, .004), (.074, .022), (.096, .056), (.106, .090)], 5) + [(.1075, .098), (.0985, .098)] + turned([(.0975, .092), (.086, .056), (.064, .024), (.040, .012)], 5) + [(0, .012)], band, r=.0018)
    c.ball((0, 0, .086), (.097, .097, .047), doughy(0xF0DCB4, 0xDDBF8C), .001, .0025, 40)
    t = p.part('Cloth', 2600, vox=.0020)
    def sheet(x, y):   # over the dough, then down past the rim in folds, longer at its corners
        r = np.hypot(x, y); a = np.arctan2(y, x); f = ss(r, .100, .122); return .1395 - .034 * (np.minimum(r, .104) / .104) ** 2 - 1.9 * np.maximum(r - .108, 0) + .0035 * np.sin(a * 11 + 1) * f, r
    def cloth(x, y, z): h, r = sheet(x, y); s = np.sqrt(1 + (1.9 * ss(r, .102, .112)) ** 2); e = np.abs(z - h - .002) / s - .0022; a = np.arctan2(y, x); q = np.maximum(np.abs(x), np.abs(y)); return smax(e, (r - .1285 - .0085 * np.cos(4 * (a - pi / 4)) * -1 + .0025 * np.sin(a * 11 + 1)) * .7, .003)
    line_ = lambda v: ss(.0040 - np.abs(np.abs(v) - .066), 0, .0015) + .8 * ss(.0014 - np.abs(np.abs(v) - .056), 0, .0008)
    t.P(cloth, lambda x, y, z: mix(lumpy(0xF1E9D8, 0xD9CCB2, .5, 60)(x, y, z), 0xB4473C, np.maximum(line_(x), line_(y))), (-.145, .145, -.145, .145, .050, .148), .001)
@prop('stove', 'Treat_pieset', .0014)
def pie_set(p):
    c = p.part('PieDish', 2000); terra = lumpy(0xB9654A, 0x8E4530, .5, 45); raw = lumpy(0xF1DCB2, 0xDCBB84, .5, 60)
    c.lathe([(0, .002), (.074, .002), (.104, .031), (.112, .034), (.112, .038), (.101, .038), (.072, .008), (0, .008)], lambda x, y, z: mix(terra(x, y, z), 0xE9D7BC, .8 * ss(.0018 - np.abs(z - .020), 0, .001)), r=.0014, ribs=36, rib=.0012)
    c.lathe([(0, .008), (.070, .009), (.092, .031), (.100, .040), (.096, .041), (.068, .013), (0, .012)], raw, r=.0014)
    for i in range(30): a = i * tau / 30; c.ball((.1015 * math.cos(a), .1015 * math.sin(a), .0425), (.0098, .0098, .0062), raw, .0025, .0006, 200)   # pinched all round by a thumb
    for i in range(9): a = i * 2.4; q = .055 * math.sqrt((i + .3) / 9); c.ball((q * math.cos(a), q * math.sin(a), .0150), (.0012, .0012, .0012), 0x9A7440, .0004)   # pricked with a fork
    b = p.part('Berries', 2300)
    with b.at((.040, .172, 0)):
        b.lathe([(0, .002), (.026, .002)] + turned([(.027, .003), (.043, .018), (.056, .044)], 5) + [(.052, .045)] + turned([(.039, .021), (.024, .010)], 3) + [(0, .009)], lambda x, y, z: mix(lumpy(0x86A89E, 0x66897F, .5, 60)(x, y, z), 0xEFE8DA, .8 * ss(z, .0405, .0435)), r=.0014)
        b.ball((0, 0, .028), (.044, .044, .012), 0x3A1830, .001); g = np.random.default_rng(8)
        for i in range(30):
            q = .043 * math.sqrt((i + .5) / 30); a = i * 2.39996; s = .0082 * g.uniform(.88, 1.12); h = (0x6A2442, 0x8C2E44, 0x3E3868, 0x50498A, 0xA63A4C)[int(g.integers(5))]; b.ball((q * math.cos(a), q * math.sin(a), .042 + .007 * (1 - (q / .043) ** 2)), s, lumpy(h, 0x2A1226, .3, 200), .0004)
@prop('stove', 'Treat_mill', .0015)
def coffee_mill(p):
    S = .125; c = p.part('Mill', 2600); w1, w2 = grain(0xA3673C, 0x74452A, 2, 80, .55), lambda ax: grain(0x6B4229, 0x48291A, ax, 90, .5); brass = lumpy(0xD0A152, 0x9C7030, .5, 80); steel = lumpy(0xB4BAC4, 0x868D9A, .5, 80)
    c.box((0, 0, .014), (S, S, .104), w1, .007, .001); c.box((0, 0, .002), (S + .024, S + .024, .017), w2(0), .007, .001); c.box((0, 0, .113), (S + .018, S + .018, .014), w2(0), .006, .001)
    c.box((0, -S / 2, .030), (.090, .014, .056), grain(0xBC8450, 0x8A5830, 0, 90, .5), .005, .0008); c.ball((0, -S / 2 - .013, .058), (.0095, .0085, .0095), brass, .002)
    c.lathe([(0, .126), (.028, .126)] + turned([(.027, .130), (.035, .143), (.053, .163), (.060, .174)], 5) + [(.0555, .175)] + turned([(.047, .163), (.030, .146)], 4) + [(0, .143)], brass, r=.0013)
    c.ball((0, 0, .154), (.043, .043, .012), 0x2E1A12, .001); g = np.random.default_rng(5)
    for i in range(44):   # beans, each with its crease
        q = .044 * math.sqrt((i + .5) / 44); a = i * 2.39996; h = (0x5A3420, 0x6B4028, 0x472818)[int(g.integers(3))]
        with c.at((q * math.cos(a), q * math.sin(a), .1655 - .10 * q), az=float(g.uniform(0, 180))): c.P(lambda x, y, z: ell(x, y, z, (0, 0, 0), (.0066, .0046, .0038)) + .0010 * np.exp(-(y / .0009) ** 2) * (z > 0), lambda x, y, z, h=h: mix(paint(len(x), h), 0x24120A, .8 * np.exp(-(y / .0010) ** 2) * (z > 0)), (-.007, .007, -.005, .005, -.004, .004), .0003)
    k = p.part('Crank', 1200, pivot=('CrankAt', (0, 0, .200)))   # turns about its spindle; its knob stands .098 out along +X, a fist round it (r .0125, its middle z .238)
    k.rod((0, 0, .150), (0, 0, .206), .0052, steel); k.ball((0, 0, .211), (.0105, .0105, .0075), brass, .002); k.line([(0, 0, .206), (.040, 0, .211), (.080, 0, .206), (.098, 0, .205)], .0056, steel, k=.002)
    k.ball((.098, 0, .205), (.0085, .0085, .0050), brass, .001); k.lathe([(0, .210)] + turned([(.0075, .210), (.0118, .222), (.0132, .240), (.0112, .255), (.0050, .262)], 5) + [(0, .262)], grain(0xA3673C, 0x74452A, 2, 120, .5), (.098, 0, 0), .0006)
@prop('stove', 'Treat_drip', .0012)
def dripper(p):
    j = p.part('Jug', 1500); tea = lambda x, y, z: mix(lumpy(0x3A2016, 0x2A150D, .4, 50)(x, y, z), 0x9A6236, .8 * ss(z, .0325, .0355))
    j.lathe([(0, .004)] + turned([(.043, .004), (.0495, .012), (.0490, .026), (.0470, .036)], 5) + [(0, .036)], tea, r=.0008)   # the coffee in it
    j.torus((0, 0, .0815), .0305, .0052, grain(0xA3673C, 0x74452A, 0, 160, .4), flat=1.5); j.line([(.0300, 0, .0790), (.056, 0, .076), (.071, 0, .056), (.064, 0, .032), (.0500, 0, .022)], .0052, lumpy(0xA9C6D0, 0x86A7B4, .4, 60))   # a wooden collar, a glass handle
    p.glass('JugGlass', lambda: chimney([(.0500, .003), (.0535, .012), (.0525, .034), (.0440, .058), (.0330, .076), (.0325, .088)]), (.80, .90, .94), .30)
    c = p.part('Dripper', 2200, pivot=('DripperAt', (0, 0, .088))); china = lumpy(0xF2EBDD, 0xDACDB6, .35, 45); paper = lumpy(0xDEC49A, 0xC6A674, .4, 90)
    c.lathe([(0, .088), (.046, .088), (.050, .091), (.046, .0955), (.028, .096), (.034, .106), (.0675, .154), (.0670, .158), (.0630, .157), (.030, .112), (0, .110)], china, r=.0014)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .0275 - .72 * (z - .112) - .0008 * np.sin(np.arctan2(y, x) * 18)) * .81 - .0011, np.abs(z - .137) - .029, .001), paper, (-.072, .072, -.072, .072, .106, .167), .0006)
    c.ball((0, 0, .134), (.0465, .0465, .0060), lumpy(0x4A2A1A, 0x2A150C, .7, 150), .001, .0012, 150)
    c.line([(-.060, 0, .148), (-.084, 0, .150), (-.093, 0, .134), (-.084, 0, .117), (-.046, 0, .112)], .0056, china)
@prop('stove', 'Treat_skillet', .0018)
def the_skillet(p):   # its handle to the room (-Y): a flat grip, .0290 x .0150, its middle (0, -.222, .0835)
    c = p.part('Trivet', 1100); iron = lumpy(0x45414C, 0x2C2932, .5, 40)
    for k in range(3): a = k * tau / 3 + .5; c.line([(.086 * math.cos(a), .086 * math.sin(a), .038), (.099 * math.cos(a), .099 * math.sin(a), .024), (.104 * math.cos(a), .104 * math.sin(a), .008), (.114 * math.cos(a), .114 * math.sin(a), .006)], .0062, iron)
    c.torus((0, 0, .040), .086, .0060, iron); c.line([(-.084, -.028, .040), (.084, -.028, .040)], .0050, iron); c.line([(-.084, .028, .040), (.084, .028, .040)], .0050, iron)
    s = p.part('Pan', 2600, pivot=('PanAt', (0, 0, .047))); cast = lambda x, y, z: mix(lumpy(0x3E3A45, 0x28252E, .5, 34)(x, y, z), 0x6B4A38, .60 * (1 - ss(np.hypot(x, y) + .010 * noise(x, y, z, 40), .066, .100)) * (z > .050))   # seasoned brown in the middle
    s.lathe([(0, .0475), (.100, .0475), (.110, .053), (.126, .088), (.126, .092), (.119, .092), (.104, .0585), (0, .0565)], cast, r=.0018)
    s.P(lambda x, y, z: smax(np.hypot((x - np.sign(x) * .125) / 1.0, y / 1.35) - .016, np.abs(z - .088) - .0042, .003), cast, (-.146, .146, -.026, .026, .082, .094), .006)   # two pouring lips
    def grip(x, y, z): t = np.clip((-.112 - y) / .165, 0, 1); w = np.interp(t, [0, .22, .55, .85, 1], [.0200, .0125, .0145, .0165, .0150]); e = smax(np.abs(x) - w, np.abs(z - .0835 - .004 * np.sin(t * pi)) - .0075, .0075); return smax(smax(e, np.abs(y + .197) - .087, .014), .0068 - np.hypot(x, (y + .264) * .75), .004)
    s.P(grip, cast, (-.024, .024, -.286, -.106, .070, .098), .008)
    s.box((.034, .030, .0575), (.030, .026, .0135), lumpy(0xF7DA82, 0xE8BE58, .4, 80), .005, .002)   # a pat of butter waiting
@prop('stove', 'Treat_fork', .0020)
def toasting_fork(p):
    c = p.part('Crate', 2200, vox=.0016); cx, cy, W, D = -.005, -.112, .154, .110; wd, dk = lambda ax: grain(0xB07A48, 0x7E5230, ax, 120, .5), grain(0x8A5C3A, 0x5E3C26, 0, 90, .5)
    c.box((cx, cy, .003), (W - .010, D - .010, .010), dk, .003, .0006)
    for z in (.008, .037):
        for q in (-1, 1): c.box((cx, cy + q * D / 2, z), (W + .004, .009, .024), wd(0), .003, .0006); c.box((cx + q * W / 2, cy, z), (.009, D - .008, .024), wd(1), .003, .0006)
    for q in (-1, 1):
        for r in (-1, 1): c.box((cx + q * (W / 2 - .008), cy + r * (D / 2 - .008), .006), (.012, .012, .056), dk, .003, .0006)
    crumb, crust = lumpy(0xF2DEB4, 0xDDBF86, .5, 160), 0xA86C34
    for k in range(3):   # slices of bread on their edges
        with c.at((cx - .058 + k * .0165, cy + .004, .014), ay=-10): c.P(lambda x, y, z: smax(smin(rbox(x, y, z, (0, 0, .022), (.0065, .036, .022), .006), ell(x, y, z, (0, 0, .044), (.0072, .041, .018)), .010), np.abs(x) - .0062, .003), lambda x, y, z: mix(crumb(x, y, z), crust, ss(np.maximum(np.maximum(np.abs(y) - .0315, z - .055 + 9 * y * y), .004 - z), -.001, .002)), (-.008, .008, -.043, .043, -.001, .064), .0004)
    for k in range(2): y = cy - .026 + k * .026; c.line([(cx + .000, y, .050 + k * .002), (cx + .026, y + .004, .045), (cx + .062, y - .003, .049)], .0115, lumpy(0xB5573E, 0x8A3828, .5, 90), k=.0006); c.ball((cx + .073, y - .003, .050), (.0045, .0030, .0030), 0x7A3226, .002)
    for k, (x, y, z) in enumerate(((.024, .030, .026), (.044, .034, .026), (.060, .024, .027), (.036, .028, .042), (.056, .036, .043))): c.cyl((cx + x, cy + y, z - .008), .0098, .0175, lumpy(0xFBF6EE, 0xE6DCCF, .4, 90), .0045, .0004)
    M = (.045, .37, 0); f = p.part('ToastFork', 2200, vox=.0014, pivot=('ForkAt', M))   # leaning on the hearth's side; its grip is round, .0135, from .045 to .165 up it
    with f.at(M, ay=-8.3):
        iron = lumpy(0x4E4A55, 0x322F38, .5, 60); steel = lumpy(0xB8BEC8, 0x8A919E, .5, 90); f.lathe([(0, .002)] + turned([(.0110, .003), (.0150, .016), (.0138, .040), (.0135, .060), (.0135, .150), (.0125, .180), (.0100, .198)], 4) + [(0, .200)], grain(0xA3673C, 0x6E4126, 2, 120, .55), r=.0006)
        for z in (.036, .172): f.torus((0, 0, z), .0132, .0016, 0x5E3820, k=.0006)
        f.lathe([(0, .196), (.0110, .197), (.0105, .216), (0, .218)], 0xC89A4C, r=.0010); f.rod((0, 0, .210), (0, 0, .660), .0056, iron); f.lathe([(0, .650), (.0095, .651), (.0090, .671), (0, .673)], 0xC89A4C, r=.0010)
        for q in (-1, 1): f.line([(0, 0, .660), (q * .008, 0, .676), (q * .021, 0, .694), (q * .0215, 0, .760), (q * .020, 0, .822)], .0046, steel, .0026)
@prop('stove', 'Treat_eatfork', .0009)
def eating_fork(p):   # the way it is held: tines at -Y, handle to +Y
    c = p.part('EatFork', 1100); st = lumpy(0xC3C8D0, 0x99A0AC, .45, 120)
    c.line([(0, .060, .0040), (0, .010, .0050), (0, -.060, .0040), (0, -.098, .0045), (0, -.118, .0030)], .0048, st, .0040, k=.001); c.ball((0, .058, .0040), (.0078, .0150, .0042), st, .004)
    c.box((0, -.121, .0000), (.0225, .0110, .0056), st, .0027, .003)
    for x in (-.0088, 0, .0088): c.line([(x, -.122, .0030), (x, -.140, .0046), (x, -.163, .0020)], .0024, st, .0016, k=.001)


# ================================================================ the ice: Old Halvard's pick, and the pond's lid in pieces
@prop('ice', 'Item_icepick', .0026)
def icepick(p):   # held like the miners' pick: the handle along Z from the fist at 0, the long spike toward -Y
    c = p.part('IcePick', 3200); steel = lumpy(0x8FA0AC, 0x5C6C7A, .5, 45); bright = lambda x, y, z: mix(steel(x, y, z), 0xDCE8EF, .85 * ss(-y, .12, .27)); cloth = lumpy(0x2F5F86, 0x1F4262, .45, 90)
    c.line([(0, 0, -.045), (0, .006, .20), (0, -.004, .45), (0, 0, .735)], .0185, grain(0xC39A66, 0x8E6538, 2, 45, .5), .0205, n=5); c.ball((0, 0, -.050), (.027, .027, .022), grain(0xC39A66, 0x8E6538, 2, 45, .5), .008)
    for i in range(18): c.torus((0, 0, -.018 + i * .0140), .0185, .0076, cloth, flat=1.0)   # Halvard's blue yarn round the grip
    c.line([(0, .018, -.045), (.012, .046, -.080), (0, .030, -.125), (-.012, .010, -.082), (0, -.012, -.050)], .0052, lumpy(0x8A4B32, 0x5E3020, .4, 90))   # a wrist loop
    c.box((0, 0, .675), (.058, .078, .085), steel, .014); c.cyl((0, 0, .752), .024, .012, 0x6B4526, .004)   # the socket, the handle's end in it
    c.line([(0, -.030, .722), (0, -.130, .728), (0, -.225, .706), (0, -.305, .655)], .0270, bright, .0055, k=.006)   # the spike, drooping to a point
    c.P(lambda x, y, z: smax(np.abs(z - .722 + 1.6 * np.maximum(y - .06, 0) ** 2) - .0165 + .055 * np.maximum(y - .07, 0), smax(np.abs(x) - .018 - .16 * np.maximum(y - .04, 0), np.abs(y - .095) - .075, .008), .006), lambda x, y, z: mix(steel(x, y, z), 0xDCE8EF, .8 * ss(y, .13, .165)), (-.050, .050, .015, .175, .670, .750), .004)   # and a small broad blade behind
    for s in (1, -1): c.ball((s * .029, 0, .717), (.006, .010, .010), 0xC58A3E, .002)
def ice_shard(p, R, seed):   # a plate of pond ice lying flat: clear blue through the middle, white where it broke
    c = p.part('IceShard', 900); g = np.random.default_rng(seed); n = 5 + seed % 2; a = np.sort((np.arange(n) + g.uniform(-.28, .28, n)) * tau / n); r = R * g.uniform(.72, 1.12, n); O = np.stack([r * np.cos(a), r * np.sin(a)], 1)
    white = lambda x, y, z: mix(mix(lumpy(0x9CC6DA, 0x6FA3BE, .5, 22)(x, y, z), 0xF2F8FB, .92 * ss(poly2(x, y, O), -.030, -.004)), 0xF2F8FB, .7 * ss(noise(x, y, z, 34), .45, .8))
    c.P(lambda x, y, z: smax(poly2(x, y, O) + .10 * np.abs(z - .026) - .004 * noise(x, y, z, 60), np.abs(z - .026) - .022, .007), white, (-1.2 * R, 1.2 * R, -1.2 * R, 1.2 * R, 0, .052), .003)
for i_, (R_, s_) in enumerate(((.30, 4), (.23, 7), (.15, 12))): prop('ice', 'Ice_shard%d' % (i_ + 1), .0034)(lambda p, R=R_, s=s_: ice_shard(p, R, s))


# ================================================================ Biscuit's basket, and your coat with her in it (2026-12-29)
@prop('cat', 'Decor_catbasket', .0030)
def cat_basket(p):   # woven willow, low at the front (-Y) where she steps in, a plaid cushion in it. Its cushion's middle is at .128 (cat.gd BASKET_LIE)
    c = p.part('CatBedBasket', 15000); A, B = .455, .425; tone = [0xB8864C, 0xA87540, 0xC89A5E, 0x9A6A38]
    ang = lambda x, y: np.arctan2(y / B, x / A)
    top = lambda a: .245 - .105 * ss(np.cos(a + pi / 2), .45, .95) + .004 * np.sin(a * 5)   # the rim: down in front, a little uneven
    out = lambda z: .80 + .20 * np.sin(np.clip(z / .20, 0, 1) * pi / 2) ** .8                  # it bellies out from its foot
    def wall(x, y, z): return (np.sqrt((x / A) ** 2 + (y / B) ** 2) / out(z) - 1) * .43
    def weave(x, y, z):
        a = ang(x, y); row = z / .0190; j = np.floor(row); fz = row - j - .5; st = np.cos(a * 22 + pi * j)   # over one stake, under the next
        return st, fz, j, a
    def d(x, y, z):
        st, fz, j, a = weave(x, y, z); r = .0095 * np.sqrt(np.clip(1 - (fz * 2) ** 2 * .80, 0, 1)); e = np.abs(wall(x, y, z) - .0055 * st) - r
        return smax(smax(e * .8, z - top(a) + .006, .006), .006 - z, .004)
    def col(x, y, z):
        st, fz, j, a = weave(x, y, z); k = ((j * 7 + np.floor(a * 3.1)) % 4).astype(int); q = sum(paint(len(x), t) * (k == i).reshape(-1, 1) for i, t in enumerate(tone))
        return mix(mix(q, 0x5F3D1C, .75 * ss(np.abs(fz), .30, .5) + .30 * ss(-st, .5, 1)), 0xE2BC80, .28 * ss(np.sin(a * 260 + z * 60), .3, 1) * ss(st, 0, 1))
    c.P(d, col, (-.50, .50, -.47, .47, 0, .262), .002)
    c.P(lambda x, y, z: smax((np.sqrt((x / (A * .82)) ** 2 + (y / (B * .82)) ** 2) - 1) * .36, np.abs(z - .012) - .010, .006), lumpy(0x9A6A38, 0x6E4622, .5, 40), (-.40, .40, -.38, .38, 0, .026), .003)
    for w in (0, 1, 2):   # the rim: three rods wound round each other
        L = [q + .0115 * np.array([math.cos(t) * math.cos(16 * t + w * tau / 3), math.sin(t) * math.cos(16 * t + w * tau / 3), math.sin(16 * t + w * tau / 3)]) for q, t in zip([np.array([A * .995 * math.cos(t), B * .995 * math.sin(t), float(top(np.array(t)))]) for t in np.linspace(-pi, pi, 193)], np.linspace(-pi, pi, 193))]
        for i in range(0, 192, 12): c.line(L[i:i + 13], .0118, lumpy(tone[w], 0x6E4622, .45, 60), k=.001, n=2)
    for s in (-1, 1):   # a loop to carry it by at each side
        z = float(top(np.array(0.0))); c.line([(s * (A + .002), -.075, z - .020), (s * (A + .030), -.058, z + .030), (s * (A + .036), 0, z + .052), (s * (A + .030), .058, z + .030), (s * (A + .002), .075, z - .020)], .0115, lumpy(0xA87540, 0x6E4622, .5, 60), k=.002)
        for y in (-.070, .070): c.torus((s * (A + .006), y, z - .008), .0165, .0050, 0xE6CC98, axis=1, k=.001)
    t = p.part('CatBedTag', 900, .0011); a = -pi / 2; y = -B - .020   # a wooden tag on a string at the low front, a paw print burnt in it (no name: she may have another)
    t.line([(-.012, y + .012, .150), (0, y - .001, .126), (.012, y + .012, .150)], .0024, 0xB23A2E, k=.0008)
    def paw(x, z): return np.minimum(np.sqrt((x / 1.15) ** 2 + (z - .084) ** 2) - .0105, np.min([np.hypot(x - u, z - v) - .0054 for u, v in ((-.0165, .0985), (-.0060, .1050), (.0060, .1050), (.0165, .0985))], 0))
    t.P(lambda x, y_, z: smax(np.hypot(x, z - .093) - .034 - .0008 * np.sin(np.arctan2(z - .093, x) * 9), np.abs(y_ - y) - .0060, .0035) + .0016 * (1 - ss(paw(x, z), -.001, .001)) * (y_ < y), lambda x, y_, z: mix(lumpy(0xE2BE88, 0xB98C52, .5, 70)(x, y_, z), 0x54301A, .92 * (y_ < y) * (1 - ss(paw(x, z), -.0006, .0006))), (-.037, .037, y - .008, y + .008, .057, .129), .001)
    m = p.part('CatBedCushion', 5200); a_, b_ = A * .905, B * .905
    dent = lambda x, y: .024 * np.exp(-((x / .24) ** 2 + ((y + .01) / .21) ** 2))   # the hollow she has slept into it
    def pil(x, y, z):
        q = np.sqrt((x / a_) ** 2 + (y / b_) ** 2); h = .046 * np.sqrt(np.clip(1 - q ** 5, 0, 1)); cz = .102; hi = cz + h - dent(x, y) + .0035 * np.sin(np.arctan2(y, x) * 15) * ss(q, .72, .95)
        return smax(np.maximum((q - 1) * .30, 0) + np.maximum(z - hi, (cz - h) - z) * .8, (q - 1) * .30, .010) - .0012 * noise(x, y, z, 40)
    def plaid(x, y, z):
        u, v = x / .092, y / .092; q = paint(len(x), 0xA83B30)
        for f, h_, lo, hi, k in ((u, 0x6E211E, .20, .26, .55), (v, 0x6E211E, .20, .26, .55), (u + .5, 0xF1E3C6, .030, .045, .85), (v + .5, 0xF1E3C6, .030, .045, .85), (u + .33, 0x2F4B40, .035, .050, .8), (v + .33, 0x2F4B40, .035, .050, .8)): q = mix(q, h_, k * (1 - ss(np.abs(f % 1 - .5), lo, hi)))
        return mix(q, 0x3A1512, .16 * (np.sin((x + y) * 1500) > .4))
    m.P(pil, plaid, (-.42, .42, -.40, .40, .040, .160), .004)
    m.P(lambda x, y, z: np.hypot((np.sqrt((x / a_) ** 2 + (y / b_) ** 2) - 1) * .40, z - .104) - .0072 - .0010 * np.sin(np.arctan2(y, x) * 150), 0xF0E2C4, (-.43, .43, -.41, .41, .092, .116), .002)

@prop('cat', 'Coat_tuck', .0040)
def coat_tuck(p):   # night 7: the front of your own coat with two cats inside it, seen from above. +Y is away from you, the opening's middle on the origin (lost_cat.gd). The wool is pale: the game dyes it
    c = p.part('CoatWool', 5200); pale = lambda x, y, z: mix(lumpy(0xF4F4F4, 0xBDBDBD, .45, 24)(x, y, z), 0xFFFFFF, .30 * (noise(x, y, z, 190) > .35))
    RA, RB = .245, .185; lip = lambda x, y: -.075 * np.exp(-(x / .085) ** 2) * ss(y, .02, .14) + .035 * ss(-y, .0, .15)   # it hangs open at the front, and rides up to your neck at the back
    def bag(x, y, z):
        a = np.arctan2(y, x); fold = .0060 * np.sin(a * 11 + z * 9) * ss(-z, .06, .25) + .0040 * np.sin(z * 46 + a * 3) * ss(-z, .10, .30)
        out = ell(x, y, z, (0, 0, -.150), (RA + .050, RB + .045, .330)) - fold; hollow = ell(x, y, z, (0, 0, -.130), (RA + .018, RB + .016, .290))
        return smax(smax(smax(out, -hollow, .010), z - lip(x, y), .010), -y - .150, .02)
    c.P(bag, pale, (-.32, .32, -.17, .26, -.50, .06), .003)
    c.P(lambda x, y, z: smax(smax(np.abs(ell(x, y, z, (0, 0, -.150), (RA + .055, RB + .050, .335))) - .0065, np.abs(x - .004) - .036, .006), np.maximum(z + .115, .03 - y), .006), lambda x, y, z: pale(x, y, z) * .86, (-.05, .06, .03, .26, -.47, -.10), .004)   # the flap the toggles close
    t = p.part('CoatTrim', 3600); fleece = lumpy(0xF1E5CC, 0xCDB78E, .6, 90)
    A = np.linspace(-.92 * pi / 2, 1.5 * pi - .08 * pi / 2, 44); L = np.array([(RA * 1.10 * math.cos(a), RB * 1.12 * math.sin(a), 0) for a in A]); L[:, 2] = lip(L[:, 0], L[:, 1]) + .004
    t.P(lambda x, y, z: np.min([cap(x, y, z, L[i], L[i + 1], .0300, .0300) for i in range(len(L) - 1)], 0) - .0045 * noise(x, y, z, 95) - .0025 * noise(x, y, z, 220), fleece, (-.32, .32, -.26, .26, -.12, .08), .004)
    for i, z in enumerate((-.165, -.285)):
        y = (RB + .050) * math.sqrt(max(0, 1 - ((z + .150) / .335) ** 2)) + .012
        with t.at((.004, y, z), ay=9 * (-1) ** i): t.rod((-.036, 0, 0), (.036, 0, 0), .0095, grain(0xD9B27C, 0x9A7040, 0), .0062); t.line([(-.066, -.010, -.008), (-.026, .004, -.010), (0, .009, 0), (-.026, .004, .010), (-.066, -.010, .008)], .0036, 0x5A3820)


# ================================================================ night 7: the old shed in the woods past the pond (lost_cat.gd)
OLD = [(0x8F7E6C, 0x5E5042), (0x82715F, 0x54473A), (0x9A8975, 0x6A5B4B), (0x756553, 0x4A3E32)]
@prop('shed', 'Shed_hut', .0100)
def old_shed(p):   # 2.7 wide, 2.4 deep, its doorway in the front (-Y) from x -.62 to .34; the floor's top is at .06. Grey boards that have shrunk apart, one gone, a roof that sags under its snow
    BEAM = grain(0x6E5C49, 0x43362A, 2); BX = grain(0x6E5C49, 0x43362A, 0); BY = grain(0x6E5C49, 0x43362A, 1); W, D = 1.35, 1.20
    c = p.part('Walls', 17000)
    def plank(a0, a1, at, z0, z1, along, i, th=.030, lean=0.0):
        t = OLD[(i * 7 + 3) % 4]; o = .008 * math.sin(i * 2.7 + at * 5); w = a1 - a0; mid = (a0 + a1) / 2; col = grain(*t, 2, 90, .6); worn = .020 * math.sin(i * 1.9)
        mossy = lambda x, y, z, z0=z0: mix(mix(col(x, y, z), 0x3C342A, .55 * (1 - ss(z, z0, z0 + .30))), 0x6F7A4C, .35 * (1 - ss(z, z0, z0 + .45)) * ss(noise(x, y, z, 14), .1, .8))
        with c.at((mid, at + o, z0) if along == 'x' else (at + o, mid, z0), ax=0 if along == 'x' else lean, ay=lean if along == 'x' else 0): c.box((0, 0, 0), (w, th, z1 - z0 + worn) if along == 'x' else (th, w, z1 - z0 + worn), of(mossy, 'wood', 2), .009, .002, .0015)
    top = lambda y: 2.02 + .20 * (-y + D) / (2 * D)   # higher at the front
    n = 11
    for i in range(n):
        a0 = -W + i * 2 * W / n; a1 = a0 + 2 * W / n - .010 - .010 * (i % 3 == 1)
        if i == 7: plank(a0, a1, D - .02, .92, top(D), 'x', i)   # broken off low: the moon looks in
        else: plank(a0, a1, D - .02, .03, top(D), 'x', i, lean=.4 * math.sin(i * 3.1))
    for s in (-1, 1):
        for i in range(10):
            b0 = -D + i * 2 * D / 10; b1 = b0 + 2 * D / 10 - .010 - .008 * (i % 4 == 2); plank(b0, b1, s * (W - .02), .03, top((b0 + b1) / 2), 'y', i + (20 if s > 0 else 40), lean=.4 * math.sin(i * 2.3))
    for i, (a0, a1) in enumerate(((-1.35, -1.16), (-1.15, -.92), (-.91, -.70), (.42, .63), (.645, .86), (.87, 1.09), (1.10, 1.35))): plank(a0, a1, -D + .02, .03, top(-D), 'x', i + 60)
    plank(-.70, .42, -D + .02, 1.99, top(-D), 'x', 70); c.box((-.14, -D - .012, 1.955), (1.26, .060, .085), BX, .012)
    for x in (-.665, .385): c.box((x, -D + .005, .02), (.075, .085, 1.96), BEAM, .012)
    for sx in (-1, 1):
        for sy in (-1, 1): c.box((sx * (W - .07), sy * (D - .07), .02), (.095, .095, top(sy * D) - .02), BEAM, .014)
        c.box((sx * (W - .055), 0, 1.02), (.055, 2 * D - .16, .085), BY, .012); c.box((sx * (W - .055), 0, 1.93), (.075, 2 * D - .10, .095), BY, .012)
    c.box((0, D - .055, 1.02), (2 * W - .16, .055, .085), BX, .012); c.box((0, D - .055, 1.92), (2 * W - .16, .075, .095), BX, .012); c.box((0, -D + .055, 2.08), (2 * W - .16, .060, .080), BX, .012)
    for i in range(7): t = OLD[(i * 3) % 4]; y0 = -D + .04 + i * .333; c.box((0, y0 + .16, .020), (2 * W - .06, .320, .040), grain(t[0], t[1], 0, 90, .6), .010, .002, .002)
    for sy in (-1, 1): c.box((0, sy * (D - .05), -.24), (2 * W - .02, .130, .262), BX, .020)   # the sills it stands on, down in the snow
    for sx in (-1, 1): c.box((sx * (W - .06), 0, -.24), (.130, 2 * D - .06, .262), BY, .020)
    c.box((-.14, -D - .20, -.10), (.86, .24, .055), lumpy(0x8C8E92, 0x64666A, .5, 14), .025, .004, .004)   # a flat stone for a step
    c.line([(1.02, -D - .012, 1.62), (1.02, -D - .050, 1.60), (1.02, -D - .056, 1.52), (1.02, -D - .024, 1.50)], .007, 0x4A3228); c.torus((1.02, -D - .038, 1.38), .115, .011, lumpy(0x6A4632, 0x3E2A20, .6, 60), axis=1, arc=lambda a, b: -.045 - b)   # a horseshoe on a nail
    r = p.part('Roof', 9000, .0115)
    pitch = math.degrees(math.atan2(.20, 2 * D))
    sag = lambda x, y: -.060 * np.cos(np.clip(x / 1.62, -1, 1) * pi / 2) * np.cos(np.clip(y / 1.5, -1, 1) * pi / 2)
    with r.at((0, 0, 2.185), ax=-pitch):
        for y in (-1.10, -.40, .40, 1.10): r.P(lambda x, y_, z, y=y: rbox(x, y_, z - sag(x, y_), (0, y, -.045), (1.50, .036, .042), .012), BX, (-1.52, 1.52, y - .05, y + .05, -.16, .02))
        for i in range(17):
            x0 = -1.56 + i * .1835; t = OLD[(i * 5 + 1) % 4]; L = 1.44 + .030 * math.sin(i * 2.9); col_ = grain(t[0], t[1], 1, 90, .6)
            r.P(lambda x, y_, z, x0=x0, L=L: rbox(x, y_, z - sag(x, y_), (x0 + .0880, 0, .014), (.0860, L, .014), .008), col_, (x0, x0 + .178, -L - .01, L + .01, -.075, .035), .002)
        def drift(x, y, z):
            e = np.maximum(np.abs(x) - 1.50 - .05 * np.sin(y * 4.3) - .02 * np.sin(y * 11 + 1), np.abs(y + .02) - 1.38 - .05 * np.sin(x * 3.7 + 1) - .02 * np.sin(x * 9)); h = .085 + .030 * np.sin(x * 1.9 + .6) * np.cos(y * 2.3) + .018 * noise(x, y, z * 0, 5)
            return smax(smax(e * .8, z - sag(x, y) * .55 - .030 - h, .13), .022 + sag(x, y) - z, .03)
        r.P(drift, snow(), (-1.62, 1.62, -1.50, 1.48, -.06, .20), .02)
    for i in range(9):   # icicles along the front eave
        x = -1.36 + i * .335 + .05 * math.sin(i * 2.1); L = .09 + .10 * abs(math.sin(i * 1.7)); r.rod((x, -1.435, 2.275), (x + .004, -1.437, 2.275 - L), .017, lumpy(0xDCEAF6, 0xB6CFE4, .5, 20), .003, .010)
    d_ = p.part('Door', 5200, .0070, pivot=('DoorHinge', (.350, -D + .005, .070)))   # drawn from its hinge; shut it fills the doorway, out toward -Y it swings
    with d_.at((.350, -D + .005, .070)):
        for i in range(5): x1 = -.010 - i * .190; t = OLD[(i * 5 + 2) % 4]; d_.box((x1 - .092, 0, .005 + .012 * (i % 2)), (.180, .028, 1.845 - .020 * (i % 3)), grain(t[0], t[1], 2, 90, .6), .008, .002, .0012)
        for z in (.26, 1.50): d_.box((-.485, .030, z), (.900, .030, .120), grain(0x6E5C49, 0x43362A, 0), .010)
        lo, hi = np.array([-.10, .030, .36]), np.array([-.87, .030, 1.52]); dv = (hi - lo) / np.linalg.norm(hi - lo)
        d_.P(lambda x, y, z: smax(smax(np.abs((x - lo[0]) * dv[2] - (z - lo[2]) * dv[0]) - .052, np.abs(y - .028) - .013, .006), np.abs((x - lo[0]) * dv[0] + (z - lo[2]) * dv[2] - .696) - .66, .006), grain(0x6E5C49, 0x43362A, 2), (-.95, -.04, .010, .046, .30, 1.60))
        for z in (.32, 1.56): d_.box((-.17, -.022, z - .020), (.330, .012, .046), lumpy(0x5A3A2C, 0x35231C, .7, 60), .005); [d_.ball((x, -.030, z + .003), (.010, .006, .010), 0x3A2822) for x in (-.05, -.17, -.29)]
        d_.line([(-.88, -.018, .98), (-.88, -.062, .96), (-.88, -.062, .82), (-.88, -.018, .80)], .010, lumpy(0x4A3228, 0x2C1E18, .6, 60))
    # what is in it: nobody has been here since Ada's day
    j = p.part('Junk', 9000, .0060)
    with j.at((.96, .82, .060), az=8): crate_(j, (0, 0, 0), .46, .40, .34)
    with j.at((.93, .84, .405), az=-14): crate_(j, (0, 0, 0), .40, .34, .28)
    with j.at((1.06, .10, .06), ay=-13): wheel_(j, (0, 0, .43))
    for i, (x, L, ax_) in enumerate(((-1.12, 1.62, 4), (-1.02, 1.48, 7))):   # a rake and a long spade against the left wall
        with j.at((x, -.62 + .20 * i, .06), ay=-5 - i, ax=-ax_):
            j.rod((0, 0, .02), (0, 0, L), .0165, grain(0x9A7A54, 0x6A4E32, 2), .014)
            if i: j.box((0, 0, 0), (.200, .022, .270), lumpy(0x6A5248, 0x45342C, .7, 40), .010)
            else: j.box((0, 0, 0), (.420, .040, .045), grain(0x8A6A48, 0x5E4428, 0), .010); [j.rod((-.18 + k * .06, 0, .02), (-.18 + k * .06, -.075, .01), .0075, 0x6A5248) for k in range(7)]
    j.line([(1.285, -.70, 1.62), (1.24, -.70, 1.60), (1.225, -.70, 1.52)], .010, 0x4A3228); [j.torus((1.225, -.70 + .012 * k, 1.36 - .010 * k), .150 - .006 * k, .0130, lumpy(0xA88A5C, 0x745C38, .6, 160), axis=0, k=.003) for k in range(3)]   # a coil of rope on a peg
    hy = p.part('Hay', 16000, .0050)   # the heap she has made her nest in, in the back left corner; its hollow's floor is at HayNest
    p.node('HayNest', (-.62, .50, .235))
    def hgt(x, y): q = np.sqrt(((x + .64) / .66) ** 2 + ((y - .54) / .60) ** 2); return .40 * np.clip(1 - q ** 2.2, 0, 1) ** .75 + .16 * np.exp(-(((x + 1.12) / .28) ** 2 + ((y - 1.0) / .28) ** 2)) - .215 * np.exp(-(((x + .62) / .30) ** 2 + ((y - .50) / .25) ** 2) ** 1.6)
    def heap(x, y, z):
        q = np.sqrt(((x + .64) / .66) ** 2 + ((y - .54) / .60) ** 2)
        return smax((z - .055 - hgt(x, y)) * .62 - .010 * noise(x, y, z, 13) - .004 * noise(x, y, z, 37), (q - 1.06) * .4, .02)
    hy.P(heap, lumpy(0x9A7A38, 0x6E5426, .7, 22), (-1.33, .06, -.10, 1.17, .050, .56), .01)
    R_ = random_.Random(5); tones = (0xE4C878, 0xD2B063, 0xC09A4C, 0xEAD594, 0xA98444, 0xD8BC70)
    for i in range(1500):   # and the straw itself, lying every way on it and past its edge
        a = R_.uniform(0, tau); q = 1.10 * math.sqrt(R_.uniform(0, 1)); x, y = -.64 + .66 * q * math.cos(a), .54 + .60 * q * math.sin(a)
        b_ = R_.uniform(0, tau); L = R_.uniform(.09, .22); dx, dy = L / 2 * math.cos(b_), L / 2 * math.sin(b_)
        if min(x - abs(dx), 9) < -1.29 or y + abs(dy) > 1.13: continue
        up = lambda u, v: .066 + max(0.0, float(hgt(np.float64(u), np.float64(v))))
        lift = R_.uniform(0, .006) + (R_.uniform(.01, .05) if i % 14 == 0 else 0)
        hy.line([(x - dx, y - dy, up(x - dx, y - dy)), (x, y, up(x, y) + .004), (x + dx, y + dy, up(x + dx, y + dy) + lift)], R_.uniform(.0030, .0048), tones[i % 6])
    bl = p.part('Blanket', 3200, .0060)   # an old horse blanket, pulled half off the crates
    def fold(x, y, z): return smax(np.abs(z - .118 - .030 * np.sin(x * 14 + y * 5) - .018 * np.sin(y * 23 + 1)) - .013, np.maximum(np.abs(x - .30 - .04 * np.sin(y * 9)) - .27, np.abs(y - .84 - .03 * np.sin(x * 11)) - .22) * .8, .016)
    bl.P(fold, lambda x, y, z: mix(mix(lumpy(0x7A3A30, 0x4E241E, .6, 26)(x, y, z), 0xD8C49A, .85 * (np.abs((x % .27) - .135) < .018)), 0x2E3E48, .8 * (np.abs(((x + .06) % .27) - .135) < .010)), (-.03, .64, .55, 1.12, .050, .200), .004)
def crate_(c, at, w, d, h):   # a slatted crate, open on top
    for i in range(3):
        z = at[2] + .012 + i * h / 3; t = OLD[(i * 3 + 1) % 4]
        for s in (-1, 1): c.box((at[0], at[1] + s * (d / 2 - .010), z), (w, .018, h / 3 - .022), grain(t[0], t[1], 0, 90, .6), .006); c.box((at[0] + s * (w / 2 - .010), at[1], z), (.018, d - .03, h / 3 - .022), grain(t[0], t[1], 1, 90, .6), .006)
    for sx in (-1, 1):
        for sy in (-1, 1): c.box((at[0] + sx * (w / 2 - .030), at[1] + sy * (d / 2 - .030), at[2]), (.036, .036, h), grain(0x6E5C49, 0x43362A, 2), .006)
    c.box((at[0], at[1], at[2] + .010), (w - .03, d - .03, .016), grain(*OLD[1], 0, 90, .6), .005)
def wheel_(c, at):   # a cart's wheel, one spoke gone
    x0, y0, z0 = at; w = grain(0x7E6448, 0x4E3C2A, 1)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(y - y0, z - z0) - .385) - .030, np.abs(x - x0) - .028, .010), lumpy(0x7E6448, 0x4E3C2A, .7, 30), (x0 - .03, x0 + .03, y0 - .42, y0 + .42, z0 - .42, z0 + .42))
    c.P(lambda x, y, z: smax(np.abs(np.hypot(y - y0, z - z0) - .421) - .006, np.abs(x - x0) - .030, .003), lumpy(0x5A3A2C, 0x35231C, .7, 40), (x0 - .03, x0 + .03, y0 - .43, y0 + .43, z0 - .43, z0 + .43))
    c.P(lambda x, y, z: smax(np.hypot(y - y0, z - z0) - .072, np.abs(x - x0) - .060, .014), lumpy(0x6E5640, 0x443424, .7, 40), (x0 - .06, x0 + .06, y0 - .08, y0 + .08, z0 - .08, z0 + .08))
    for i in range(10):
        if i == 3: continue
        a = i * tau / 10 + .2; c.rod((x0, y0 + .06 * math.cos(a), z0 + .06 * math.sin(a)), (x0, y0 + .37 * math.cos(a), z0 + .37 * math.sin(a)), .0175, w, .0145)


# ================================================================ what the keeper's own hands work with: wiping a window (frost.gd) and pouring the cocoa (cocoa_mug.gd)
@prop('chores', 'Item_wipecloth', .0016)
def wipecloth(p):
    # a rag bunched under a cupped mitten (the 'cradle' pose at Hands.ARM_SCALE, its middle .060 over the glass): z 0 is the glass, the fingers point to +Y. The palm
    # sits on the bunch; its folds run out from there all round, one corner is turned up over the fingertips and one hangs by the heel of the hand
    c = p.part('Wipecloth', 1700)
    def edge(a): return .094 + .012 * np.cos(4 * (a - .7)) + .006 * np.sin(3 * a + 1) + .004 * np.sin(11 * a) + .040 * bump(np.abs(((a + 2.05) + pi) % tau - pi), 0, .30) + .022 * bump(np.abs(((a - 1.15) + pi) % tau - pi), 0, .28)
    def folds(x, y): a = np.arctan2(y, x); q = np.hypot(x, y); return (.5 + .5 * np.sin(a * 9 + 1.1 * np.sin(a * 2 + .5) + q * 16)) * ss(q, .030, .075)
    def top(x, y):
        q = np.hypot(x / .95, (y + .004) / 1.10); a = np.arctan2(y, x)
        return .0085 + .0215 * (1 - ss(q, .028, .074)) + .0130 * folds(x, y) * (1 - .45 * ss(q, .085, .120)) + .018 * bump(y, .108, .016) * bump(x, .030, .034)
    def d(x, y, z): q = np.hypot(x, y); return smax(smax(z - top(x, y), .0010 - z, .005) * .62, (q - edge(np.arctan2(y, x))) * .8, .010) - .0007 * noise(x, y, z, 70)
    def col(x, y, z):
        e = edge(np.arctan2(y, x)) - np.hypot(x, y); q = mix(lumpy(0x86B0D4, 0x5F8DB8, .35, 60)(x, y, z), 0x3F6C98, .75 * (1 - ss(folds(x, y), .05, .55)) * ss(np.hypot(x, y), .045, .075))
        return mix(mix(q, 0xF1E9DA, .85 * (np.abs(e - .0150) < .0032)), 0x4C7BA8, .25 * (np.sin(x * 1500) * np.sin(y * 1500) > .2))
    c.P(d, col, (-.150, .150, -.165, .150, -.002, .060), .0016)
@prop('chores', 'Cocoa_spill', .0011)
def cocoa_spill(p):   # what goes over: runs down the mug's side (each from a node of its own at the rim, to grow down from) and a puddle round its foot
    brown_ = lumpy(0x6B3A22, 0x4A2414, .5, 60)
    for i, (az, L, w) in enumerate(((-70, .088, .0062), (-118, .060, .0050), (-28, .072, .0056), (150, .088, .0058))):
        a = math.radians(az); u = np.array([math.cos(a), math.sin(a)]); c = p.part('Run%d' % i, 150, pivot=('RunAt%d' % i, (u[0] * .0465, u[1] * .0465, .1020)))
        q = [(u[0] * .0440, u[1] * .0440, .1040), (u[0] * .0480, u[1] * .0480, .0995), (u[0] * .0482, u[1] * .0482, .1020 - L * .55), (u[0] * .0478, u[1] * .0478, .1020 - L)]
        c.line(q, w * .55, brown_, w * .8, .0020); c.ball(q[-1], (w * 1.05, w * 1.05, w * 1.5), brown_, .004)
    c = p.part('Puddle', 420); rim = lambda a: .078 + .012 * np.sin(3 * a + .4) + .008 * np.sin(5 * a + 2)
    def d(x, y, z): q = np.hypot(x, y); e = (q - rim(np.arctan2(y, x))) / .012; return smax((z - .0048 * np.sqrt(np.clip(1 - np.clip(e + 1, 0, 1) ** 2, 0, 1)) - .0002) * .7, q - rim(np.arctan2(y, x)), .002)
    c.P(d, lambda x, y, z: mix(brown_(x, y, z), 0xB98A5E, .55 * bump(np.hypot(x, y), rim(np.arctan2(y, x)) - .007, .003)), (-.102, .102, -.102, .102, -.001, .009), .0009)


# ================================================================ the firewood holder by the hearth (Christian, 2027-01-01): empty, the game lays your own pieces in it (log_rack.gd)
@prop('logholder', 'Item_logholder', .0032)
def logholder(p):   # an arched niche of dark oak on a tray, a plank back, two iron bands. Its back to the wall at y .15, the tray's floor at z .072
    c = p.part('Holder', 2600); w, h, t = .255, .70, .040; oak = grain(0x5A3A26, 0x33201A, 2, 90, .55)
    arch = lambda x, z, r: np.where(z > h, np.hypot(x, z - h) - r, np.abs(x) - r)
    c.P(lambda x, y, z: smax(smax(np.abs(arch(x, z, w - t / 2)) - t / 2, np.abs(y) - .145, .012), -z, .01) - .002 * noise(x, y, z, 9), oak, (-w - .01, w + .01, -.155, .155, 0, h + w + .02))
    seam = lambda x: np.abs(((x + .0425) / .085) % 1 - .5) * .085
    c.P(lambda x, y, z: smax(smax(arch(x, z, w - .02), np.abs(y - .130) - .014, .004), -.0425 + seam(x) + .002, .004),
        lambda x, y, z: mix(grain(0x8A6242, 0x5E3E28, 2, 110, .5)(x, y, z), 0x3A2519, .7 * (np.abs(seam(x) - .0425) < .003)), (-w, w, .11, .15, 0, h + w))
    c.box((0, -.020, 0), (w * 2 + .05, .350, .072), grain(0x5A3A26, 0x33201A, 0, 90, .55), .016)
    for z in (.20, .58): c.P(lambda x, y, z_, z=z: smax(smax(np.abs(np.abs(x) - w) - .0045, np.abs(y) - .150, .003), np.abs(z_ - z) - .012, .003), lumpy(0x3A3C40, 0x26282B, .4, 60), (-w - .01, w + .01, -.155, .155, z - .016, z + .016), .002)
    for s in (-1, 1):
        for z in (.20, .58):
            for y in (-.095, .060): c.ball((s * (w + .005), y, z), (.005, .007, .007), 0x54575C, .002)


# ================================================================ build
def child(o, name, at, parent):
    o.data.transform(Matrix.Translation(-Vector(at))); o.name = o.data.name = name; o.parent = parent
def empty(name, at=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = at; e.parent = parent; return e
def make(kind):
    t0 = time.time(); props = []
    for name, vox, fn in SETS[kind]:
        if ONLY and name not in ONLY: continue
        p = Prop(name, vox); fn(p); props.append(p)
    return t0, props
def build(kind):
    t0, props = make(kind); clays = [c for p in props for c in p.parts.values()]; his = [sculpt(c) for c in clays]; print('  sculpted %d parts, %.0f s' % (len(his), time.time() - t0), flush=True)
    low = [o['low'] for o in his]; los = bake(his, [c.tris for c in clays], RES[kind], kind.capitalize(), .006); base = next(iter(los.values())).data.materials[0]; tris = 0
    if kind in METAL: b = next(q for q in base.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); b.inputs['Metallic'].default_value, b.inputs['Roughness'].default_value = METAL[kind]
    for c, l in zip(clays, low): los[c.name].data.transform(Matrix.Translation((0, 0, l)))
    keep = []; extra = {}
    for p in props:
        root = empty(p.name); keep.append(root); nodes = {n: empty(n, at, root) for n, at in p.empty.items()}; keep += nodes.values(); made = {}
        for n, c in p.parts.items():
            o = los[c.name]; piv = p.pivot.get(n); child(o, n, piv[1] if piv else (0, 0, 0), nodes[piv[0]] if piv else made[p.under[n]] if n in p.under else root); made[n] = o; keep.append(o); tris += len(o.data.polygons)
            if n in p.mat:   # the same maps, a name the game tints by
                if p.mat[n] not in extra:
                    extra[p.mat[n]] = base.copy(); extra[p.mat[n]].name = p.mat[n] + 'Clay'
                    if p.mat[n] in TINT:
                        t = extra[p.mat[n]].node_tree; b = next(q for q in t.nodes if q.type == 'BSDF_PRINCIPLED').inputs['Base Color']; k = t.nodes.new('ShaderNodeMix'); k.data_type = 'RGBA'; k.blend_type = 'MULTIPLY'; k.inputs[0].default_value = 1; k.inputs[7].default_value = (*[q / 12.92 if q <= .04045 else ((q + .055) / 1.055) ** 2.4 for q in (TINT[p.mat[n]] >> i & 255 for i in (16, 8, 0)) for q in (q / 255,)], 1); src = b.links[0].from_socket; t.links.new(src, k.inputs[6]); t.links.new(k.outputs[2], b)
                o.data.materials[0] = extra[p.mat[n]]
        for n, fn, col, alpha, mat in p.plain:
            o = fn(); m = bpy.data.materials.new(mat or n); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Alpha'].default_value = alpha; b.inputs['Roughness'].default_value = .06; m.surface_render_method = 'BLENDED'; o.data.materials.append(m); child(o, n, (0, 0, 0), root); keep.append(o)
    only(*keep); os.makedirs(OUT, exist_ok=True); f = os.path.join(OUT, 'clay_%s.glb' % kind)
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('CLAY %s: %d props, %d triangles, %.0f s -> %s' % (kind, len(props), tris, time.time() - t0, f), flush=True)
def preview(kinds, png):
    """Every sculpt on one sheet, seen from the front and a little above, before any baking."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'; S = 420; sc.render.resolution_x = sc.render.resolution_y = S; sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (.32, .36, .42, 1); next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[1].default_value = .9
    L = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); L.data.energy = 2.6; L.data.angle = .3; L.rotation_euler = (.75, -.35, .5); bpy.context.collection.objects.link(L)
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 70
    m = bpy.data.materials.new('v'); m.use_nodes = True; a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); m.node_tree.links.new(a.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .75
    tiles = []
    for kind in kinds:
        for p in make(kind)[1]:
            t = time.time(); obs = []
            for c in p.parts.values(): o = sculpt(c); o.location.z = o['low']; o.data.materials.append(m); obs.append(o)
            bpy.context.view_layer.update(); P = np.array([o.matrix_world @ Vector(q) for o in obs for q in o.bound_box]); lo, hi = P.min(0), P.max(0); mid = (lo + hi) / 2; R = np.linalg.norm(hi - lo) / 2; back = p.name == 'Item_coat'; d = Vector((.55, 1 if back else -1, .42)).normalized(); cam.location = Vector(mid) + d * R * 4.6; cam.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); cam.data.clip_start = .001; L.rotation_euler = (-.75 if back else .75, -.35, .5)
            sc.render.filepath = png + '.t.png'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(png + '.t.png'); q = np.empty(S * S * 4, np.float32); im.pixels.foreach_get(q); tiles.append(q.reshape(S, S, 4)); bpy.data.images.remove(im)
            print('  %-18s %.0f s  x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f' % (p.name, time.time() - t, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]), flush=True)
            for o in obs: bpy.data.objects.remove(o)
    n = min(5, len(tiles)); rows = -(-len(tiles) // n); sheet = np.ones((rows * S, n * S, 4), np.float32)
    for i, q in enumerate(tiles): r, k = divmod(i, n); sheet[(rows - 1 - r) * S:(rows - r) * S, k * S:(k + 1) * S] = q
    im = bpy.data.images.new('s', n * S, rows * S); im.pixels.foreach_set(sheet.ravel()); im.filepath_raw = png; im.file_format = 'PNG'; im.save(); os.remove(png + '.t.png'); print('PREVIEW', png)


import random as random_
if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: build(k)
