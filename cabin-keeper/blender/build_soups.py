"""
What is in the bowl, one for every dish (Christian, 2026-12-27: "new soup models for all different types of soup"). The bowl and the spoon stay
build_clay_soup.py's: a dish only takes the place of its SoupTop and SoupBits (Hands.fill_soup), on the same disc, so it sloshes the same.

  blender.exe -b --factory-startup --python build_soups.py [-- --out <dir>] [--preview <png>] [--only soup,stew]

Writes soups.glb (default godot/assets/models): Soup_<dish>, its surface, and its child Bits_<dish>, what floats in it: one mesh of loose pieces that
touch nowhere, 24 at most (liquid.gdshader). A dish's optional ingredient is never in it: the bowl looks the same for a guest who can't eat that.
Dishes are Recipes.RECIPES' keys, and their colours are its `color`.
"""
import bpy, math, os, random, sys
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
MODELS = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
OUT = A[A.index('--out') + 1] if '--out' in A else MODELS
SOUP_Z, SOUP_R = .058, .0885                    # build_clay_soup.py's
SPOON = Vector((0, -.0075)), Vector((.04, .011))   # where the spoon stands in it (liquids.gd SPOON; its z is -y here)
MOST = 24


# ---------------------------------------------------------------- the surface
def cells(x, y, size, seed, keep):   # scattered dots: how far to the nearest one, and its own number 0 to 1
    u, v = x / size, y / size; i, j = np.floor(u), np.floor(v); best = np.full(x.shape, 9.0); who = np.zeros(x.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            p, q = i + a, j + b; h = [np.modf(np.abs(np.sin(p * k1 + q * k2 + seed) * 43758.5453))[0] for k1, k2 in ((127.1, 311.7), (269.5, 183.3), (419.2, 371.9))]
            d = np.where(h[2] < keep, np.hypot(u - p - .2 - .6 * h[0], v - q - .2 - .6 * h[1]), 9.0); m = d < best; best = np.where(m, d, best); who = np.where(m, h[2] / keep, who)
    return best * size, who
def swirl(x, y, f=95, arms=3): q, t = np.hypot(x, y), np.arctan2(y, x); return np.sin(arms * t + q * f + .8 * noise(x, y, x * 0, 40))
def spiral(x, y, pitch, r0, r1):   # m from a line run round from the middle out
    q, t = np.hypot(x, y), np.arctan2(y, x); d = np.abs((q / pitch - t / tau + .15 * np.sin(3 * t)) % 1 - .5) * pitch
    return d + np.maximum(r0 - q, 0) + np.maximum(q - r1, 0)
def top(base, dark, light, h=None, more=None, clear=False):
    """A dish's surface: `h(x, y)` lifts it (m), `more(k, x, y)` paints on. clear: a thin broth, with eyes of fat on it."""
    def eyes(x, y): d, w = cells(x, y, .017, 3, .55); return d - (.0022 + .0040 * w)
    def d(x, y, z):
        q = np.hypot(x, y); up = .0009 * swirl(x, y) * ss(q, .01, .05) + .0022 * ss(q, .078, SOUP_R)
        if clear: up = up + .0008 * ss(-eyes(x, y), 0, .002)
        if h: up = up + h(x, y) * ss(SOUP_R - q, .002, .012)
        return smax(q - SOUP_R, np.abs(z + .004 - up / 2) - .004 - up / 2, .001)
    def col(x, y, z):
        q = np.hypot(x, y); s = swirl(x, y); k = mix(mix(paint(len(x), base), dark, .55 * ss(s, -.1, 1)), light, .45 * ss(-s, .2, 1))
        if clear: e = eyes(x, y); k = mix(mix(k, light, .75 * ss(-e, -.0003, .0006)), base, .55 * ss(-e, .0009, .0018))
        if more: k = more(k, x, y)
        return mix(k, dark, .45 * ss(q, .076, SOUP_R))
    return lambda c: c.P(d, col, (-SOUP_R, SOUP_R, -SOUP_R, SOUP_R, -.008, .006), .001)
def flecks(colour, size, r, keep, seed=1, amt=.85):
    return lambda k, x, y: mix(k, colour, amt * ss(r - cells(x, y, size, seed, keep)[0], -.0002, .0004))


# ---------------------------------------------------------------- what floats: each drawn round (0, 0) with the soup at z 0
def ball(r, colour, z=.0008): return max(np.atleast_1d(r)), lambda c: c.ball((0, 0, z), r, colour)
def cube(s, colour, r=.0035): return s * .68, lambda c: c.box((0, 0, -.0055), (s, s * .9, s * .78), colour, r)
def carrot(r=.0125):
    def col(u, v, w):
        q = np.hypot(u, v); n = np.arctan2(v, u) * 7
        return mix(mix(paint(len(u), 0xE07B28), 0xF2A24A, ss(r * .76 - q, 0, .002)), 0xE07B28, .6 * ss(r * .36 - q, 0, .001) + .3 * ss(np.sin(n), .5, 1) * ss(q, r * .3, r * .5))
    return r + .001, lambda c: c.lathe([(0, -.0006), (r, -.0006), (r, .0042), (0, .0046)], col, r=.0014)
def potato(s=.0155): return cube(s, lumpy(0xF0DC9C, 0xD8B468, .4, 260))
def pea(): return ball(.0050, lumpy(0x7FA03C, 0x4F7A34, .4, 300))
def bean(): return .0095, lambda c: c.line([(-.008, -.002, .0006), (-.002, .0008, .0010), (.004, .001, .0010), (.008, -.001, .0006)], .0027, lumpy(0x6E9A38, 0x43702C, .4, 220))
def turnip(s=.0170):   # its violet skin still on one side
    return cube(s, lambda x, y, z: mix(mix(paint(len(x), 0xF4E8D4), 0xDCC49C, .4 * ss(noise(x, y, z, 260), 0, 1)), 0x9A4A78, .9 * ss(x + .12 * y, s * .30, s * .40)), .0042)
def grain_(rx, ry, rz, light, dark): return rx, lambda c: c.ball((0, 0, .0009), (rx, ry, rz), lambda x, y, z: mix(paint(len(x), light), dark, .75 * bump(y, 0, ry * .17) * ss(rx * .8 - np.abs(x), 0, .001) + .25 * ss(x, 0, rx)))
def barley(): return grain_(.0054, .0033, .0027, 0xEBD6A4, 0x9C7840)
def oat(): return grain_(.0060, .0045, .0017, 0xF6E9C6, 0xBE9A5E)
def seed(): return grain_(.0062, .0034, .0021, 0x9DB25A, 0x5E7A34)
def corn(): return .0054, lambda c: c.ball((0, 0, .0010), (.0054, .0043, .0037), lambda x, y, z: mix(mix(paint(len(x), 0xF6C52E), 0xE39A1C, .5 * ss(noise(x, y, z, 300), 0, 1)), 0xFFF0B4, .9 * ss(-x, .0026, .0048)))
def cob(r=.0165):   # a round cut off the cob
    def col(x, y, z):
        q, t = np.hypot(x, y), np.arctan2(y, x); k = mix(paint(len(x), 0xF6C52E), 0xD98E1A, .8 * ss(np.cos(14 * t), .72, .98) * ss(q, .0085, .0100))
        k = mix(k, 0xF3E3B2, ss(.0088 - q, -.0004, .0004)); return mix(k, 0xD2B47A, .8 * ss(.0040 - q, -.0004, .0006) + .5 * bump(q, .0088, .0006))
    return r + .002, lambda c: c.lathe([(0, -.0045), (r - .002, -.0045), (r, -.0025), (r, .0030), (r - .002, .0048), (.0088, .0044), (0, .0036)], col, r=.0008, ribs=14, rib=.0011)
def chive(): return .0046, lambda c: c.torus((0, 0, .0010), .0034, .0013, lumpy(0x5E9440, 0x3C6C2C, .4, 400))
def leaf(l=.0125, w=.0045, colour=0x5C7436, vein=0x9AAA62):   # a bay leaf
    P = [(l * math.cos(a), w * math.sin(a) * (1 - .25 * math.cos(a))) for a in np.linspace(0, tau, 20, endpoint=False)]
    return l, lambda c: c.flat(P, .0016, lambda x, y, z: mix(paint(len(x), colour), vein, .8 * bump(y, 0, .0006) + .35 * ss(np.sin((np.abs(y) - x) * 1900), .5, 1)), (0, 0, .0004), .0007)
def parsley(colour=0x4F8A34, dark=0x2F5E24):
    def f(c):
        c.rod((-.0060, 0, .0008), (.0010, 0, .0012), .0011, colour); c.ball((.0014, 0, .0012), (.0034, .0040, .0012), colour, k=.001)
        for a in (-75, 0, 75):
            x, y = .0032 * math.cos(math.radians(a)), .0032 * math.sin(math.radians(a))
            for b in (-35, 0, 35): t = math.radians(a + b); c.ball((x + .0024 * math.cos(t), y + .0024 * math.sin(t), .0013), (.0019, .0019, .0011), lumpy(colour, dark, .5, 500), k=.001)
    return .0072, f
def sprig(colour, dark, r=.0012, l=.0080):   # dill or thyme
    def f(c):
        c.line([(-l, 0, .0008), (0, .0012, .0014), (l, 0, .0008)], .0011, dark)
        for i in range(5):
            x = -l * .55 + i * l * .37
            for s in (-1, 1): c.rod((x, .0006, .0012), (x + .0026, s * .0040, .0010), .0010, colour, r)
    return l + .001, f
def berry(colour, dark, r=.0056):   # with the little star it hung by
    return r, lambda c: c.ball((0, 0, .0010), r, lambda x, y, z: mix(mix(paint(len(x), colour), dark, .4 * ss(noise(x, y, z, 260), 0, 1)), dark, .9 * ss(.0020 + .0006 * np.cos(5 * np.arctan2(y, x)) - np.hypot(x, y), -.0003, .0003) * (z > 0)))
def comb():   # a corner of honeycomb
    def col(x, y, z):
        u, v = x / .0052, y / .0052; best = np.full(x.shape, 9.0); nxt = best.copy()
        for i in range(-4, 5):
            for j in range(-4, 5): e = np.hypot(u - i - .5 * (j % 2), v - j * .866); nxt = np.where(e < best, best, np.minimum(nxt, e)); best = np.minimum(best, e)
        return mix(mix(paint(len(x), 0xE08C18), 0xF6B840, .6 * ss(z, -.002, .006)), 0xFBE09A, .95 * ss(.17 - (nxt - best), -.03, .03) * (z > .002))
    return .0135, lambda c: c.box((0, 0, -.0045), (.0200, .0175, .0100), col, .0022)
def fish(s=.0190):   # white flakes, silver skin along one side
    def col(x, y, z):
        k = mix(paint(len(x), 0xFBF3E6), 0xDDC4A4, .75 * ss(np.sin((x + 22 * y * y) * 1500), .55, 1)); return mix(k, 0x7892A2, .95 * ss(y, s * .10, s * .15))
    return s * .64, lambda c: c.box((0, 0, -.0050), (s, s * .76, .0110), col, .0034)
def lemon(r=.0140):
    def col(x, y, z):
        q, t = np.hypot(x, y), np.arctan2(y, x); k = mix(paint(len(x), 0xF6DC62), 0xFFF3B0, .8 * ss(np.cos(8 * t), .80, .95) + .8 * ss(.0018 - q, 0, .001)); return mix(mix(k, 0xFFF8DC, ss(q, r * .78, r * .82)), 0xEBB81E, ss(q, r * .90, r * .94))
    return r + .001, lambda c: c.lathe([(0, -.0002), (r - .0008, -.0002), (r - .0008, .0022), (0, .0022)], col, r=.0008)
def pepper(): return ball(.0026, 0x3A2A22, .0010)
def mushroom(s=1.0):   # a slice, cut down through cap and stem
    P = np.array([(-.0032, -.0098), (.0032, -.0098), (.0030, -.0010), (.0098, -.0016), (.0112, .0014), (.0094, .0066), (.0048, .0098), (0, .0106), (-.0048, .0098), (-.0094, .0066), (-.0112, .0014), (-.0098, -.0016), (-.0030, -.0010)]) * s
    def col(x, y, z):
        e = poly2(x, y, P); k = mix(paint(len(x), 0xF3E6CE), 0xD9C09A, .4 * ss(noise(x, y, z, 260), 0, 1)); k = mix(k, 0x7A5236, .95 * ss(e, -.0032 * s, -.0020 * s) * (y > .0002))
        return mix(k, 0x8A6446, .9 * ss(.0011 * s - np.abs(y - .0012 * s - 22 * x * x), -.0003, .0003) * (np.abs(x) > .0026 * s) * (np.abs(x) < .0094 * s))
    return .0118 * s, lambda c: c.flat(P * .94, .0028, col, (0, 0, -.0004), .0008)
def crouton(s=.0125): return cube(s, lambda x, y, z: mix(mix(paint(len(x), 0xE6B466), 0xA8682C, .7 * ss(np.maximum(np.abs(x), np.abs(y)), s * .30, s * .47)), 0xF6DC9E, .6 * ss(noise(x, y, z, 420), .1, .8)), .0024)
def curl(r=.0062):   # a shaving of carrot
    return r + .003, lambda c: c.line([((r - .0011 * i * .5) * math.cos(i * .85), (r - .0011 * i * .5) * math.sin(i * .85), .0010 + .0004 * i) for i in range(8)], .0019, lumpy(0xF08A2C, 0xC85A14, .5, 240))
def toast():   # a round of toast with cheese melted over it
    P = [(.0245 * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)), .0190 * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))) for a in np.linspace(0, tau, 28, endpoint=False)]
    edge = lambda x, y: np.hypot(x / .0245, y / .0190)
    def crust(x, y, z): return mix(mix(paint(len(x), 0xE9BE78), 0x8E5222, ss(edge(x, y), .80, .96)), 0xC08844, .5 * ss(noise(x, y, z, 420), .1, 1))
    def cheese(x, y, z):
        q = np.hypot(x / .0215, y / .0162); a = np.arctan2(y, x); return smax((q - 1 - .10 * np.sin(5 * a + .6) - .07 * np.sin(9 * a)) * .017, np.abs(z - .0070 - .0007 * noise(x, y, z * 0, 330)) - .0017, .0024)
    def gold(x, y, z): return mix(mix(paint(len(x), 0xFBCB58), 0xFFE9A6, .6 * ss(noise(x, y, z, 210), .1, .9)), 0xB8621E, .85 * ss(.0021 - cells(x, y, .0085, 5, .6)[0], -.0006, .0010))
    def f(c): c.flat(P, .0100, crust, (0, 0, -.0035), .0014); c.P(cheese, gold, (-.027, .027, -.021, .021, .003, .011), .001)
    return .0262, f
def onion(r=.0115, turn=150):   # part of a slice, two of its rings still together, soft and golden
    def f(c):
        for q, w in ((r, .0015), (r - .0026, .0013)): c.line([(q * math.cos(math.radians(a)) - r * .6, q * math.sin(math.radians(a)), .0008) for a in np.linspace(-turn / 2, turn / 2, 6)], w, lumpy(0xF2D290 if q == r else 0xD9A24C, 0xB87428, .5, 220), .0009)
    return r * .95 + .0015, f


# ---------------------------------------------------------------- the dishes: a surface, and [how many, what]
HONEY = lambda x, y: spiral(x, y, .021, .010, .062)
CREAM = lambda x, y: spiral(x, y, .024, .008, .060)
def drizzle(line, w, colour, edge): return lambda k, x, y: mix(mix(k, edge, .6 * ss(w * 1.35 - line(x, y), -.0004, .0010)), colour, .92 * ss(w - line(x, y), -.0004, .0008))
def both(*fs):
    def f(k, x, y):
        for g in fs: k = g(k, x, y)
        return k
    return f
HERBS = flecks(0x4F7A34, .012, .0010, .4)
DISHES = {
    'soup': (top(0xC9792E, 0x9E4F18, 0xF0A648, more=HERBS, clear=True), [(4, carrot()), (4, potato()), (3, bean()), (6, pea()), (4, parsley())]),
    'stew': (top(0x7A4A2A, 0x4C2814, 0xA06A3C, h=lambda x, y: .0012 * noise(x, y, x * 0, 130), more=flecks(0x2E1A10, .010, .0008, .5)),
             [(6, turnip()), (2, leaf()), (4, parsley(0x5A8A3A, 0x34602A)), (11, barley())]),
    'porridge': (top(0xE8D6A8, 0xCDB27C, 0xF8ECCC, h=lambda x, y: .0011 * noise(x, y, x * 0, 330) + .0014 * ss(.0034 - HONEY(x, y), 0, .003),
                     more=both(flecks(0xC4A468, .008, .0014, .7, amt=.5), drizzle(HONEY, .0032, 0xE09420, 0xC9801C))),
                 [(1, comb()), (5, berry(0x4A5C9C, 0x26305E)), (4, berry(0xB8323A, 0x6E1620, .0050)), (12, oat())]),
    'chowder': (top(0xEFD27A, 0xDDB04C, 0xFBECB6, h=lambda x, y: .0006 * noise(x, y, x * 0, 200), more=flecks(0xC8562A, .013, .0008, .45)),
                [(1, cob()), (4, potato(.0145)), (12, corn()), (6, chive())]),
    'fishstew': (top(0xD8B48A, 0xB98A58, 0xF0D8B0, more=both(lambda k, x, y: mix(k, 0xE07A2C, .7 * ss(-(cells(x, y, .020, 8, .6)[0] - .0020 - .0036 * cells(x, y, .020, 8, .6)[1]), -.0003, .0008)), HERBS)),
                 [(1, lemon()), (5, fish()), (4, potato(.0145)), (5, sprig(0x5E9A3C, 0x3F7030)), (6, pepper())]),
    'mushsoup': (top(0xB9A284, 0x94795A, 0xD2BE9E, h=lambda x, y: .0009 * ss(.0034 - CREAM(x, y), 0, .003), more=both(flecks(0x6A5038, .007, .0008, .6), drizzle(CREAM, .0028, 0xFAF2E2, 0xD8C8AA))),
                 [(6, mushroom()), (3, mushroom(.72)), (4, crouton()), (6, sprig(0x6C8C4A, 0x6A5638, .0014, .0062))]),
    'carrotsoup': (top(0xE8741E, 0xC4540E, 0xF69A44, h=lambda x, y: .0010 * ss(.0030 - HONEY(x, y), 0, .003), more=drizzle(HONEY, .0024, 0xFFC860, 0xF09A2E)),
                   [(3, carrot(.0110)), (4, curl()), (4, parsley(0x6AA03C, 0x3F7028)), (9, seed())]),
    'onionsoup': (top(0xA65A16, 0x6A300A, 0xE89A38, more=flecks(0x3E5A28, .013, .0009, .35), clear=True), [(1, toast()), (5, onion()), (4, onion(.0088, 190)), (6, sprig(0x5E7E3C, 0x5A4228, .0014, .0062))]),
}
def scatter(name, kinds):   # big ones first, each clear of the wall, the spoon and every other, so none melts into its neighbour
    rnd = random.Random(name); put = []; assert sum(n for n, _ in kinds) <= MOST, name
    for r, draw in sorted((k for n, k in kinds for _ in range(n)), key=lambda k: -k[0]):
        for _ in range(9000):
            a, q = rnd.uniform(0, tau), math.sqrt(rnd.random()) * (.0835 - r); p = Vector((q * math.cos(a), q * math.sin(a)))
            s = SPOON[1] - SPOON[0]; on = SPOON[0] + s * max(0, min(1, (p - SPOON[0]).dot(s) / s.dot(s)))
            if (p - on).length > r * .8 + .006 and all((p - o).length > r + g + .0022 for o, g, *_ in put): break
        else: raise SystemExit(f'{name}: no room for all of it')
        put.append((p, r, draw, rnd.uniform(0, 360), rnd.uniform(-9, 9) if r < .02 else 3, rnd.uniform(-9, 9) if r < .02 else -2))
    def f(c):
        for p, _, draw, az, ax, ay in put:
            with c.at((p.x, p.y, 0), ax=ax, ay=ay, az=az): draw(c)
    return f
def loose(o):   # how many pieces a mesh is really in
    up = list(range(len(o.data.vertices)))
    def end(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for e in o.data.edges: a, b = map(end, e.vertices); up[a] = b
    return len({end(i) for i in up})


bpy.ops.wm.read_factory_settings(use_empty=True)
only_ = A[A.index('--only') + 1].split(',') if '--only' in A else list(DISHES)
def made(todo, res, name, rough):   # as build_clay_soup.py's
    his = []
    for nm, f, vox, n in todo: c = Clay(nm, vox, n); f(c); his.append(sculpt(c)); print('sculpted', nm, len(his[-1].data.polygons), 'in', loose(his[-1]), flush=True)
    for o in his:
        want = sum(n for n, _ in DISHES[o.name[5:]][1]) if o.name.startswith('Bits') else 1
        if loose(o) != want: raise SystemExit(f'{o.name}: {want} pieces came out as {loose(o)}')
    low = {o.name: o['low'] for o in his}; los = bake(his, [t[3] for t in todo], res, name, .0025)
    for nm, o in los.items():
        for v in o.data.vertices: v.co.z += low[nm]   # sculpt() stands a prop on the ground: back to its own origin
        o.name = o.data.name = nm; next(n for n in o.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Roughness'].default_value = rough
    return los
tops = made([(f'Soup_{k}', DISHES[k][0], .0008, 1800) for k in only_], 1024, 'Soups', .38)
bits = made([(f'Bits_{k}', scatter(k, DISHES[k][1]), .0007, 4000) for k in only_], 1024, 'SoupBits', .6)
for k in only_:
    t, b = tops[f'Soup_{k}'], bits[f'Bits_{k}']; b.parent = t; b.location = (0, 0, .001)
    print(k, len(t.data.polygons), '+', len(b.data.polygons), 'triangles,', loose(b), 'pieces', [round(v, 4) for v in t.dimensions], flush=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'soups.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('SOUPS OK')
if '--preview' in A:   # each in the real bowl
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, 'clay_soup.glb')); ware = [o for o in bpy.data.objects if o.name in ('BowlBody', 'Spoon')]
    cols = min(4, len(only_)); bpy.context.view_layer.update()
    for i, k in enumerate(only_):
        at = Vector((i % cols * .25, -(i // cols) * .25, 0)); tops[f'Soup_{k}'].location = at + Vector((0, 0, SOUP_Z))
        for w in ware: o = w.copy(); o.parent = None; o.matrix_world = w.matrix_world.copy(); o.location += at; bpy.context.collection.objects.link(o)
    for o in list(bpy.data.objects):
        if o.name in ('Item_bowl', 'Item_spoon', 'BowlBody', 'Spoon', 'SoupTop', 'SoupBits', 'SpoonClay', 'Spoonful'): o.hide_render = True
    rows = -(-len(only_) // cols); mid = Vector(((cols - 1) * .125, -(rows - 1) * .125, .03)); sc = bpy.context.scene
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.55, .6, .68, 1)
    l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'AREA')); l.data.energy = 14; l.data.size = .5; l.location = mid + Vector((-.6, -.5, .9)); sc.collection.objects.link(l); l.rotation_euler = (mid - l.location).to_track_quat('-Z', 'Y').to_euler()
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); cam.data.type = 'ORTHO'; cam.data.ortho_scale = cols * .25; cam.data.clip_start = .01; sc.collection.objects.link(cam); cam.location = mid + Vector((0, -.55, .95)); cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 480 * cols, 430 * rows; sc.render.filepath = os.path.abspath(A[A.index('--preview') + 1]); bpy.ops.render.render(write_still=True)
