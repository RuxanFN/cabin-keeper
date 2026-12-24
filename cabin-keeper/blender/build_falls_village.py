"""
The river's share of the fishing village in clay (Christian, 2026-12-22): the two bridges, the wild rivers' rocks, and what stands past the river: the ice
house, the fish stall, the net rack. The village itself is build_village.py's. build_road.py says where each stands (PropAt_v<kind>, PropAt_wrock<n>);
mountain_road.gd plants V_<kind> there.
    blender -b --factory-startup --python blender/build_falls_village.py -- [--out dir] [--preview prefix [--only a,b] [--views 0,1]]
Writes clay_village.glb: V_<kind> (an empty: V_<kind>Clay, V_<kind>Glow, Smoke marks), all on one baked map.
"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
from clay_rock import boulders, carve, h3, rocky, SNOWC
KIND = {}
def kind(name, S, tris, vox=.0044, smoke=None):
    def reg(f): KIND[name] = (S, tris, vox, smoke, f); return f
    return reg
WARM, EMB = 0xFFC56B, 0xFF7A30
LOGS = {'log': (0x8A6240, 0x5C3D26, 0xD3A873), 'honey': (0xB0854F, 0x7C5832, 0xE2BC84), 'stain': (0x6B4B38, 0x432D21, 0xC79A6B), 'falu': (0x9C3428, 0x6B211A, 0xD8A77A)}
oak, pale, iron, char = grain(0x7E5638, 0x523622, 0, 30, .5), grain(0xB4875A, 0x80582F, 0, 30, .5), wood(0x34373A, 0x1E2022, 9, .5), 0x2A2624
def tim(ax, h=0x7E5638, d=0x523622): return grain(h, d, ax, 30, .5)
def stone(x, y, z): return mix(mix(paint(len(x), 0x8D8C90), 0x5E5F68, .8 * ss(noise(x, y, z, 5), -.1, .8)), 0xAAA59C, .5 * ss(noise(x + 3, y, z, 3), .2, .9)) * stone_tone_(x, y, z)[:, None]
def snow(c, x, y, z, rx, ry, rz): c.P(lambda X, Y, Z: ell(X, Y, Z, (x, y, z), (rx, ry, rz)) - .12 * rz * noise(X, Y, Z, 2.2 / max(rx, ry)), SNOWC, (x - rx * 1.1, x + rx * 1.1, y - ry * 1.1, y + ry * 1.1, z - rz * 1.1, z + rz * 1.2), .05)
def rsnow(c, z, a, b, h):   # a quilt of snow on a roof board, its edges drooping in waves
    c.P(lambda X, Y, Z: smax(smax(np.abs(Z - z - .02 * noise(X, Y, Z * 0, 3)) - h * .75, np.abs(X) - a - .03 * np.sin(Y * 6), h * .8), np.abs(Y) - b - .03 * np.sin(X * 6.5), h * .8), SNOWC, (-a - .1, a + .1, -b - .1, b + .1, z - h, z + h * 1.2), .02)
def cap_(c, x, y, z, r): c.ball((x, y, z), (r, r, r * .55), SNOWC, .02)
def post(c, x, y, z0, z1, r, col=None, cap=True): c.rod((x, y, z0), (x, y, z1), r, col or tim(2)); cap and cap_(c, x, y, z1 + r * .7, r * 1.15)
def plank(c, x, y, z, a, b, h, col=None, r=.018): c.box((x, y, z), (a, b, h), col or tim(0 if a > b else 1), r)
def fish(c, x, y, z, L, col=0x8FA3A8, up=False, az=0):   # a plump fish, nose along +x (or hanging by its tail)
    with c.at((x, y, z), ay=90 if up else 0, az=az): c.ball((0, 0, 0), (L * .5, L * .13, L * .2), lambda X, Y, Z: mix(paint(len(X), col), 0xE8E6D8, ss(-Z, 0, L * .12)), .02); c.slab([(-L * .42, 0), (-L * .68, L * .17), (-L * .60, 0), (-L * .68, -L * .17)], L * .07, col, r=.01, k=.02); c.ball((L * .33, -L * .1, L * .05), L * .035, char); c.ball((L * .33, L * .1, L * .05), L * .035, char)
def lamp(c, g, x, y, z, s=1.0): c.cyl((x, y, z - .13 * s), .095 * s, .03 * s, iron); c.lathe([(0, 0), (.13 * s, 0), (.03 * s, .10 * s), (0, .10 * s)], iron, (x, y, z + .10 * s), .008); [c.rod((x + .075 * s * math.cos(a), y + .075 * s * math.sin(a), z - .11 * s), (x + .075 * s * math.cos(a), y + .075 * s * math.sin(a), z + .11 * s), .012 * s, iron) for a in (.8, 2.4, 3.9, 5.5)]; cap_(c, x, y, z + .20 * s, .09 * s); g.cyl((x, y, z - .10 * s), .062 * s, .19 * s, WARM)
def barrel(c, x, y, z, r, h, col=None, lid=True):
    c.lathe([(0, 0), (r * .84, 0), (r, h * .5), (r * .84, h), (0, h)], col or tim(2), (x, y, z), .015, ribs=14, rib=.012); [c.torus((x, y, z + h * t), r * q, .018, iron) for t, q in ((.16, .92), (.84, .92))]; lid and snow(c, x, y, z + h + .02, r * .88, r * .88, .10)
def crate(c, x, y, z, a, b, h, az=0, fill=None):
    with c.at((x, y, z), az=az):
        for t in (0, 1, 2): [plank(c, 0, s * b / 2, h * (.04 + t * .33), a, .035, h * .27, tim(0, 0xB4875A, 0x80582F)) for s in (-1, 1)]; [plank(c, s * a / 2, 0, h * (.04 + t * .33), .035, b, h * .27, tim(1, 0xA97C50, 0x80582F)) for s in (-1, 1)]
        c.box((0, 0, 0), (a * .96, b * .96, h * .55), 0x4A3524, .01); fill and fill(c, a, b, h * .6)
def logpile(c, x0, x1, y, z, rows, r=.085, L=.5, axis='y', snowy_=True):   # split logs, their ends showing
    for k in range(rows):
        t = x0 + (k % 2) * r
        while t < x1 - (k % 2) * r * .5:
            q = r * (.86 + .2 * h_(t, k)); p, e = ((t, y - L / 2, z + r + k * r * 1.72), (t, y + L / 2, z + r + k * r * 1.72)) if axis == 'y' else ((y - L / 2, t, z + r + k * r * 1.72), (y + L / 2, t, z + r + k * r * 1.72)); ax = 1 if axis == 'y' else 0; m = y
            c.rod(p, e, q, lambda X, Y, Z, ax=ax, m=m: mix(tim(ax, 0x86603F, 0x54391F)(X, Y, Z), 0xDDB685, ss(np.abs((X, Y)[ax] - m), L / 2 - .01, L / 2 + .03)), k=.012); t += r * 2.02
    if snowy_: (snow(c, (x0 + x1) / 2, y, z + rows * r * 1.75 + .03, (x1 - x0) / 2 + .05, L * .52, .12) if axis == 'y' else snow(c, y, (x0 + x1) / 2, z + rows * r * 1.75 + .03, L * .52, (x1 - x0) / 2 + .05, .12))
def reeds(c, seed=0):   # a clump on z 0: bent blades, cattails among them
    for k in range(17):
        a, q = k * 2.4 + seed, .05 + .19 * math.sqrt(h3(k, seed, 1, 2)); h = .75 + .55 * h3(k, seed, 2, 2); lean = .10 + .26 * h3(k, seed, 3, 2); x, y, X, Y = math.cos(a) * q, math.sin(a) * q, math.cos(a), math.sin(a); col = grain((0xC9A868, 0xB8924F, 0xD6BC82)[k % 3], 0x8F6E3C, 2, 60, .4)
        if k % 4 == 0: c.line([(x, y, -.12), (x + X * lean * .3, y + Y * lean * .3, h * .7), (x + X * lean * .55, y + Y * lean * .55, h * 1.25)], .015, col, .012); t = (x + X * lean * .52, y + Y * lean * .52); c.rod((*t, h * 1.13), (t[0] + X * .02, t[1] + Y * .02, h * 1.13 + .17), .036, lambda x, y, z: mix(paint(len(x), 0x6E4528), 0x8A5A36, .5 * ss(noise(x, y, z, 30), 0, 1)))
        else: c.line([(x, y, -.12), (x + X * lean * .35, y + Y * lean * .35, h * .62), (x + X * lean, y + Y * lean, h * (1.0 if k % 3 else .80))], .020, col, .007)
def h_(a, b): v = math.sin(a * 91.7 + b * 37.3) * 43758.5; return v - math.floor(v)

# ---------------------------------------------------------------- the bridges
def arch(x, L, h): return h * np.cos(np.clip(x / L, -1, 1) * pi / 2)
def footbridge(c, L, w, h, z0, lamps=None, g=None):   # along x, its ends on the banks at z0
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - z0 - arch(x, L, h) - .02) - .05, np.abs(y) - w / 2 - .06 - .03 * np.sin(np.floor(x / .27) * 2.7)), np.abs(x) - L) + .022 * (np.abs((x / .27) % 1 - .5) > .45), lambda x, y, z: mix(tim(1, 0x9A7048, 0x6A482C)(x, y, z), 0x5E4029, .4 * (np.sin(np.floor(x / .27) * 5.1) > .3)), (-L, L, -w / 2 - .12, w / 2 + .12, z0 - .1, z0 + h + .1), .01)
    for s in (-1, 1):
        y = s * w / 2; q = np.linspace(-L, L, 9); c.line([(x, y, z0 - .14 + arch(x, L, h)) for x in q], .12, oak, n=3); c.line([(x, y, z0 + .92 + arch(x, L, h)) for x in q], .065, pale, n=3); c.line([(x, y, z0 + .50 + arch(x, L, h)) for x in q], .042, pale, n=3)
        for i, x in enumerate(q): post(c, x, y, z0 - .3 + arch(x, L, h), z0 + 1.05 + arch(x, L, h), .085)
        for i in range(8): x = (q[i] + q[i + 1]) / 2; snow(c, x, y, z0 + 1.0 + arch(x, L, h), (q[1] - q[0]) * .38, .075, .055)
        if lamps: [lamp(c, g, x, y, z0 + 1.32 + arch(x, L, h), 1.2) for x in ((-L, L) if s > 0 else ())]
def sills(c, L, w, z0):   # what it rests on: two fat logs across each end, their ends showing (Christian, 2026-12-23, of the stone blocks here: "weird stone thing i just dont like")
    for s in (-1, 1):
        for x, z, r in ((L - .16, z0 - .20, .17), (L - .52, z0 - .19, .16), (L - .34, z0 - .48, .18)): c.rod((s * x, -w / 2 - .34, z), (s * x, w / 2 + .34, z), r, lambda X, Y, Z: mix(tim(1, 0x6F4C33, 0x4A3120)(X, Y, Z), 0xD0A878, ss(np.abs(Y), w / 2 + .30, w / 2 + .36)), k=.03)
@kind('bridge', 5.0, 5200, vox=.0046)
def _(c, g):
    footbridge(c, 3.7, 2.1, .55, .28, True, g); sills(c, 3.7, 2.1, .28)
@kind('fallsbridge', 8.5, 8000, vox=.0046)
def _(c, g):   # over the pool, behind the water: long, braced from the rock, wet planks with ice under them
    footbridge(c, 8.0, 1.7, 1.15, .62, True, g)
    for x in (-4.6, 0, 4.6): z = .62 + float(arch(x, 8, 1.15)); [c.rod((x, s * .75, -1.0), (x, s * .75, z - .1), .15, tim(2)) for s in (-1, 1)]; c.rod((x, -.8, z - .45), (x, .8, z - .45), .09, oak); c.rod((x, -.75, .1), (x, .75, z - .5), .06, oak)
    for k in range(26): x = -7.2 + k * .57; z = .62 + float(arch(x, 8, 1.15)); c.rod((x, -.86, z - .12), (x, -.86, z - .30 - .5 * h_(k, 7)), .045, 0xD6EAF6, .012, k=.03)
    sills(c, 8.0, 1.7, .62)

for _i, _r in enumerate((.55, .8, 1.15)):   # rocks for the wild rivers' banks: mountain_road.gd scatters them
    KIND['rock%d' % (_i + 1)] = (_r * 3.2, 700, .010, None, lambda c, g, r=_r, i=_i: boulders(c, [(0, 0, r * .15, r), (r * 1.05, r * .3, 0, r * .5)], 20 + i, .60, .05))

# ---------------------------------------------------------------- new life
@kind('reeds', 1.7, 1500)
def _(c, g):   # a clump of last summer's reeds and cattails at the water's edge, snow round its foot
    reeds(c); snow(c, .02, .03, .02, .34, .28, .12)
@kind('netrack', 3.4, 3000)
def _(c, g):   # nets hung to dry, floats along them
    for x in (-1.5, 0, 1.5): post(c, x, 0, -.3, 1.75, .07)
    c.rod((-1.65, 0, 1.62), (1.65, 0, 1.62), .05, pale); zt = lambda x: 1.56 - .10 * np.abs(np.sin(x * 2.09))
    for k in range(16): x = -1.5 + .2 * k; c.line([(x, -.08, 1.6), (x + .10, -.16, 1.0), (x, -.14, .30)], .017, 0x5E8C86, n=3); c.line([(x, -.08, 1.6), (x - .10, -.16, 1.0), (x, -.14, .30)], .017, 0x5E8C86, n=3)
    for z in (1.32, 1.0, .66, .32): c.line([(-1.5, -.13, z), (-.75, -.15, z - .06), (0, -.13, z), (.75, -.15, z - .06), (1.5, -.13, z)], .02, 0x4E7A75, n=3)
    [c.ball((-1.5 + .3 * k, -.15, .26), (.085, .075, .075), (0xE0762C, 0xE0A83E)[k % 2]) for k in range(11)]; [snow(c, x, 0, 0, .4, .4, .13) for x in (-1.5, 0, 1.5)]; crate(c, .75, .55, -.03, .7, .5, .36, 14, lambda c, a, b, h: [c.ball((-.2 + .13 * i, .08 * (-1) ** i, h), (.09, .08, .08), (0xE0762C, 0xE0A83E, 0xC0392B)[i % 3]) for i in range(4)])
@kind('fishstall', 3.6, 4600)
def _(c, g):   # the catch, laid out on ice under a striped awning
    for x in (-1.3, 1.3): post(c, x, -.55, -.2, 2.0, .06, None, False); post(c, x, .65, -.2, 2.35, .06, None, False)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.35, .42), (1.35, .40, .44), .03) + .016 * (np.abs((x / .24) % 1 - .5) > .44), tim(2, 0x4F7B8C, 0x34545F), (-1.4, 1.4, -.8, .1, -.05, .88), .01); c.text('FRESH FISH', (0, -.77, .52), .20, 0xF3EAD6, .016)
    with c.at((0, -.42, .90), ax=14): c.box((0, 0, 0), (2.55, .78, .10), 0xDDEBF3, .03, sag=.02); [fish(c, -1.05 + .30 * k, -.16 + .34 * (k % 2), .14, .42, (0x9DB0B4, 0xD98B6A, 0x8A9A8E, 0xC7A94F)[k % 4], False, 70 + 8 * (k % 3)) for k in range(8)]
    with c.at((0, .02, 2.27), ax=16): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (1.55, .95, .04), .02) + 0 * x, stripes(0xEFE8DA, 0xC0392B, .5, 0), (-1.55, 1.55, -.95, .95, -.05, .05), .01); [c.ball((-1.36 + .31 * k, -.95, -.05), (.155, .035, .13), (0xC0392B, 0xEFE8DA)[k % 2]) for k in range(10)]; snow(c, .1, .25, .06, 1.35, .62, .13)
    c.box((.85, .3, 1.0), (.1, .1, .1), iron, .02); c.rod((.0, .1, 2.2), (.0, .1, 1.75), .015, iron); lamp(c, g, 0, .1, 1.60, 1.2); barrel(c, 1.75, .15, -.05, .28, .68); crate(c, -1.75, -.1, -.04, .55, .45, .36, -8, lambda c, a, b, h: [fish(c, -.12 + .12 * i, 0, h, .34, 0x9DB0B4, False, 80) for i in range(3)])
@kind('lantern', 1.7, 900)
def _(c, g): post(c, 0, .05, -.2, 1.62, .078); c.rod((0, .05, 1.52), (0, -.32, 1.52), .035, tim(1)); c.rod((0, .02, 1.25), (0, -.18, 1.50), .025, tim(1)); lamp(c, g, 0, -.30, 1.27, 1.15); snow(c, 0, 0, 0, .33, .28, .14)
@kind('bench', 1.9, 1100)
def _(c, g): [c.cyl((x, .05, -.1), .14, .48, tim(2)) for x in (-.5, .5)]; c.rod((-.75, 0, .42), (.75, 0, .42), .13, pale); c.rod((-.75, .24, .80), (.75, .24, .80), .085, pale); [c.rod((x, .12, .4), (x, .26, .95), .05, tim(2)) for x in (-.55, .55)]; snow(c, .15, .0, .54, .5, .13, .07); snow(c, -.1, .25, .89, .55, .08, .05)
@kind('icehouse', 4.0, 4200)
def _(c, g):   # lake ice cut in blocks, under a turf-and-snow roof
    f = lambda x, y, z: rbox(x, y, z, (0, .2, .75), (1.5, 1.35, .95), .08) + carve(x, y, z, (.5, .5, .34), .05, .07, 5); c.P(f, stone, (-1.65, 1.65, -1.3, 1.7, -.25, 1.78), .03); c.box((0, -1.16, .02), (.9, .10, 1.45), 0x4F7358, .025); [c.box((-.05, -1.22, z), (.7, .03, .07), iron, .01) for z in (.35, 1.1)]; c.ball((.3, -1.23, .75), .035, 0xD8A544)
    c.P(lambda x, y, z: smax(z - 2.55 + np.abs(x) * .55 + .03 * noise(x, y, z, 5), np.maximum(np.abs(y - .2) - 1.55, 1.6 - z + .1 * np.abs(x)), .12), SNOWC, (-1.9, 1.9, -1.45, 1.9, 1.45, 2.65), .05); c.box((0, -1.2, 1.55), (3.1, .12, .14), oak, .03); c.text('ICE', (0, -1.28, 1.95), .30, 0x3D6A92, .02)
    for x, y, z, a in ((1.05, -1.75, 0, 8), (1.55, -1.7, 0, -12), (1.28, -1.72, .36, 20), (-1.35, -1.7, 0, 15)):
        with c.at((x, y, z), az=a): c.box((0, 0, -.02), (.46, .40, .37), lambda X, Y, Z: mix(paint(len(X), 0xBFE0F0), 0x8FC4E0, .7 * ss(noise(X, Y, Z, 6), 0, .8)), .05)
    c.rod((-1.0, -1.35, .1), (-1.1, -1.24, 1.3), .03, pale)
KEEP = ['reeds', 'bridge', 'fallsbridge', 'icehouse', 'fishstall', 'netrack', 'bench', 'lantern', 'rock1', 'rock2', 'rock3']   # the rest of the village is build_village.py's
if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); want = (opt('--only') or '').split(',') if opt('--only') else KEEP; prev = opt('--preview'); his, tr, info, glows = [], [], {}, {}
    for n in want:
        S, tris, vox, smoke, f = KIND[n]; c, g = Big('V_' + n, S, vox * (1.35 if prev else 1), tris), Big('G_' + n, S, .0044, 500); f(c, g); o = sculpt(c); low = o['low'] * S; cull(o, lambda q, nn: (nn[:, 2] < -.8) & (q[:, 2] * S + low < .02)); his.append(o); tr.append(tris); info[n] = (S, low); print('%-12s %7d faces %.0fs' % (n, len(o.data.polygons), time.time() - t0), flush=True)
        if g.parts:
            q = sculpt(g); only(q); m = q.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, 350 / len(q.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); glows[n] = (q, q['low'] * S)
    if prev:
        obs, gl, x, V = [], [], 0, {}
        for i, (n, o) in enumerate(zip(want, his)):
            S, low = info[n]; w = o.dimensions.x * S; x += w / 2 + .6; o.scale = (S,) * 3; o.location = (x, 0, low); obs.append(o)
            if n in glows: q, gz = glows[n]; q.scale = (S,) * 3; q.location = (x, 0, gz); q.data.color_attributes['Col'].data.foreach_set('color', [1, .75, .4, 1] * len(q.data.vertices)); gl.append(q)
            x += w / 2 + .6
        N = int(opt('--n', '2'))
        for k in range(N): X = x * (k + .5) / N; d = x / N; V[str(k)] = ((X + d * .12, -d * .82 - 2, 1.7 + d * .16), (X, 0, 1.0 + d * .05))
        preview(obs, gl, prev, V); sys.exit()
    los = bake(his, [t * 3 // 2 for t in tr], 4096, 'Village'); print('baked %.0fs' % (time.time() - t0), flush=True); outs = []
    gm = glowmat('WindowGlow', WARM, 2.2)
    for n in want:
        S, low = info[n]; e = bpy.data.objects.new('V_' + n, None); bpy.context.collection.objects.link(e); o = los['V_' + n]; o.data = o.data.copy(); o.data.transform(Matrix.Translation((0, 0, low)) @ Matrix.Scale(S, 4)); o.location = (0, 0, 0); o.name = o.data.name = 'V_%sClay' % n; o.parent = e; outs += [e, o]
        if n in glows: q, gz = glows[n]; q.data.transform(Matrix.Translation((0, 0, gz)) @ Matrix.Scale(S, 4)); q.data.color_attributes.remove(q.data.color_attributes['Col']); q.data.materials.clear(); q.data.materials.append(gm); q.name = q.data.name = 'V_%sGlow' % n; q.parent = e; outs.append(q)
        if KIND[n][3]: m = bpy.data.objects.new('Smoke', None); bpy.context.collection.objects.link(m); m.location = KIND[n][3]; m.parent = e; outs.append(m)
    only(*outs); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_village.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('VILLAGE_OK %d kinds %.0fs' % (len(want), time.time() - t0))
