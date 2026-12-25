"""
What the treat mini-games need in the inn (docs/superpowers/specs/2026-12-25-treat-minigames-design.md), for the Godot 2.0 game.

  blender.exe -b --factory-startup --python build_treats.py -- <out_dir>

<out_dir> is normally godot/assets/models. Writes treats.glb. Metres, Blender Z up (Godot +Y after export), the room at -Y.
The furniture and tools are low-poly with flat faces and a thin bevel, like the butcher's block (build_kitchen.py, whose helpers this
uses); the food is smooth. All of it is vertex coloured: materials PrepWood and PrepIron, attribute Col.

  Treat_counter    the baker's counter: 1.06 wide, 0.46 deep, its top at z .86. Origin on the floor, in the middle.
  Treat_cookieset  on the counter: a baking tray with a ball of dough, cut cookies and two brass cutters. Origin at the counter's top.
  Treat_breadset   on the counter: the kneading board with a rolling pin, a flour scoop. Origin at the counter's top.
  Treat_doughbowl  a big bowl with the dough rising in it, under a cloth.
  Treat_pieset     a clay pie dish lined with crust, and a bowl of berries.
  Treat_mill       the coffee mill.   Treat_drip  the china dripper on its glass jug.
  Treat_skillet    the skillet on a trivet, its handle to the room. Origin under the trivet.
  Treat_fork       a crate with things to toast, and the toasting fork behind it, leaning on the hearth's side (-X).
  Treat_rawloaf, Treat_loaf, Treat_rawpie   what goes into the Dutch oven, and the loaf that comes out. Origin underneath.
  Treat_pancakes, _panfish, _bread, _pie, _cheesetoast, _sausage, _mallow, _coffee   a plate of each, as carried. Each
                   helping is a child, `_p1` and on; pancakes also have `_top`, their butter and
                   syrup, and `_drip`, the syrup running down the side of two.
  Treat_eatfork    the fork a guest eats a plate with.
"""
import ast, bmesh, bpy, math, os, random, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
_src = ast.parse(open(os.path.join(HERE, 'build_kitchen.py'), encoding='utf8').read())   # its helpers only: running it would build the kitchen
exec(compile(ast.Module([n for n in _src.body if isinstance(n, (ast.Import, ast.ImportFrom, ast.FunctionDef))], []), 'build_kitchen.py', 'exec'))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene; tau = math.tau; random.seed(12); rnd = random.Random(12)
WOOD, IRON = material('PrepWood', .75), material('PrepIron', .40)
PINE, OAK, DARK, TOP = 0xA8703F, 0x8A5C3C, 0x6A422C, 0xD2A56B
STEEL, BLACK, BRASS, CHINA, CLAY = 0xB9BDC8, 0x34313A, 0xC9A05E, 0xEFE8DA, 0xB4603F


def at(o, x=0, y=0, z=0, yaw=0, pitch=0, roll=0, k=1.0):
    o.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(pitch, 4, 'Y') @ Matrix.Rotation(roll, 4, 'X') @ Matrix.Scale(k, 4)); o.data.update(); return o


def done(name, wood, iron=()):
    return join(dress(list(wood), WOOD) + dress(list(iron), IRON), name)


KIDS = []


def served(name, plate, helpings, extra=()):
    """A plate whose helpings are its children (`<name>_p1` and on), so the game can take them off one at a time."""
    o = done(name, plate)
    for n, p in [('p%d' % (i + 1), h) for i, h in enumerate(helpings)] + list(extra): c = done('%s_%s' % (name, n), p); c.parent = o; KIDS.append(c)
    return o


def turned(prof, h, seg=14, vary=.04, bevel=.0015):
    return tint(lathe('Turned', prof, seg), h, vary, bevel)


def bar(path, r, h, sides=8, n=0, square=0.0):
    return tint(sweep('Bar', spline(path, n) if n else path, r, sides, square=square), h, .03, .0004)


def soft(prof, col, seg=40, wob=0.0, sx=1.0, sy=1.0, seed=0.0, steps=5):
    """Something baked: a turned shape with a little unevenness, smooth, its colour from `col(v, up)`, up 1 on top .. -1 underneath."""
    P = []
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        P += [(r0 + (r1 - r0) * k / steps, z0 + (z1 - z0) * k / steps) for k in range(steps)]
    P.append(prof[-1]); V, F, C = [], [], []
    for i, (r, z) in enumerate(P):
        a0, b0 = P[max(0, i - 1)], P[min(len(P) - 1, i + 1)]; up = (b0[0] - a0[0]) * -1; ln = math.hypot(b0[0] - a0[0], b0[1] - a0[1]) or 1
        for k in range(seg):
            a = k / seg * tau; c, s = math.cos(a), math.sin(a); w = 1 + wob * nz(Vector((c, s, z * 12)), 1.7, seed); v = Vector((c * r * w * sx, s * r * w * sy, z)); V.append(v); C.append(col(v, up / ln))
    for i in range(len(P) - 1):
        for k in range(seg): j = (k + 1) % seg; F.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    return painted_mesh('Soft', V, F, C, [0] * len(F), [WOOD])


def crusty(pale, gold, brown, seed=0.0, amount=.55, scale=26):
    """Browned on top and on whatever sticks out, pale where it was sheltered."""
    p, g, b = rgb(pale), rgb(gold), rgb(brown)
    def f(v, up):
        t = amount + up * .32 + nz(v, scale, seed) * .75; return mixc(mixc(p, g, t * 1.7), b, (t - .62) * 1.8)
    return f


def plated(rim=0x4C7F88, r=.105):
    """A white china plate with a painted rim, 0.21 across."""
    k = r / .105
    p = turned([(0, 0), (.060 * k, 0), (.066 * k, .004), (.105 * k, .016), (.103 * k, .0185), (.068 * k, .009), (0, .0085)], CHINA, 24, .015, .0008)
    q = turned([(.0935 * k, .0158), (.0995 * k, .0182), (.0965 * k, .0186), (.0925 * k, .0170)], rim, 24, .03, .0002); return [p, q]


# ---------------------------------------------------------------- the counter
def counter():
    W, D, H = 1.06, .46, .86; P, I = [], []
    xs = [-.53, -.275, -.01, .25, .53]
    for x0, x1, c in zip(xs, xs[1:], (TOP, 0xC79458, 0xDAB077, 0xCB9A5E)): P.append(box(((x0 + x1) / 2, 0, H - .020), (x1 - x0 - .0015, D, .040), c, .04, .004))   # four planks
    for sx in (-1, 1):
        for sy in (-1, 1): P.append(box((sx * (W / 2 - .050), sy * (D / 2 - .045), (H - .04) / 2), (.064, .064, H - .04), OAK, .06, .006))
        P.append(box((sx * (W / 2 - .050), 0, .725), (.026, D - .15, .180), PINE, .05, .003)); P.append(box((sx * (W / 2 - .050), 0, .215), (.026, D - .15, .050), DARK, .05, .003))
    P.append(box((0, D / 2 - .045, .725), (W - .16, .026, .180), PINE, .05, .003)); P.append(box((0, -D / 2 + .056, .725), (W - .16, .020, .180), DARK, .05, .002))
    for sx in (-1, 0, 1):   # three drawers with brass cups
        x = sx * .296; P.append(box((x, -D / 2 + .038, .726), (.258, .022, .148), PINE, .05, .005)); P.append(box((x, -D / 2 + .0265, .726), (.206, .006, .098), 0xB98250, .04, .004))
        I.append(bar([(x - .034, -D / 2 + .024, .735), (x - .030, -D / 2 + .004, .726), (x + .030, -D / 2 + .004, .726), (x + .034, -D / 2 + .024, .735)], .0058, BRASS, 8, 14))
        for s in (-1, 1): I.append(tint(stud((x + s * .034, -D / 2 + .0225, .735), (0, -1, 0), .011, .004), BRASS, .03, .0006))
    for k in range(4): P.append(box((0, -.141 + k * .094, .248), (W - .070, .086, .018), OAK, .08, .003))   # the shelf
    # on the shelf: a sack of flour, folded over at the top, two crocks and a nest of mixing bowls
    linen = lambda v, up: mixc(rgb(0xD9CBAE), rgb(0xA99673), .30 + nz(v, 15, 3) * 1.1 + max(0, .30 - (v.z - .256) * 3) * .6)
    sack = soft([(.0, .0), (.088, .0), (.106, .030), (.104, .110), (.086, .178), (.060, .204), (.052, .216), (.074, .236), (.078, .252), (.050, .246), (.0, .238)], linen, 26, .10, 1.0, .84, 4.0, 4); P.append(at(sack, -.340, .01, .257))
    P.append(at(soft([(.0555, .0), (.0600, .007), (.0555, .014)], lambda v, up: rgb(0x9A4438), 26, .10, 1.0, .84, 4.0, 2), -.340, .01, .257 + .203))
    for x, r, h, c in ((-.130, .066, .125, 0x7E9A92), (.040, .078, .165, CLAY)):
        P.append(at(turned([(0, 0), (r * .86, 0), (r, h * .16), (r, h * .72), (r * .82, h * .92), (r * .84, h), (0, h)], c, 14, .04, .002), x, .0, .257))
        P.append(at(turned([(0, 0), (r * .90, 0), (r * .90, .010), (r * .5, .019), (0, .019)], TOP, 14, .04, .0015), x, .0, .257 + h)); P.append(at(turned([(0, 0), (.012, .0), (.016, .012), (.009, .020), (0, .020)], DARK, 10), x, .0, .275 + h))
    for k, c in enumerate((0x4C7F88, 0xE3B04B, 0xB4503E)): P.append(at(bowl(.125 - k * .018, .085, c, 20), .300, .0, .257 + k * .030))   # one in the other
    # a towel over the rail on the right side
    I.append(bar([(W / 2 + .030, -.15, .790), (W / 2 + .030, .15, .790)], .0065, BLACK)); I += [box((W / 2 + .010, y, .790), (.052, .012, .012), BLACK, .03, .002) for y in (-.14, .14)]
    for x, h in ((.0385, .235), (.0215, .165)): P.append(box((W / 2 + x, .02, .795 - h / 2), (.0065, .150, h), 0xEEE4D0, .02, .002))
    P.append(box((W / 2 + .030, .02, .799), (.0235, .150, .008), 0xEEE4D0, .02, .003))
    for z in (.590, .606, .640): P.append(box((W / 2 + .0389, .02, z), (.0068, .1506, .008), 0x4C7F88, .02, .0004))
    return done('Treat_counter', P, I)


# ---------------------------------------------------------------- on the counter
def breadset():
    P = []
    for i, c in enumerate((0xB67E48, 0xC99257, 0xB98450)): P.append(box((0, -.080 + i * .080, .011), (.280, .0792, .022), c, .04, .003))
    dust = [(math.cos(a) * .090 * rnd.uniform(.75, 1.1), math.sin(a) * .062 * rnd.uniform(.75, 1.1)) for a in [k / 20 * tau for k in range(20)]]
    P.append(plate([(x - .02, y - .02) for x, y in dust], .0215, .0228, 0xE0C8A0, .0004, .03))
    pin = turned([(0, -.150), (.011, -.150), (.0145, -.135), (.0095, -.106), (.0095, -.101), (.0225, -.098), (.0235, 0), (.0225, .098), (.0095, .101), (.0095, .106), (.0145, .135), (.011, .150), (0, .150)], 0xD9B07A, 12, .04, .001)
    P.append(at(pin, .010, .072, .0460, .10, math.pi / 2))
    return done('Treat_breadset', P)


def bowl(r, h, c, seg=20):
    return turned([(0, 0), (r * .46, 0), (r * .50, h * .06), (r * .84, h * .48), (r * .97, h * .90), (r, h * .92), (r, h), (r * .93, h), (r * .78, h * .5), (r * .42, h * .14), (0, h * .13)], c, seg, .025, .0015)


def doughbowl():
    band = turned([(.0985, .068), (.1035, .070), (.1062, .080), (.1010, .080)], 0x4C7F88, 20, .02, .0002)
    dough = soft([(.0, .134), (.040, .130), (.078, .112), (.098, .084)], lambda v, up: mixc(rgb(0xF0DCB4), rgb(0xD9BB88), .3 + nz(v, 14) * .8), 30, .05)
    V, F, C = [], [], []; n = 26   # the cloth, laid over it: it follows the dough, then hangs over the rim in folds
    for i in range(n + 1):
        for j in range(n + 1):
            x, y = (i / n - .5) * .196, (j / n - .5) * .196; r = math.hypot(x, y); a = math.atan2(y, x)
            z = .1385 - .034 * (r / .098) ** 2 if r < .098 else .1035 - (r - .098) * 1.15 - .010 * max(0, (r - .110) / .06) * (1 + math.sin(a * 9 + 1.0))
            k = 1.0 if r < .116 else .116 / r + (1 - .116 / r) * (.16 + .10 * math.sin(a * 9))
            V.append(Vector((x * k, y * k, z + .0025))); stripe = min(abs(abs(x) - .076), abs(abs(y) - .076)) < .0055; C.append(mixc(rgb(0xEFE6D3), rgb(0xD5C6AA), .3 + nz(V[-1], 20) * .8) if not stripe else rgb(0xB4473C))
    for i in range(n):
        for j in range(n): q = i * (n + 1) + j; F.append((q, q + n + 1, q + n + 2, q + 1))
    top = painted_mesh('Cloth', V, F, C, [0] * len(F), [WOOD]); m = top.modifiers.new('s', 'SOLIDIFY'); m.thickness = .0025; m.offset = 1; bpy.context.view_layer.objects.active = top; bpy.ops.object.modifier_apply(modifier='s')
    return done('Treat_doughbowl', [bowl(.108, .100, CHINA), band, dough, top])


BERRY = (0x5B2140, 0x7C2A44, 0x3C3560, 0x4A4378, 0x96324A)


def berries(n, r, z, dome=0.0, size=.0085, seed=3):
    R = random.Random(seed); out = []
    for i in range(n):
        q = math.sqrt((i + .5) / n); a = i * 2.39996; c = rgb(R.choice(BERRY)); s = size * R.uniform(.85, 1.15)
        o = soft([(0, s), (s * .72, s * .70), (s, 0), (s * .72, -s * .70)], lambda v, up, c=c: mixc(c, rgb(0xE8B4B8), max(0, up - .55) * .55), 8, 0, 1, 1, 0, 1); out.append(at(o, math.cos(a) * q * r, math.sin(a) * q * r, z + dome * (1 - q * q)))
    return out


def dish(r=.108):
    return turned([(0, 0), (r * .72, 0), (r * .98, .030), (r * 1.02, .036), (r * .98, .038), (r * .93, .034), (r * .70, .006), (0, .006)], CLAY, 28, .03, .0010)


def rim_crust(r, col, crimped):
    """A rolled edge; crimped, it goes up and down in little pinches."""
    V, F, C = [], [], []; N, S = 96, 10
    for k in range(N):
        a = k / N * tau; w = math.sin(a * 24) if crimped else nz(Vector((math.cos(a), math.sin(a), 0)), 3) * .6
        for j in range(S):
            b = j / S * tau; rr = .0098 + .0016 * w; v = Vector((math.cos(a) * (r + math.cos(b) * rr * 1.25), math.sin(a) * (r + math.cos(b) * rr * 1.25), .040 + math.sin(b) * rr * .8 + .0012 * w)); V.append(v); C.append(col(v, math.sin(b)))
    for k in range(N):
        for j in range(S): F.append((k * S + j, ((k + 1) % N) * S + j, ((k + 1) % N) * S + (j + 1) % S, k * S + (j + 1) % S))
    return painted_mesh('Rim', V, F, C, [0] * len(F), [WOOD])


def lattice(r, z, col):
    """Five strips over and under five more."""
    out = []; g = r * .345; hw = .0088
    for d in (0, 1):
        for i in range(-2, 3):
            l = math.sqrt(max(0, r * r - (i * g) ** 2)) * .99; V, F, C = [], [], []; n = 34
            for k in range(n + 1):
                x = (k / n * 2 - 1) * l; m = round(x / g); on = abs(m) <= 2; near = max(0, 1 - abs(x - m * g) / (g * .5)) if on else 0; s = (1 if (i + m) % 2 == d else -1) * near ** .7 * .0032
                dome = .010 * (1 - (x * x + (i * g) ** 2) / (r * r))
                for y, h in ((-hw, -.0012), (-hw * .8, .0024), (0, .0034), (hw * .8, .0024), (hw, -.0012)):
                    v = Vector((x, i * g + y, z + dome + s + h)); v = v if d == 0 else Vector((-v.y, v.x, v.z)); V.append(v); C.append(col(v, .4 + h * 160))
            for k in range(n):
                for j in range(4): F.append((k * 5 + j, (k + 1) * 5 + j, (k + 1) * 5 + j + 1, k * 5 + j + 1))
            out.append(painted_mesh('Strip', V, F, C, [0] * len(F), [WOOD]))
    return out


RAW = lambda v, up: mixc(rgb(0xF2DFB8), rgb(0xD8BB88), .25 - up * .25 + nz(v, 20) * .7)
BAKED = crusty(0xEBC78B, 0xCF8F45, 0x8E5228, 2.0, .42, 34)


def pie_parts(baked):
    col = BAKED if baked else RAW
    fill = soft([(0, .036), (.05, .035), (.097, .031)], lambda v, up: mixc(rgb(0x5A1830), rgb(0x8C2440), .4 + nz(v, 40) * 1.2), 30, 0, 1, 1, 0, 2)
    return [dish(), fill, rim_crust(.100, col, True)] + berries(46, .086, .034, .006, .0092) + lattice(.094, .043, col)


def star(r, k=.52, n=5):
    return [(math.sin(i / (2 * n) * tau) * (r if i % 2 == 0 else r * k), math.cos(i / (2 * n) * tau) * (r if i % 2 == 0 else r * k)) for i in range(2 * n)]


def cookieset():
    P, I = [], []; W, D = .285, .215; dough = lambda v, up: mixc(rgb(0xE9C98E), rgb(0xD8AE6C), .4 + nz(v, 40) * 1.2)
    I.append(box((0, 0, .005), (W, D, .006), STEEL, .03, .002))
    for s in (-1, 1): I.append(box((0, s * D / 2, .009), (W + .008, .008, .016), STEEL, .03, .002)); I.append(box((s * W / 2, 0, .009), (.008, D + .008, .016), STEEL, .03, .002))
    for x, y in ((-.095, .055), (-.030, .058), (-.095, -.012)): P.append(at(soft([(0, .011), (.022, .010), (.027, .005), (.026, 0)], dough, 18, 0, 1, 1, 0, 2), x, y, .008))
    for x, y, a in ((-.092, -.074, .2), (-.028, -.070, .7)): P.append(at(plate(star(.031), 0, .010, 0xE3BD7C, .002, .03), x, y, .008, a))
    P.append(at(soft([(0, .062), (.026, .058), (.046, .036), (.044, .012), (.030, 0)], dough, 22, .06, 1.05, .95, 2.0, 4), .082, .040, .008))   # the rest of the dough
    out = star(.034); I.append(at(tint(sweep('Cutter', [(x, y, .010) for x, y in out], .0045, 6, closed=True), BRASS, .03, .0004), .088, -.058, .012, .35))
    I.append(at(tint(sweep('Cutter', [(math.cos(k / 20 * tau) * .027, math.sin(k / 20 * tau) * .027, .010) for k in range(20)], .0045, 6, closed=True), BRASS, .03, .0004), .034, -.028, .012))
    return done('Treat_cookieset', P, I)


def pieset():
    shell = soft([(.099, .038), (.094, .032), (.074, .010), (0, .009)], RAW, 40, 0, 1, 1, 0, 3)
    P = [dish(), shell, rim_crust(.100, RAW, False)]; b = join([bowl(.056, .046, 0x7E9A92, 16)] + berries(34, .045, .040, .012, .0082, 8), 'b')
    for m in b.data.materials: pass
    return P, b


def mill():
    P, I = [], []; S = .125
    P.append(box((0, 0, .066), (S, S, .100), 0x9A6238, .05, .003)); P.append(box((0, 0, .009), (S + .022, S + .022, .016), DARK, .04, .004)); P.append(box((0, 0, .121), (S + .016, S + .016, .012), DARK, .04, .003))
    P.append(box((0, -S / 2 - .002, .056), (.088, .010, .054), 0xB67E48, .04, .003)); I.append(tint(stud((0, -S / 2 - .012, .056), (0, -1, 0), .0085, .010), BRASS, .03, .001))
    I.append(at(turned([(0, 0), (.026, 0), (.024, .008), (.036, .020), (.056, .044), (.059, .046), (.056, .048), (.034, .026), (0, .020)], BRASS, 20, .03, .0008), 0, 0, .127))
    for i in range(46):   # beans in the bowl
        q = math.sqrt((i + .5) / 46) * .043; a = i * 2.39996; s = .0052; c = rgb(rnd.choice((0x4A2A1C, 0x5C3522, 0x3A2018)))
        P.append(at(soft([(0, s * .7), (s * .8, s * .45), (s, 0)], lambda v, up, c=c: c, 7, 0, 1.25, .8, 0, 1), math.cos(a) * q, math.sin(a) * q, .1625 + .004 * (1 - q / .043), rnd.uniform(0, 3)))
    I.append(bar([(0, 0, .150), (0, 0, .204)], .0052, STEEL)); I.append(at(turned([(0, 0), (.010, 0), (.011, .006), (.006, .012), (0, .012)], BRASS, 10), 0, 0, .200))
    a = math.radians(-35); d = Vector((math.cos(a), math.sin(a), 0)); I.append(bar([(0, 0, .204), d * .04 + Vector((0, 0, .207)), d * .085 + Vector((0, 0, .200)), d * .100 + Vector((0, 0, .200))], .0052, STEEL, 8, 10, .8))
    I.append(bar([d * .098 + Vector((0, 0, .198)), d * .098 + Vector((0, 0, .222))], .003, STEEL)); P.append(at(turned([(0, 0), (.007, 0), (.0125, .013), (.010, .024), (0, .028)], PINE, 10), d.x * .098, d.y * .098, .210))
    return done('Treat_mill', P, I)


def drip():
    P, I = [], []; glass = [(0, .002), (.045, .002), (.052, .010), (.050, .040), (.030, .074), (.028, .082), (.031, .086), (.028, .086)]
    def tea(v, up):   # coffee showing through the glass, a paler line at its top, a long shine
        c = rgb(0x3A2018) if v.z < .034 else rgb(0xB07A48) if v.z < .037 else rgb(0x8FB0BC); a = math.atan2(v.y, v.x); return mixc(c, rgb(0xE6F2F4), max(0, 1 - abs(a + 2.2) / .22) * .7)
    jug = soft(glass[:1] + glass[1:], tea, 40, 0, 1, 1, 0, 6); jug.data.materials.clear(); I.append(jug)
    I.append(bar([(.030, 0, .076), (.062, 0, .070), (.072, 0, .045), (.052, 0, .026)], .0045, 0x8FB0BC, 8, 16))
    P.append(at(turned([(.020, 0), (.048, 0), (.050, .005), (.026, .008), (.034, .018), (.066, .066), (.068, .070), (.063, .070), (.030, .022), (.0, .018)], CHINA, 28, .015, .0008), 0, 0, .086))
    P.append(at(turned([(.0640, .066), (.0600, .074), (.0585, .073), (.030, .028), (0, .024)], 0xD9BE92, 28, .04, .0003), 0, 0, .086))
    P.append(at(soft([(0, .046), (.030, .047), (.0455, .050)], lambda v, up: mixc(rgb(0x2E1A12), rgb(0x5C3522), .5 + nz(v, 160) * 1.5), 26, 0, 1, 1, 0, 3), 0, 0, .086))
    P.append(at(bar([(-.066, 0, .058), (-.092, 0, .054), (-.092, 0, .026), (-.052, 0, .024)], .0052, CHINA, 8, 14), 0, 0, .086))
    return done('Treat_drip', P, I)


# ---------------------------------------------------------------- at the hearth
def skillet():
    I = []
    for k in range(3):   # the trivet: a ring on three feet
        a = k / 3 * tau + .5; I.append(bar([(math.cos(a) * .088, math.sin(a) * .088, .036), (math.cos(a) * .100, math.sin(a) * .100, .020), (math.cos(a) * .106, math.sin(a) * .106, .002)], .0062, BLACK, 6, 6))
    I.append(tint(sweep('Ring', [(math.cos(k / 24 * tau) * .086, math.sin(k / 24 * tau) * .086, .040) for k in range(24)], .0058, 6, closed=True), BLACK, .03, .0004)); I += [bar([(-.082, s * .028, .040), (.082, s * .028, .040)], .0045, BLACK, 6) for s in (-1, 1)]
    z = .047; I.append(at(turned([(0, 0), (.100, 0), (.108, .004), (.124, .038), (.128, .041), (.124, .044), (.116, .041), (.102, .009), (0, .008)], 0x3A3640, 28, .05, .0012), 0, 0, z))
    I.append(at(turned([(0, .0082), (.098, .0088), (.0, .0092)], 0x5A4236, 28, .10, .0002), 0, 0, z))   # seasoned in the middle
    for s in (-1, 1): I.append(box((s * .1265, 0, z + .0405), (.012, .034, .007), 0x3A3640, .04, .002, 0))
    out = [(-.015, -.118), (-.011, -.150), (-.013, -.215), (-.015, -.262), (-.008, -.276), (.008, -.276), (.015, -.262), (.013, -.215), (.011, -.150), (.015, -.118)]
    h = plate(out, z + .030, z + .040, 0x3A3640, .0025, .05); h.data.transform(Matrix.Translation((0, 0, .0))); I.append(h)
    I.append(at(turned([(.0045, 0), (.0085, 0), (.0085, .0012), (.0045, .0012)], STEEL, 12, .02, .0002), 0, -.256, z + .0398))
    P = [at(soft([(0, .012), (.012, .011), (.016, .005), (.017, 0)], lambda v, up: rgb(0xF6D477), 10, 0, 1.0, .8, 0, 1), .034, .030, z + .0085)]   # a pat of butter waiting
    return done('Treat_skillet', P, I)


def fork():
    I, P = [], []; lean = Matrix.Translation((.045, .37, 0)) @ Matrix.Rotation(math.radians(-8.3), 4, 'Y'); L = .82
    q = [bar([(0, 0, .20), (0, 0, L - .15)], .0052, 0x4A4650, 8, 12, .85)]
    for s in (-1, 1): q.append(bar([(0, 0, L - .165), (s * .010, 0, L - .145), (s * .021, 0, L - .125), (s * .021, 0, L - .06), (s * .019, 0, L)], .0040, STEEL, 8, 18))
    q.append(turned([(0, L - .172), (.0085, L - .170), (.0085, L - .150), (0, L - .148)], BRASS, 10, .03, .0006)); q.append(turned([(0, .196), (.0085, .198), (.0095, .212), (0, .214)], BRASS, 10, .03, .0006))
    w = [turned([(0, .0), (.010, .002), (.0135, .020), (.0105, .080), (.0125, .150), (.0095, .200), (0, .200)], PINE, 10, .05, .0012)]
    for o in q + w: o.data.transform(lean)
    I += q; P += w
    # beside it a crate: bread, sausages, marshmallows in a twist of paper
    cx, cy = -.005, -.112; W, D = .150, .105
    P.append(box((cx, cy, .007), (W - .012, D - .012, .010), OAK, .05, .002))
    for z in (.020, .046):
        for s in (-1, 1): P.append(box((cx, cy + s * D / 2, z), (W, .008, .021), PINE, .07, .002)); P.append(box((cx + s * W / 2, cy, z), (.008, D - .009, .021), PINE, .07, .002))
    for k in range(2): P.append(at(slice_of(crusty(0xF4E2BC, 0xEBCB92, 0xC78B4C, 3 + k, .08), .062, .070, .011), cx - .048 + k * .017, cy + .006, .016, 1.45 + k * .06, math.radians(0), math.radians(80)))
    for k in range(2): P.append(at(sausage(.20), cx + .012, cy - .022 + k * .023, .044 + k * .004, .2 - k * .15, 0, 0, .74))
    for k, (x, y, z) in enumerate(((.038, -.022, .020), (.058, -.006, .020), (.034, .012, .021), (.056, .026, .020), (.045, .002, .036), (.050, -.024, .037))): P.append(at(mallow(0.0), cx + x, cy + y, z, k * 1.1, .3 * k, .2, .62))
    return done('Treat_fork', P, I)


# ---------------------------------------------------------------- food
def slice_of(col, w, h, t):
    """A slice of tin bread lying flat: square below, a domed crown, a darker crust round it."""
    out = [(-.42, -.5), (.42, -.5), (.46, -.44), (.44, .12), (.52, .22), (.50, .38), (.34, .49), (0, .53), (-.34, .49), (-.50, .38), (-.52, .22), (-.44, .12), (-.46, -.44)]
    S = [Vector((x, y)) for x, y in out]; n = 52; ring = []
    for k in range(n): f = k / n * len(S); i = int(f); ring.append(S[i].lerp(S[(i + 1) % len(S)], f - i))
    V, F, C = [], [], []; crust = rgb(0xA0632F)
    for q, z, c in ((.0, 0, 0), (1, 0, 1), (1.0, .2, 1), (1.0, .8, 1), (.985, 1, 1), (.93, 1, 0), (.7, .99, 0), (.35, .985, 0), (.0, .985, 0)):
        for p in ring: v = Vector((p.x * w * q, p.y * h * q, z * t)); V.append(v); C.append(mixc(crust, rgb(0x7A4622), .3 + nz(v, 50) * .8) if c else col(v, .2))
    for i in range(8):
        for k in range(n): j = (k + 1) % n; F.append((i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k))
    return painted_mesh('Slice', V, F, C, [0] * len(F), [WOOD])


def sausage(done_):
    col = lambda v, up: mixc(mixc(rgb(0xC98270), rgb(0x9A4A2E), done_ * 1.25 + nz(v, 34) * .5), rgb(0x4A2218), max(0, done_ - .55) + (.9 if done_ > .5 and abs(((v.x * 38 + v.y * 14) % 1) - .5) < .09 and v.z > .004 else 0))
    V, F, C = [], [], []; n, S = 26, 14
    for i in range(n + 1):
        f = i / n * 2 - 1; r = .0135 * max(.05, 1 - abs(f) ** 7) ** .5; x = f * .052; y = .010 * f * f
        for k in range(S): a = k / S * tau; v = Vector((x, y + math.cos(a) * r, math.sin(a) * r)); V.append(v); C.append(col(v, math.sin(a)))
    for i in range(n):
        for k in range(S): F.append((i * S + k, i * S + (k + 1) % S, (i + 1) * S + (k + 1) % S, (i + 1) * S + k))
    F += [tuple(range(S)), tuple(n * S + k for k in range(S))]
    return painted_mesh('Sausage', V, F, C, [0] * len(F), [WOOD])


def mallow(done_, seed=0.0):
    white = rgb(0xFBF4EA); r, h = .0165, .030
    col = lambda v, up: mixc(mixc(white, rgb(0xD99A4C), done_ * 1.2 + nz(v, 60, seed) * 1.1 * done_), rgb(0x7A4322), (done_ - .4) * .9 + nz(v, 60, seed) * done_ - .15)
    return soft([(0, -h / 2), (r * .80, -h / 2), (r, -h * .36), (r * 1.03, 0), (r, h * .36), (r * .80, h / 2), (0, h / 2)], col, 18, .03, 1, 1, seed, 2)


def loaf(baked):
    """A long round loaf with three slashes: a skin over a fine net, so the cuts come out crisp."""
    col = crusty(0xE9C791, 0xC5803C, 0x7E4522, 1.0, .50, 24) if baked else RAW; flour, crumb = rgb(0xF6EBD6), rgb(0xF2DBA8) if baked else rgb(0xFBF0D4); A, B, H = .122, .082, .090 if baked else .078
    V, F, C = [], [], []; N, M = 132, 40
    def skin(x, y, q):
        z = H * (max(0, 1 - q ** 2.6) ** .55); c = col(Vector((x, y, z)), 1 - q * 1.1); o = x + y * .38; k = min((abs(o - e), e) for e in (-.058, 0, .058)); w = .0125 * max(0, 1 - (y / .058) ** 2) * (1 if baked else .6)
        f = nz(Vector((x, y, z)), 26, 7); c = mixc(c, flour, max(0, min(1, (f - .02) * 5)) * (.62 if baked else .5) * (1 - q ** 4))
        if w > .001 and q < .85:
            d = k[0] / w; lip = max(0, 1 - abs(d - 1.2) / .5)
            if d < 1: z -= .0060 * (1 - d * d) * min(1, w / .006); c = mixc(crumb, rgb(0xDDB676), nz(Vector((x, y, z)), 120) + .25)
            z += (.0022 if baked else .0008) * lip * min(1, w / .006) * (1.3 if o > k[1] else .5); c = mixc(c, rgb(0x6E3A1C), lip * .5 * baked * (d >= 1))
        return z, c
    for i in range(M + 1):
        q = (i / M) ** .85
        for j in range(N): t = j / N * tau; x, y = math.cos(t) * A * q, math.sin(t) * B * q; z, c = skin(x, y, q); V.append(Vector((x, y, max(z, .012)))); C.append(c)
    for q, z in ((.97, .004), (.90, .0), (0, .0)):
        for j in range(N): t = j / N * tau; V.append(Vector((math.cos(t) * A * q, math.sin(t) * B * q, z))); C.append(col(V[-1], -.6))
    for i in range(M + 3):
        for j in range(N): F.append((i * N + j, i * N + (j + 1) % N, (i + 1) * N + (j + 1) % N, (i + 1) * N + j))
    return painted_mesh('Loaf', V, F, C, [0] * len(F), [WOOD])


def pancakes():
    P = plated(); z = .009; N = []; T = []; R = []
    for k in range(3):
        f = crusty(0xF0CE8E, 0xCF8C42, 0x9A5A2A, k * 4.0, .30, 30); col = lambda v, up, f=f: mixc(f(v, .5), rgb(0xF3D9A0), 1.0 if math.hypot(v.x, v.y) > .0605 else 0) if up > .2 or math.hypot(v.x, v.y) < .0605 else rgb(0xF1D59B)
        N.append([at(soft([(0, 0), (.060, 0), (.0665, .0035), (.0660, .0085), (.060, .0110), (.030, .0113), (0, .0113)], col, 34, .05, 1, 1, k * 3.0, 4), (.004, -.005, .002)[k], (-.002, .003, -.003)[k], z + k * .0112, k * 1.3)])
    z += 3 * .0112; T.append(at(box((0, 0, .005), (.020, .018, .010), 0xF6D477, .02, .002), .004, -.002, z, .4))
    syrup = rgb(0x8A431A); n = 40; ring = [(math.cos(a) * (.034 + .010 * math.sin(a * 3 + 1) + .006 * math.sin(a * 5)), math.sin(a) * (.034 + .010 * math.sin(a * 3 + 1))) for a in [k / n * tau for k in range(n)]]
    T.append(at(painted_mesh('Syrup', [Vector((0, 0, .0016))] + [Vector((x * .8, y * .8, .0016)) for x, y in ring] + [Vector((x, y, .0001)) for x, y in ring], [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)] + [(1 + k, 1 + n + k, 1 + n + (k + 1) % n, 1 + (k + 1) % n) for k in range(n)], [syrup] * (2 * n + 1), [0] * (2 * n), [WOOD]), 0, 0, z))
    for a in (.5, 2.7, 4.4):   # it runs down the side
        d = Vector((math.cos(a), math.sin(a), 0)); R.append(bar([d * .040 + Vector((0, 0, z + .0004)), d * .062 + Vector((0, 0, z - .0012)), d * .0680 + Vector((0, 0, z - .010)), d * .0685 + Vector((0, 0, z - .021))], .0025, 0x8A431A, 8, 12))
    return served('Treat_pancakes', P, N, [('top', T), ('drip', R)])


def panfish():
    P = plated(0xB4603F); N = []
    for s, yaw, x, y, z in ((1, .5, -.004, .020, .0095), (2, .42, .004, -.020, .0105)):
        f = crusty(0xF2D0A0, 0xD0893F, 0x8E4C22, s * 5.0, .58, 40); V, F, C = [], [], []; n, m = 40, 12
        for i in range(n + 1):
            u = i / n * 2 - 1; w = (.0245 * (1 - max(0, -u) ** 3 * .75) * (1 - max(0, u) ** 2.2 * .55)) * min(1, (1 - abs(u)) * 7) ** .5
            for j in range(m + 1):
                t = j / m * 2 - 1; fl = ((u * 5.5 + abs(t) * 1.4) % 1.0); h = .0135 * (1 - abs(t) ** 3) * (1 - abs(u) ** 5) - (.0016 if fl < .14 else 0); v = Vector((u * .068, t * w, max(0, h))); V.append(v); C.append(mixc(f(v, .35 + (fl - .5) * .5), rgb(0xF7E3C2), .75 if fl < .14 else 0))
        for i in range(n):
            for j in range(m): q = i * (m + 1) + j; F.append((q, q + m + 1, q + m + 2, q + 1))
        N.append([at(painted_mesh('Fillet', V, F, C, [0] * len(F), [WOOD]), x, y, z, yaw)])
    for k in range(2):   # lemon, and dill over it
        P.append(at(turned([(0, 0), (.0175, 0), (.0180, .002), (.0175, .004), (0, .004)], 0xF0C93C, 18, .02, .0003), .058 - k * .012, -.040 + k * .016, .0115 + k * .0042, 0, .12)); P.append(at(turned([(0, .0041), (.0145, .0041), (.0145, .0046), (0, .0046)], 0xF9E9A0, 18, .05, .0001), .058 - k * .012, -.040 + k * .016, .0115 + k * .0042, 0, .12))
    for k in range(9): a = k * 2.4; N[0].append(bar([(-.012 + math.cos(a) * .004 + k * .003, .014 - k * .003, .0245), (-.012 + math.cos(a) * .016 + k * .003, .014 - k * .003 + math.sin(a) * .010, .0258)], .0012, 0x5F8A4A, 5))
    return served('Treat_panfish', P, N)


def breadboard():
    P = [plate([(math.cos(a) * .135, math.sin(a) * .088) for a in [k / 28 * tau for k in range(28)]], 0, .014, 0xB67E48, .003, .02)]
    N = []; L = [at(loaf(True), .034, .006, .013, .0, 0, 0, .72)]
    for k in range(3): N.append([at(slice_of(lambda v, up: mixc(rgb(0xF6E6C4), rgb(0xE2C48E), .3 + nz(v, 90) * 1.1), .068, .058, .010), -.062 - k * .020, -.002 - k * .006, .0165 + k * .0060, .15 + k * .12, math.radians(-14))])
    return served('Treat_bread', P, N + [L])   # the slices, then the loaf they came off


def pie_cut():
    """The baked pie in four quarters, berries showing where it is cut."""
    whole = join(pie_parts(True)[1:], 'whole'); N = []; Z = (.008, .0125, .014, .036, .043)
    for k in range(4):
        a0 = k * tau / 4 + .4; sides = ((a0, 1), (a0 + tau / 4, -1)); o = whole.copy(); o.data = whole.data.copy(); SC.collection.objects.link(o); V, F, C = [], [], []; n = 10
        bm = bmesh.new(); bm.from_mesh(o.data)
        for a, s in sides: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(math.sin(a) * s, -math.cos(a) * s, 0), clear_outer=True)
        bm.to_mesh(o.data); bm.free()
        for a, s in sides:   # the cut: a pale bottom crust, the filling, the lattice's crust
            b0 = len(V); d = Vector((math.cos(a), math.sin(a), 0))
            for i in range(n + 1):
                for j, z in enumerate(Z): v = d * (i / n * (.078 if j == 0 else .082 if j < 3 else .098)) + Vector((0, 0, z + (.008 * (1 - (i / n) ** 2) if j == 4 else 0))); V.append(v); C.append(rgb(0xE2BB7E) if j < 2 or i == n else rgb(0xCF8F45) if j == 4 else mixc(rgb(0x5A1830), rgb(0xA23048), .5 + nz(v, 90) * 1.4))
            for i in range(n):
                for j in range(4): q = (b0 + i * 5 + j, b0 + (i + 1) * 5 + j, b0 + (i + 1) * 5 + j + 1, b0 + i * 5 + j + 1); F.append(q if s > 0 else q[::-1])
        N.append([o, painted_mesh('Cut', V, F, C, [0] * len(F), [WOOD])])
    bpy.data.objects.remove(whole); return served('Treat_pie', [dish()], N)


def eating_fork():
    """The guests' fork for what comes on a plate: held at the origin, the tines away along -Y, as long as their spoon."""
    I = [bar([(0, .004, 0), (0, -.040, .002), (0, -.095, 0), (0, -.118, .002)], .0040, STEEL, 8, 12), bar([(-.0085, -.124, .002), (.0085, -.124, .002)], .0032, STEEL, 8)]
    return done('Treat_eatfork', [], I + [bar([(x, -.123, .002), (x, -.140, .0035), (x, -.162, .001)], .0017, STEEL, 6, 7) for x in (-.0085, 0, .0085)])


def cheesetoast():
    P = plated(); N = []
    for k in range(2):
        cheese = lambda v, up, k=k: mixc(rgb(0xF6B93E), rgb(0xC9792A), nz(v, 60, 5 + k) * 1.8 - .1); s = slice_of(lambda v, up: rgb(0xE8C78E), .086, .080, .012); n = 44
        ring = [(math.cos(a), math.sin(a)) for a in [i / n * tau for i in range(n)]]; sq = [(x / max(abs(x), abs(y)) * .5 * (abs(x) ** 4 + abs(y) ** 4) ** -.25 * max(abs(x), abs(y)), y / max(abs(x), abs(y)) * .5 * (abs(x) ** 4 + abs(y) ** 4) ** -.25 * max(abs(x), abs(y))) for x, y in ring]
        V, C, F = [], [], []
        for q, z in ((1.02, .0118), (1.0, .0142), (.9, .0156), (.5, .0160 ), (0, .0160)):
            for i, (x, y) in enumerate(sq): v = Vector((x * .082 * q * (1 + .035 * math.sin(i * .9)), y * .074 * q * (1 + .035 * math.sin(i * .9)) - .001, z + nz(Vector((x * q, y * q, 0)), 5) * .0010 * (q < 1))); V.append(v); C.append(cheese(v, 1))
        for r in range(4):
            for i in range(n): j = (i + 1) % n; F.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
        N.append([at(join([s, painted_mesh('Cheese', V, F, C, [0] * len(F), [WOOD])], 't'), -.030 + k * .058, .012 - k * .022, .0100 + k * .0045, .30 - k * .62, math.radians(-10) * k)])
    return served('Treat_cheesetoast', P, N)


def sausages():
    P = plated(0xB4603F); N = [[at(sausage(.75), .0, -.018 + k * .036, .0225, .35 - k * .12, 0, 0, 1.12)] for k in range(2)]
    P.append(at(soft([(0, .0045), (.010, .0040), (.017, .0015), (.018, 0)], lambda v, up: rgb(0xD9A02C), 16, .18, 1, 1, 0, 2), .056, .030, .0135)); return served('Treat_sausage', P, N)


def mallows():
    P = plated(); N = []
    for k in range(2):
        y = -.022 + k * .044; N.append([at(mallow(.72, k * 9.0), -.012 + k * .012, y, .0285, .15 - k * .3, math.pi / 2, 0, 1.18)]); d = .15 - k * .3
        N[-1].append(bar([(-.060 + k * .012, y - d * .05, .0285), (.112 + k * .012, y + d * .118, .0300)], .0026, PINE, 7))
    return served('Treat_mallow', P, N)


def coffee():
    P = [plate([(math.cos(a) * .135, math.sin(a) * .085) for a in [k / 28 * tau for k in range(28)]], 0, .010, OAK, .0025, .02)]; N = []
    for s, c in ((-1, 0x4C7F88), (1, 0xB4603F)):
        m = [turned([(0, 0), (.030, 0), (.036, .010), (.037, .050), (.0385, .064), (.0355, .064), (.034, .054), (0, .054)], c, 18, .03, .0012), turned([(0, .0548), (.0338, .0548), (.0338, .0556), (0, .0556)], 0x4A2718, 18, .06, .0001), turned([(.0250, .0557), (.0330, .0557), (.0330, .0561), (.0250, .0561)], 0xB98248, 18, .06, .0001),
             bar([(s * .034, 0, .050), (s * .058, 0, .048), (s * .058, 0, .022), (s * .034, 0, .018)], .0052, c, 8, 16)]
        N.append([at(o, s * .056, 0, .010) for o in m])
    return served('Treat_coffee', P, N)


# ---------------------------------------------------------------- build, export
ALL = [counter(), breadset(), cookieset(), doughbowl(), mill(), drip(), skillet(), fork()]
P, b = pieset(); at(b, .030, .172, 0); ALL.append(done('Treat_pieset', P + [b]))
ALL += [done('Treat_rawloaf', [loaf(False)]), done('Treat_loaf', [loaf(True)]), done('Treat_rawpie', pie_parts(False)), pie_cut(), eating_fork(),
        pancakes(), panfish(), breadboard(), cheesetoast(), sausages(), mallows(), coffee()]
ALL += KIDS
for o in ALL:   # one slot for each material, not one for every part
    names = [m.name for m in o.data.materials]; keep = list(dict.fromkeys(names)); idx = [keep.index(names[p.material_index]) for p in o.data.polygons]
    o.data.materials.clear()
    for n in keep: o.data.materials.append(bpy.data.materials[n])
    for p, i in zip(o.data.polygons, idx): p.material_index = i
    print('%-20s %6d tris  %s' % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 3) for v in o.dimensions]))
bpy.ops.object.select_all(action='DESELECT')
for o in ALL: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'treats.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_vertex_color='ACTIVE', export_cameras=False, export_lights=False)
print('TREATS_OK')
