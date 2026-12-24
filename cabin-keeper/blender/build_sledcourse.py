"""
The sled run's land and everything along it, for the Godot 2.0 game (godot/scripts/sled_run.gd), life size, where it stands on the High Pass mountain by the road.

  blender.exe -b --factory-startup --python build_sledcourse.py -- [<out_dir>]
or in a running Blender (it keeps to a scene of its own, "SledRun"): exec(open(path).read(), {'__file__': path, '__name__': 'mcp'})

Writes <out_dir>/sledcourse.glb and sledcourse.json (the line, heights, lamps, lights, trees). Down the run: the start hut, a
split-rail fence, log walls and chevrons in the bends, a jump, a carved bear, the covered bridge, the snow people, a jump, the ice
tunnel, a jump into the hollow log with its owl, strings of bulbs, the finish arch, straw bales and a camp fire.
sled_course.py is the line and the lie of the land, sled_kit.py the shapes, sled_details.py
the little things. Local frames: x right of the way down, y down it, z up.
"""
import bpy, bmesh, importlib, json, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, noise
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sled_course, sled_kit, sled_details
for m in (sled_course, sled_kit, sled_details): importlib.reload(m)
from sled_course import *
from sled_kit import *
from sled_details import *
ARGS = sys.argv[sys.argv.index('--') + 1:] if bpy.app.background and '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
C = Course(); LIGHTS, LAMPS, WALLMAP = [], [], []
SC = bpy.data.scenes.get('SledRun') or bpy.data.scenes.new('SledRun'); sled_kit.SC = SC
for o in list(SC.objects):
    me = o.data; bpy.data.objects.remove(o)
    if isinstance(me, bpy.types.Mesh) and me.users == 0: bpy.data.meshes.remove(me)
if bpy.context.window: bpy.context.window.scene = SC
PI = math.pi
WALLS = [(19.5, 28.0, -1, 3), (40.0, 50.5, 1, 3), (69.0, 89.5, -1, 6), (115.0, 122.0, 1, 2)]   # from, to, side, chevrons


BELLS = [15, 27, 35.4, 47, 61, 75, 88, 97.6, 108, 129.6]   # over the ice, some in the air past a jump's lip


def frame(l, off=0.0, turn=0.0, tilt=False, y=None, land=False):
    """Where a piece stands: `l` m down, `off` m right, turned `turn`; `tilt` lays it along the slope, `land` sets it on the hillside."""
    x, h, z = C.at(l, off); dx, dz = C.dir(l); h = max(float(height([x], [z])[0]), float(ground(x, z))) if land else h if y is None else y; f, r, u = Vector((dx, -dz, 0)), Vector((-dz, -dx, 0)), Vector((0, 0, 1))
    if tilt: f = (f + u * ((C.at(l + 3)[1] - C.at(l - 3)[1]) / 6)).normalized(); u = r.cross(f)
    return Matrix.Translation((x, -z, h)) @ Matrix((r, f, u)).transposed().to_4x4() @ Matrix.Rotation(turn, 4, 'Z')


def light(M, p, col, energy, reach): q = M @ Vector(p); LIGHTS.append([round(q.x, 2), round(q.z, 2), round(-q.y, 2), col, energy, reach])


# ---------------------------------------------------------------- the land
_w = np.random.RandomState(5); WAVES = [(_w.uniform(0, 6.28), _w.uniform(0, 6.28), .09 * 1.55 ** (i / 2)) for i in range(9)]
def lump(x, z): return sum(np.sin((x * math.cos(a) + z * math.sin(a)) * f * 2 + p) / (1 + i * .35) for i, (a, p, f) in enumerate(WAVES)) / 4


def height(x, z, more=False):
    """The hillside beside the run: a real hill's shape, wide and uneven, with the run lying in it."""
    x, z = np.ravel(np.asarray(x, float)), np.ravel(np.asarray(z, float)); l, off = C.near(x, z); d = np.abs(off); soft = np.empty(len(x))
    for a in range(0, len(x), 4000):
        q = np.hypot(x[a:a + 4000, None] - C.xy[None, :, 0], z[a:a + 4000, None] - C.xy[None, :, 1]); w = np.exp(-(q - q.min(1)[:, None]) / 3.0); soft[a:a + 4000] = (w * C.h[None]).sum(1) / w.sum(1)
    g = ground(x, z); crest = np.interp(l, C.l, C.h) + np.where(off < 0, np.interp(l, C.l, C.bl), np.interp(l, C.l, C.br))
    n = lump(x, z); far = smooth(HALF + .3, HALF + 4.5, d); live = smooth(8, 18, l) * (1 - smooth(C.end - 6, C.end + 6, l))
    base = crest * (1 - far) + (soft + (.55 + .75 * n) * live) * far; wide = 3.2 + (1.55 + .35 * n) * np.maximum(soft - g, 0) + 2.5 * live; t = (d - HALF - .3) / wide
    y = (g - .22) + (base - g + .22) * (1 - smooth(0, 1, t)) + .28 * lump(x * 2.7 + 9, z * 2.7) * far * (1 - smooth(.6, 1, t)) * live
    return (y, t, d) if more else y


def land():
    st = .75; xs, zs = np.arange(-132, 12, st), np.arange(328, 480, st); X, Y = np.meshgrid(xs, zs); y, t, d = (q.reshape(X.shape) for q in height(X, Y, True)); W = len(xs)
    y = y - .9 * (d < 3.75)   # tucked under the lane's own strip
    keep = (t < 1.06) & (d > 3.0); vs = [(a, -b, c) for a, b, c in zip(X.ravel(), Y.ravel(), y.ravel())]
    fs = [(i * W + j, (i + 1) * W + j, (i + 1) * W + j + 1, i * W + j + 1) for i in range(len(zs) - 1) for j in range(W - 1) if keep[i:i + 2, j:j + 2].any()]
    # the lane's own strip, its rows square to the run so the jumps' lips are crisp; its outer edge dives into the hillside
    cols = [-4.9, -4.3, -3.6, -3.1, -2.6, -2.1, -1.6, -1.1, -.6, -.2, .2, .6, 1.1, 1.6, 2.1, 2.6, 3.1, 3.6, 4.3, 4.9]; k = len(vs); n = len(cols); pts = [(*C.at(l, c), c) for l in C.l for c in cols]
    P = np.array(pts); hy = height(P[:, 0], P[:, 2])
    for (x, h, z, c), q in zip(pts, hy): a = abs(c); vs.append((x, -z, h if a <= HALF else h * .35 + q * .65 + .02 if a < 3.2 else q + (.03 if a < 4.5 else -.45)))
    fs += [(k + i * n + j, k + (i + 1) * n + j, k + (i + 1) * n + j + 1, k + i * n + j + 1) for i in range(C.n - 1) for j in range(n - 1)]
    me = bpy.data.meshes.new('SledRunSnow'); me.from_pydata(vs, [], fs); me.materials.append(SNOW); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.normal_update()
    for f in bm.faces:
        f.smooth = True
        if f.normal.z < 0: f.normal_flip()
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('SledRunSnow', me); SC.collection.objects.link(o); OBJ.append(o)


# ---------------------------------------------------------------- the places
def hut():
    b = B(); w, d0, d1, H = 3.05, -4.6, 3.4, 2.25
    for i in range(8):   # log walls, crossing at the corners
        z = .14 + i * .28
        for s in (1, -1): b.log((s * w, d0 - .3, z), (s * w, d1 + (.25 if i % 2 else .1), z), .15, i + s)
        b.log((-w - .32, d0, z + .14), (w + .32, d0, z + .14), .15, i)
    for i in range(3): r = w - .75 * i - .2; b.log((-r - .3, d0, H + .28 + i * .42), (r + .3, d0, H + .28 + i * .42), .15, i)
    for s in (1, -1): b.log((s * w, d1 + .15, -.6), (s * w, d1 + .15, H + .1), .19, 2 + s); b.box((s * 2.5, d1 + .15, H - .22), (.16, .14, 1.0), PLANK[1], (0, s * .85, 0))
    b.log((-w - .55, d1 + .15, H + .22), (w + .55, d1 + .15, H + .22), .19, 1); b.log((0, d0 - .8, H + 1.92), (0, d1 + 1.1, H + 1.92), .15, 2)
    pitch = math.atan2(1.72, w + .6); L = math.hypot(1.72, w + .6)
    for s in (1, -1):   # the roof, board by board, its eaves uneven
        for i in range(24): q = R.uniform(-.05, .08); b.box((s * (w + .6 + q) / 2, d0 - .75 + i * .40, H + 1.98 - (1.72 + q * .5) / 2), (L + q, .385, .055), PLANK[(i * 2 + (s > 0)) % 3], (0, s * pitch, 0))
    b.box((0, d1 + .42, H + .82), (2.35, .07, .58), PLANK[2], bev=.02); b.box((0, d1 + .47, H + .82), (2.17, .04, .42), RED[0]); b.text('START', (0, d1 + .50, H + .81), .40, CREAM, (PI / 2, 0, PI))
    b.box((0, d1 + .36, H + .82), (2.1, .05, .40), PLANK[0]); b.text('HOLD ON TIGHT', (0, d1 + .325, H + .81), .20, CREAM)   # what you read from the sled
    for s in (1, -1):
        b.garland((s * w, d1 + .42, H + .30), (0, d1 + .42, H + .30), .16); b.bulbs((s * (w + .5), d1 + .75, H + .20), (0, d1 + .98, H + 1.80), -.02, .3, k0=s); b.bulbs((s * (w - .3), d0 + .2, H + .05), (s * (w - .3), d1, H + .05), .12, .55, .035, colours=BULBS[:1])
    b.box((-2.45, -3.0, .46), (.52, 2.2, .07), PLANK[1])   # a bench with a blanket and two cups; skis and a spare sled against the wall
    for y in (-3.9, -2.1): b.log((-2.45, y, -.1), (-2.45, y, .43), .15, 1)
    b.box((-2.45, -3.5, .53), (.56, .55, .06), CLOTH[3], bev=.025); b.box((-2.45, -3.5, .59), (.50, .48, .05), CLOTH[2], bev=.02)
    for y, m in ((-2.6, 0), (-2.35, 1)): b.tube([(-2.4, y, .50), (-2.4, y, .61)], .05, CLOTH[m], 10); b.tube([(-2.4, y - .05, .53), (-2.4, y - .09, .555), (-2.4, y - .05, .59)], .010, CLOTH[m], 5)
    for k in range(3): b.box((2.72, -3.9 + k * .32, .98), (.03, .10, 1.9), CLOTH[(k * 2) % 5], (0, .10, 0)); b.ball((2.80, -3.9 + k * .32, 1.94), (.03, .05, .09), CLOTH[(k * 2) % 5], seg=8, rings=5)
    for x in (-.17, .17): b.tube([(2.56, -1.9 + x, .02), (2.70, -1.9 + x, .9), (2.72, -1.9 + x, 1.25), (2.58, -1.9 + x, 1.38)], .022, CUT, 6)
    for i in range(5): b.box((2.62, -2.07 + i * .085, .72), (.025, .07, .95), RED[0] if i in (0, 4) else CUT, (0, .14, 0))
    b.cap(.17, .10, zmin=H - .6); hut_details(b, w, d0, d1, H); M = frame(2.6, y=C.at(4)[1]); b.done('starthut', M); p = M @ Vector((0, d0 + .17 + .039, 1.56)); f = C.dir(2.6); WALLMAP[:] = [round(v, 3) for v in (p.x, p.z, -p.y, math.atan2(*f))]; light(M, (0, -1.0, 1.95), 'warm', 2.4, 8); light(M, (0, d1 + 1.4, 2.3), 'warm', 2.0, 9)


def rail(l0, l1, side, name):
    b = B(); n = int((l1 - l0) / 2.4); P = [frame(l0 + i * (l1 - l0) / n, side * 4.0, land=True).translation.copy() for i in range(n + 1)]; j = lambda: R.uniform(-.05, .05)
    for i, p in enumerate(P):
        b.log(p - Z * .5, p + Z * 1.05, .09, i, 9); b.hat(p + Z * 1.05, .09)
        if i:
            for z in (.45, .86): u, v = P[i - 1] + Z * (z + j()), p + Z * (z + j()); b.log(u, v, .058, i + int(z * 9), 8); b.drift(u, v, .058, .05, i + z)
    b.done(name)


def wall(l0, l1, side, arrows, name):
    """Stacked logs holding up the outside of a bend, chevron boards on them pointing the way round."""
    b = B(); n = max(2, round((l1 - l0) / 2.3)); P = []
    for i in range(n + 1): M = frame(l0 + i * (l1 - l0) / n, side * 3.05); P.append((M.translation.copy(), M.to_3x3() @ Vector((side, 0, 0))))
    for i, (p, o) in enumerate(P):
        q = p + o * .22; top = q + Z * (1.12 + .08 * math.sin(i * 2.1)); b.log(q - Z * .7, top, .12, i, 10); b.hat(top, .12, .09)
        if i:
            a = P[i - 1][0]
            b.drift(a + Z * .77, p + Z * .77, .135, .09, i)
            for k in range(4): e = (p - a).normalized() * R.uniform(.10, .22); b.log(a - e + Z * (.02 + k * .25), p + e + Z * (.02 + k * .25), .135, i + k * 2, 11)
    way = 1 if side > 0 else -1   # down the run is to the right of whoever looks at a board on the left bank
    for i in range(arrows):
        M = frame(l0 + (i + .5) * (l1 - l0) / arrows, side * 2.84); b.t = M @ Matrix.Translation((0, 0, .60)) @ Matrix.Rotation(-side * PI / 2, 4, 'Z')
        b.box((0, 0, 0), (1.25, .05, .52), WHITE, bev=.015)
        for k in (-.34, 0, .34):
            for s in (1, -1): b.box((k, -.035, s * .085), (.27, .03, .10), RED[1], (0, -s * way * .75, 0), bev=.006)
        b.drift((-.62, 0, .26), (.62, 0, .26), .025, .06, i); b.t = Matrix()
    b.done(name)


def lip(l, name):
    """A jump: logs under its lip, a striped pennant pole either side."""
    b = B(); b.log((-2.5, .05, -.17), (2.5, .05, -.17), .15, 1); b.log((-2.4, .22, -.45), (2.4, .22, -.45), .16, 2)
    for s in (1, -1):
        x = s * 3.0; b.tube([(x, 0, -.6), (x, 0, 1.2), (x, 0, 2.9)], [.055, .05, .035], WHITE, 9)
        for k in range(5): z = .45 + k * .5; b.tube([(x, 0, z), (x, 0, z + .25)], .058 - .003 * k, RED[1], 9)
        b.ball((x, 0, 2.94), .075, CLOTH[2], seg=10, rings=6); c = CLOTH[0] if s > 0 else CLOTH[2]
        b.add([(x, 0, 2.82), (x, .02, 2.44), (x + s * .32, .05, 2.75), (x + s * .34, .07, 2.50), (x + s * .74, .02, 2.60)], [(0, 1, 3, 2), (2, 3, 4)], c)
    b.done(name, frame(l + .12))


def bridge(l=59.0, long=10.5):
    b = B(); w, H, y0, y1 = 3.55, 2.85, -long / 2, long / 2; n = 5; up = 1.75; pitch = math.atan2(up, w + .55); L = math.hypot(up, w + .55)
    for s in (1, -1):
        for i in range(n + 1): b.box((s * w, y0 + i * long / n, H / 2 - .9), (.22, .22, H + 1.8), PLANK[2], bev=.02)
        for i in range(n):
            for q in (1, -1): b.box((s * w, y0 + (i + .5) * long / n, 2.03), (.09, 2.35, .12), WHITE, (q * .60, 0, 0))   # crosses in the open upper half
        q = 40
        for i in range(q): b.box((s * (w + .10), y0 + (i + .5) * long / q, -.15 + .02 * R.random()), (.045, long / q - .015, 2.9), RED[R.randrange(3)], bev=0)   # boards, down over the piers
        b.box((s * w, 0, 1.30), (.26, long + .25, .13), WHITE); b.box((s * w, 0, H), (.26, long + .5, .22), PLANK[0]); b.box((s * (w + .13), 0, -.05), (.06, long + .1, .12), WHITE)
        for i in range(26): b.rock((s * (w + .25 + R.uniform(-.1, .25)), R.choice([y0 + .5, 0, y1 - .5]) + R.uniform(-.8, .8), -1.3 - R.random() * 2.2), (R.uniform(.35, .6), R.uniform(.35, .6), R.uniform(.25, .4)), i, i)   # stone piers
        b.box((s * (w + .55) / 2, 0, H + .02 + up / 2), (L, long + 1.0, .03), PLANK[2], (0, s * pitch, 0))
        for row in range(9):   # shingles, each row over the last
            u = (row + .5) / 9; x, z = s * (w + .55) * (1 - u), H + .02 + up * u; q = 26
            for i in range(q): b.box((x, y0 - .55 + (i + .5) * (long + 1.1) / q, z + .06), (L / 9 * 1.35, (long + 1.1) / q - .02, .045), SHINGLE[R.randrange(3)], (0, s * (pitch - .07), 0), bev=0)
        for y in np.arange(y0 - .4, y1 + .5, .16):
            if R.random() < .75: b.cone((s * (w + .56), y, H + .04), (s * (w + .56), y, H + .04 - R.uniform(.08, .42)), .028, ICICLE, 6)
        b.bulbs((s * 3.2, y0, H - .10), (s * 3.2, 0, H - .10), .20, .36, .04); b.bulbs((s * 3.2, 0, H - .10), (s * 3.2, y1, H - .10), .20, .36, .04, 2)
    for i in range(7):
        y = y0 + i * long / 6; b.box((0, y, H + .05), (2 * w, .13, .15), PLANK[0])
        for s in (1, -1): b.box((s * .62, y, H + .48), (.10, .11, 1.25), PLANK[1], (0, s * .85, 0))
    for e in (-1, 1):   # the gables
        y = e * (long / 2 + .30)
        for i in range(26): x = -w - .2 + (i + .5) * (2 * w + .4) / 26; h = (up - .03) * (1 - abs(x) / (w + .55)); b.box((x, y, H + .12 + h / 2), (.27, .05, h), RED[R.randrange(3)], bev=0)
        for s in (1, -1): b.box((s * (w + .55) / 2, y + e * .06, H + .91), (L + .1, .06, .17), WHITE, (0, s * pitch, 0)); b.box((s * 2.92, y, H - .30), (.12, .10, 1.15), WHITE, (0, s * .82, 0))
        b.box((0, y, H + .10), (2 * w + .5, .12, .24), WHITE); b.box((0, y + e * .09, H + .72), (2.35, .05, .40), PLANK[2], bev=.015)
        b.text('MIND YOUR HAT' if e < 0 else 'WHEEEE!', (0, y + e * .125, H + .71), .215, CREAM, (PI / 2, 0, 0 if e < 0 else PI)); b.garland((-w, y + e * .12, H + .02), (w, y + e * .12, H + .02), .22, .10)
    b.cap(.24, .12, zmin=H - .2, skip=(ICICLE,)); bridge_details(b, w, H, y0, y1); M = frame(l, .15, tilt=True); b.done('bridge', M)
    for y in (-3, 3): light(M, (0, y, 2.3), 'warm', 2.6, 8)


def snowfolk():
    """The snow people on the inside of the big bend, arms up, a different hat each."""
    f = -1
    for i, (l, off, k, h) in enumerate(((73.0, 5.0, 1.0, 'top'), (75.6, 4.7, .62, 'knit'), (78.0, 5.3, 1.12, 'bucket'), (80.6, 4.8, .74, 'muffs'), (83.0, 5.2, .95, 'knit'), (76.6, 6.9, 1.2, 'top'))):
        b = B(); b.ball((0, 0, .40), (.52, .50, .46), SNOW, .10, i); b.ball((0, 0, 1.02), (.39, .38, .36), SNOW, .10, i + 5); b.ball((0, 0, 1.52), (.29, .28, .27), SNOW, .08, i + 9); c, c2 = CLOTH[i % 5], CLOTH[(i + 2) % 5]
        for s in (1, -1): b.ball((s * .10, f * .255, 1.60), .034, COAL, seg=8, rings=5)
        b.cone((0, f * .24, 1.52), (.03, f * .56, 1.50), .042, CARROT, 8)
        for a in np.linspace(-.65, .65, 6): b.ball((math.sin(a) * .15, f * (.275 - .02 * abs(a)), 1.45 - math.cos(a) * .055), .018, COAL, seg=6, rings=4)
        for z in (.88, 1.02, 1.16): b.ball((0, f * .385, z), .030, CLOTH[(i + 1) % 5], seg=8, rings=5)
        b.ring((0, 0, 1.30), .27, .26, .062, c); b.box((.14, f * .36, 1.12), (.13, .05, .40), c, (.18, .1, 0), .02); b.box((.145, f * .39, .95), (.135, .055, .06), c2, (.18, .1, 0), .02)
        for s in (1, -1):
            e = Vector((s * .82, f * .05, 1.72 + .12 * math.sin(i * 2 + s))); b.tube([(s * .34, 0, 1.10), (s * .60, f * .02, 1.32), e], [.030, .025, .017], BARK[1], 6)
            for q in (-.5, .1, .6): b.tube([e, e + Vector((s * math.sin(q + .3) * .16, 0, math.cos(q) * .17))], [.014, .006], BARK[1], 5)
            b.ball(e - Z * .02, (.075, .06, .085), c2, seg=8, rings=6)
        if h == 'top': b.tube([(0, 0, 1.72), (0, 0, 1.75)], .30, COAL, 18); b.tube([(0, 0, 1.75), (.01, 0, 2.08)], [.20, .215], COAL, 18); b.tube([(0, 0, 1.77), (0, 0, 1.84)], .212, c, 18)
        elif h == 'knit': b.ball((0, 0, 1.64), (.305, .295, .28), c2, flat=.03); b.ring((0, 0, 1.67), .295, .285, .05, WHITE, 18, 7); b.ball((0, 0, 1.97), .085, WHITE, .3, 2, 10, 7)
        elif h == 'bucket': b.tube([(0, 0, 1.68), (.04, 0, 1.98)], [.24, .19], IRON, 16); b.tube([(0, 0, 1.68), (0, 0, 1.71)], .25, IRON, 16)
        else:
            b.ring((0, 0, 1.55), .31, .33, .022, COAL, 12, 6, 0, PI, True)
            for s in (1, -1): b.ball((s * .31, 0, 1.54), (.075, .11, .115), c2, .2, 3, 10, 7)
        if i in (2, 5): b.tube([(.84, f * .10, 1.2), (.84, f * .10, 2.55)], .022, CUT, 6); b.box((.84, f * .13, 2.62), (.92, .035, .52), WHITE, bev=.015); b.text('GO!' if i == 2 else 'WOW', (.84, f * .155, 2.61), .30, RED[1])   # a placard
        snowfolk_details(b, i, c, c2); b.done('snowfolk%d' % i, frame(l, off, land=True) @ Matrix.Rotation(-PI / 2 + (.35 if l < 78 else -.1), 4, 'Z') @ Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -.06)))


    b = B(); snow_cat(b); b.done('snowcat', frame(81.8, 3.9, land=True) @ Matrix.Rotation(-PI / 2 + .25, 4, 'Z') @ Matrix.Scale(1.25, 4))


def bear(l=37.0, off=-5.2):
    b = B()   # carved out of one trunk with a chainsaw: sitting up, a lantern in its paws
    for c, r in (((0, 0, .72), (.50, .44, .62)), ((0, -.10, .62), (.42, .42, .46)), ((0, -.03, 1.52), (.35, .33, .32)), ((0, -.32, 1.43), (.17, .20, .14)), ((0, 0, 1.20), (.38, .33, .30))): b.ball(c, r, CARVE)
    for s in (1, -1):
        for c, r in (((s * .25, .02, 1.81), (.115, .07, .115)), ((s * .36, -.36, .22), (.19, .33, .20)), ((s * .38, -.62, .24), (.15, .10, .19)), ((s * .20, -.54, 1.0), .12)): b.ball(c, r, CARVE)
        b.tube([(s * .43, -.02, 1.16), (s * .50, -.28, .95), (s * .24, -.52, .98)], [.16, .14, .12], CARVE, 10)
    b.remesh(CARVE, .035, 3); b.ball((0, -.50, 1.49), (.065, .045, .05), COAL, seg=10, rings=6); b.ball((0, -.475, .66), (.26, .06, .30), CARVE2, seg=14, rings=8)
    for s in (1, -1): b.ball((s * .125, -.315, 1.60), .034, COAL, seg=8, rings=6); b.ball((s * .25, -.045, 1.81), (.065, .03, .065), CARVE2, seg=10, rings=6); b.ball((s * .38, -.705, .24), (.085, .03, .10), CARVE2, seg=10, rings=6)
    b.ring((0, -.02, 1.27), .32, .31, .062, CLOTH[0], 20); b.box((.16, -.38, 1.10), (.13, .05, .34), CLOTH[0], (.1, .1, 0), .02)
    b.tube([(0, -.60, 1.02), (0, -.62, .94)], .02, IRON, 6); b.tube([(0, -.62, .60), (0, -.62, .64)], .12, IRON, 12); b.tube([(0, -.62, .64), (0, -.62, .86)], .085, BULBS[0], 12); b.tube([(0, -.62, .86), (0, -.62, .94)], [.125, .03], IRON, 12)
    for a in range(4): x, y = math.cos(a * 1.57 + .8) * .10, -.62 + math.sin(a * 1.57 + .8) * .10; b.tube([(x, y, .63), (x, y, .87)], .010, IRON, 5)
    b.log((0, 0, -.7), (0, 0, .14), .66, 1, 18); b.cap(.09, .06, .82, .9); bear_details(b); M = frame(l, off, land=True) @ Matrix.Rotation(PI / 2 - .55, 4, 'Z') @ Matrix.Translation((0, 0, .25)) @ Matrix.Scale(1.18, 4); b.done('bear', M); light(M, (0, -.95, .8), 'warm', 1.6, 6)


def icetunnel(l0=101.5, l1=113.0, n=8):
    for i in range(n):
        b = B(); hi = 4.6 + .35 * math.sin(i * 1.9); pts, rad = [], []
        for a in np.linspace(-.12, PI + .12, 21):
            j = noise.noise(Vector((a * 2, i * 3.1, 0))) * .30; pts.append((math.cos(a) * (3.65 + j), .22 * math.sin(a * 3 + i), math.sin(a) * hi - .35 + j * .5)); rad.append(.34 + .13 * abs(math.cos(a)) + .10 * noise.noise(Vector((a * 3, i, 7))))
        b.tube(pts, rad, ICE if i % 2 else ICE2, 7, wob=.35, seed=i)
        for a in np.arange(.55, 2.62, .085): p = Vector((math.cos(a) * 3.4, R.uniform(-.18, .18), math.sin(a) * hi - .55)); b.cone(p, p - Z * min(R.uniform(.12, .75), max(p.z - 2.9, .10)), .055, ICICLE, 6)
        for s in (1, -1):
            for q in range(4): b.cone((s * (3.7 + R.uniform(-.1, .5)), R.uniform(-.6, .6), -.3), (s * (3.85 + R.uniform(-.2, .5)), R.uniform(-.8, .8), R.uniform(.9, 2.4)), R.uniform(.16, .28), (ICE, ICE2)[q % 2], 5)
        b.cap(.12, .10, .35, 1.2, (ICICLE,))
        if i in (2, 5): trout(b, (-3.12 if i == 2 else 3.12, -.12, 1.5), PI / 2 + (.3 if i == 2 else -.3), 1.5)
        for q in range(5): a = R.uniform(.2, 2.9); p = Vector((math.cos(a) * 3.42, R.uniform(-.2, .2), math.sin(a) * (hi - .3) - .3)); b.ball(p, (.035, .035, .05), BULBS[3] if q % 2 else BULBS[0], seg=6, rings=4)   # lights set in the ice
        M = frame(l0 + i * (l1 - l0) / (n - 1), .25, y=C.at(l0 + i * (l1 - l0) / (n - 1))[1]); b.done('ice%d' % i, M, crease=.35)
        if i % 2: light(M, (0, 0, 2.6), 'ice', .8, 8)


def hollowlog(l=135.0, long=8.0):
    b = B(); n, m, r1, r0, c = 40, 13, 3.75, 3.22, 1.12; vs, fs, ms = [], [], []; o = m * n
    for ring, r in ((0, r1), (1, r0)):
        for i in range(m):
            for k in range(n):
                a = 2 * PI * k / n; q = Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, i * .16 + ring * 9)); d = r + (.10 * math.sin(a * 17 + noise.noise(q) * 3) + .22 * noise.noise(q)) * (1 if ring == 0 else .35); e = .35 * noise.noise(Vector((a * 1.5, 3, i // (m - 1) * 8))) if i in (0, m - 1) else 0
                vs.append((math.cos(a) * d, -long / 2 + i * long / (m - 1) + e, c + math.sin(a) * d))
    for i in range(m - 1):
        for k in range(n):
            a, e = i * n + k, i * n + (k + 1) % n
            fs += [(a, e, e + n, a + n), (o + a, o + a + n, o + e + n, o + e)]; ms += [BARK[(k // 2 + i // 5) % 3], PLANK[2] if (k + i // 4) % 3 else BARK[1]]
    for i in (0, m - 1):
        for k in range(n): a, e = i * n + k, i * n + (k + 1) % n; fs.append((a, o + a, o + e, e)); ms.append(CUT if k % 5 else RING)
    b.add(vs, fs, ms)
    for i in range(60):   # moss in soft cushions, thickest on the uphill shoulder
        a = R.choice([R.gauss(.55, .28), R.gauss(2.6, .28)]); y = R.uniform(-3.8, 3.8); k = R.uniform(.10, .26); b.ball((math.cos(a) * (r1 + .02), y, c + math.sin(a) * (r1 + .02)), (k * .6, k * 1.3, k), MOSS, .4, i, 9, 6)
    for a, y, h in ((.75, -1.6, 1.3), (2.45, 1.7, 1.0), (1.95, -2.9, .7)): d = Vector((math.cos(a), .25, math.sin(a))); p = Vector((0, y, c)) + d * 3.5; b.tube([p, p + d * h * .6, p + d * h + Vector((0, .15, .1))], [.36, .28, .23], BARK[1], 12, (CUT, RING), .2, a)
    for i in range(30):   # little mushrooms that glow, inside and out
        inside = i % 3; a = R.uniform(.05, .8) if R.random() < .5 else R.uniform(2.35, 3.1); r = r0 - .04 if inside else r1; d = Vector((math.cos(a), 0, math.sin(a))) * (-1 if inside else 1); p = Vector((math.cos(a) * r, R.uniform(-3.6, 3.6), c + math.sin(a) * r)); k = R.uniform(.8, 1.7)
        e = p + d * .10 * k + Z * .05 * k; b.tube([p - d * .1, e], .020 * k, WHITE, 6); b.ball(e, (.085 * k, .085 * k, .05 * k), SHROOM, seg=10, rings=6, flat=-.012)
    b.cap(.30, .14, .62, 3.2, (SHROOM,)); log_door(b, (4.05, .3, .42), PI / 2); squirrel(b, (-2.1, -3.2, 4.42), .3, 1.5); M = frame(l, .15, tilt=True); b.done('hollowlog', M, crease=.6); light(M, (0, 0, 2.6), 'amber', 2.2, 7); light(M, (5.0, .1, 1.5), 'warm', 1.2, 5)
    q = B(); q.ball((0, 0, .36), (.27, .25, .36), CARVE); q.ball((0, -.02, .74), (.25, .23, .22), CARVE)   # an owl, wide awake
    for s in (1, -1): q.cone((s * .14, -.02, .86), (s * .21, -.03, 1.06), .075, CARVE, 7); q.ball((s * .25, .02, .36), (.07, .18, .28), CARVE)
    q.remesh(CARVE, .025, 2); q.ball((0, -.17, .34), (.18, .10, .25), CARVE2, seg=12, rings=8); q.cone((0, -.22, .72), (0, -.29, .64), .032, CARROT, 6)
    for s in (1, -1): x = s * .095; q.ball((x, -.205, .77), (.088, .04, .088), WHITE, rings=8); q.ball((x, -.238, .77), (.050, .02, .050), BULBS[0], seg=12, rings=6); q.ball((x, -.254, .77), (.026, .012, .028), COAL, seg=10, rings=6); q.cone((x, -.14, .03), (x, -.26, 0), .03, CARROT, 6)
    q.done('owl', M @ Matrix.Translation((.9, -2.7, 4.95)) @ Matrix.Scale(1.6, 4))


def festoon(l0=141.0, l1=148.5, n=3):
    b = B(); P = {}
    for i in range(n):
        for s in (1, -1): p = frame(l0 + i * (l1 - l0) / n, s * 3.7, land=True).translation.copy(); q = p + Z * 3.3; b.log(p - Z * .6, q, .085, i, 9); P[s, i] = q - Z * .12
    for i in range(n):
        b.bulbs(P[1, i], P[-1, i], .45, .40, .05, i)
        if i:
            for s in (1, -1): b.bulbs(P[s, i - 1], P[s, i], .40, .40, .05, i)
            b.bulbs(P[1, i - 1], P[-1, i], .5, .40, .05, i + 1)
    b.done('festoon')


def finish():
    b = B(); w, H = 3.35, 3.3
    for s in (1, -1):
        for i in range(16): a = i * 2.4; b.rock((s * w + math.cos(a) * .42, math.sin(a) * .42, .05 + (i // 6) * .30), (.30, .28, .22), i, i + s)
        for q in (-.17, .17): b.log((s * w, q, -.5), (s * w, q, H + .05), .17, 1 + int(q * 9), 12)
        for z in (1.0, H - .5): b.ring((s * w, 0, z), .21, .37, .035, ROPE, 14, 6)
        b.box((s * 2.82, 0, H - .32), (.18, .16, 1.35), PLANK[1], (0, s * .80, 0))
    for z in (H + .12, H + 1.12): b.log((-w - .7, 0, z), (w + .7, 0, z), .17, int(z * 3), 12)
    for i in range(18): b.box((-w + .1 + (i + .5) * (2 * w - .2) / 18, 0, H + .62), (.355, .09, .86), PLANK[i % 3], bev=.01)
    for e in (-1, 1):
        b.text('FINISH', (0, e * .055, H + .61), .72, CREAM, (PI / 2, 0, 0 if e < 0 else PI), .03)
        for s in (1, -1): b.ball((s * 2.45, e * .09, H + .62), (.20, .05, .20), RED[1], rings=8)
    pitch = math.atan2(.85, w + .9); L = math.hypot(.85, w + .9)
    for s in (1, -1):
        for i in range(4): b.box((s * (w + .9) / 2, -.62 + i * .41, H + 1.74), (L + .1, .39, .06), SHINGLE[(i + (s > 0)) % 3], (0, s * pitch, 0))
        b.bulbs((s * (w + .85), -.66, H + 1.27), (0, -.66, H + 2.10), -.02, .32, .05); b.garland((s * (w + .3), -.24, H + .02), (0, -.24, H + .02), .22, .13)
    b.cap(.17, .10, zmin=H - .2); finish_details(b, w, H); M = frame(C.end); b.done('finish', M); light(M, (0, -1.3, H + .3), 'warm', 3.2, 10); light(M, (0, 1.5, H), 'warm', 2.4, 9)
    b = B()   # straw bales down the run-out, some stacked
    for s in (1, -1):
        for i in range(6 if s > 0 else 4):
            M = frame(C.end + 2.2 + i * 1.75, s * 3.35, R.uniform(-.12, .12), land=True)
            for k in range(2 if i in (0, 3) else 1):
                b.t = M @ Matrix.Translation((0, 0, .24 + k * .50)) @ Matrix.Rotation(k * .25, 4, 'Z'); b.box((0, 0, 0), (.62, 1.25, .50), STRAW[(i + k) % 2], bev=.06)
                for y in (-.32, .32): b.box((0, y, 0), (.65, .035, .53), ROPE, bev=.01)
                for q in range(26): p = Vector((R.choice([-.31, .31]), R.uniform(-.6, .6), R.uniform(-.22, .24))); b.tube([p, p + Vector((p.x * R.uniform(.1, .35), R.uniform(-.1, .1), R.uniform(-.08, .08)))], .006, STRAW[q % 2], 3)
    b.t = Matrix(); b.cap(.10, .08); b.done('bales')


def camp(l=156.5, off=8.2):
    b = B(); M = frame(l, off, land=True)
    for i in range(11): a = i * 2 * PI / 11; b.rock((math.cos(a) * .62, math.sin(a) * .62, .06), (.19, .16, .15), i, i)
    for i in range(5): a = i * 1.256 + .3; b.log((math.cos(a) * .48, math.sin(a) * .48, .08), (math.cos(a + 2.9) * .10, math.sin(a + 2.9) * .10, .42), .065, i, 8)
    b.ball((0, 0, .06), (.38, .38, .09), EMBER, .5, 3)
    for i in range(3): a = i * 2.09 + .4; b.tube([(math.cos(a) * .95, math.sin(a) * .95, 0), (0, 0, 1.75), (-math.cos(a) * .12, -math.sin(a) * .12, 1.95)], .028, BARK[i], 7)
    b.tube([(0, 0, 1.72), (0, 0, 1.30)], .010, IRON, 5); b.ball((0, 0, 1.12), (.17, .17, .15), IRON, rings=8); b.ring((0, 0, 1.16), .15, .15, .010, IRON, 9, 5, 0, PI, True); b.tube([(.14, 0, 1.14), (.27, 0, 1.23)], [.035, .02], IRON, 7)
    for i, a in enumerate((.3, 2.0, 3.9)):   # split-log benches, a blanket on one
        d = Vector((math.cos(a), math.sin(a), 0)); t = Vector((-d.y, d.x, 0)); p = d * 1.75; b.log(p - t * .85 + Z * .28, p + t * .85 + Z * .28, .21, i, 12)
        for q in (-.55, .55): b.log(p + t * q - d * .22 + Z * .06, p + t * q + d * .22 + Z * .06, .12, i + 1, 9)
        if i == 1: b.box(p + Z * .50, (.60, .50, .06), CLOTH[1], (0, 0, a + 1.57), .025); b.box(p + Z * .545, (.60, .13, .03), CLOTH[2], (0, 0, a + 1.57), .012)
    camp_details(b); b.done('camp', M); f = B()
    for i in range(7): a = i * 2.4; q = Vector((math.cos(a), math.sin(a), 0)) * (.17 if i else 0); h = .80 if i == 0 else R.uniform(.38, .60); f.tube([q + Z * .10, q * 1.15 + Z * (.10 + h * .35), q * .7 + Vector((.03, 0, .10 + h * .75)), q * .5 + Vector((0, .02, .10 + h))], [.07, .115, .06, .004], FLAME if i % 3 else BULBS[0], 7)
    f.done('flames', None, False).location = M.translation; light(M, (0, 0, .9), 'fire', 3.4, 9)
    b = B()   # a rack of sleds to lend
    for x in (-1.15, 1.15): b.log((x, 0, -.4), (x, 0, 1.45), .08, 1, 9); b.log((x, .55, -.3), (x, .02, 1.2), .06, 2, 8)
    b.log((-1.35, 0, 1.30), (1.35, 0, 1.30), .075, 0, 9)
    for k, x in enumerate((-.72, 0, .72)):
        for s in (1, -1): b.tube([(x + s * .19, -.42, .03), (x + s * .19, -.12, 1.02), (x + s * .19, -.16, 1.24), (x + s * .19, -.30, 1.30)], .020, CUT, 7)
        for i in range(5): b.box((x - .16 + i * .08, -.235, .62), (.068, .025, .92), CLOTH[k] if i in (0, 4) else CUT, (-.295, 0, 0), .006)
    b.cap(.08, .07); b.done('rack', frame(151.0, 7.4, PI / 2 + .5, land=True)); b = B(); stall(b); b.cap(.10, .08, zmin=1.75); M = frame(153.8, -6.4, PI / 2, land=True); b.done('stall', M); light(M, (0, -.9, 1.7), 'warm', 2.0, 6)


def poles():
    """Red and white wands on the banks: they whip past, and show where the run goes next. And rocks on the hillside."""
    b = B(); busy = lambda l, s: any(a <= l <= z for a, z in ((-9, 21), (32, 41) if s < 0 else (0, 0), (52, 66), (99, 115), (129, 150))) or any(a - .5 <= l <= z + .5 and s == q for a, z, q, _ in WALLS) or any(abs(l - k) < 1.2 for k in C.kicks)
    for l in np.arange(12, C.end - 2, 4.5):
        for s in (1, -1):
            if busy(l, s): continue
            p = frame(l, s * 2.95).translation.copy(); t = Vector((R.uniform(-.04, .04), R.uniform(-.04, .04), 0))
            for k in range(6): b.tube([p + t * k * .3 + Z * (-.35 + k * .3), p + t * (k + 1) * .3 + Z * (-.05 + k * .3)], .033, (WHITE, RED[1])[k % 2], 8)
            b.ball(p + t * 1.8 + Z * 1.48, (.055, .055, .045), SNOW, seg=8, rings=5)
    b.done('poles'); b = B()
    for i in range(38):
        p = frame(R.uniform(14, 125), R.choice([-1, 1]) * R.uniform(6.5, 12), land=True).translation.copy()
        if abs(C.near([p.x], [-p.y])[1][0]) < 5.6: continue
        for k in range(R.choice([1, 2, 3])): r = R.uniform(.35, 1.0) / (1 + k * .5); b.rock(p + Vector((R.uniform(-.8, .8) * k, R.uniform(-.8, .8) * k, .05)), (r * R.uniform(.9, 1.4), r, r * R.uniform(.6, .95)), i + k, i * 1.7 + k)
    b.cap(.16, .14, .55); b.done('rocks', crease=.5); b = B()
    for l, off, turn, k, up in ((13.5, 5.1, 1.9, 1.3, True), (14.2, 5.7, 1.2, 1.0, False), (93.5, -5.0, -1.7, 1.3, False), (94.3, -5.5, -1.2, .9, True), (124.5, -5.2, -1.5, 1.2, True)): b.t = frame(l, off, turn, land=True); rabbit(b, (0, 0, 0), 0, k, up)
    b.t = Matrix()
    for l, s, k in ((10.9, 1, 1.3), (15.7, -1, 1.2), (16.1, -1, 1.2)): p = frame(l, s * 4.0, land=True).translation; robin(b, (p.x, p.y, p.z + .93), l, k)
    for l0, off0, l1, off1 in ((14.4, 6.2, 27, 9), (93, -5.6, 86, -11), (125, -6, 118, -11)): n = 26; tracks(b, [frame(l0 + (l1 - l0) * i / n, off0 + (off1 - off0) * i / n + .4 * math.sin(i * .5), land=True).translation.copy() for i in range(n)], True)
    b.done('critters', None, False)


ROAD = [(-14.2, 307), (-12.1, 315), (-8.5, 324), (-4, 331.5), (1.9, 339.5), (8.9, 346.7), (16.8, 352.7)]   # the main road's middle past the finish
KEEP = [(x, z, 13) for x, z in ROAD] + [(-69, 371, 13), (18, 398, 13)]   # and the pass's first pull-out, Birch Hill's turnaround


def trees():
    """Where the game's own pines stand round the run, so it goes through a wood: [x, y, z, size, turn]. KEEP: none on the road or the pull-out."""
    out = []; clear = ((78, 9, 1), (76, 13, -1), (164, 12, 1), (164, 12, -1), (37.0, 3.5, -1), (59, 7, 1), (59, 7, -1), (2, 7, 1), (2, 7, -1), (152, 9, 1), (154, 5, -1), (135, 7, 1), (135, 6, -1))
    for _ in range(3000):
        l = R.uniform(-8, 152); off = R.choice([-1, 1]) * (4.9 + abs(R.gauss(0, 7.5 if l < 100 else 4.5))); q, (dx, dz) = C.at(l), C.dir(l); x, z = q[0] - dz * off, q[2] + dx * off; d = abs(C.near([x], [z])[1][0])
        if d < 4.8 or any(math.hypot(x - a, z - b) < r for a, b, r in KEEP) or any(math.hypot(x - a[0], z - a[2]) < 2.6 + a[3] * .6 for a in out) or any(abs(l - a) < r and (off > 0) == (s > 0) and abs(off) < 9.5 for a, r, s in clear): continue
        out.append([round(x, 2), round(max(float(height([x], [z])[0]), float(ground(x, z))) - .06, 2), round(z, 2), round(R.uniform(.62, 1.15) * (1 if d > 6.5 else .72), 2), round(R.uniform(0, 6.28), 2)])
        if len(out) >= 170: break
    return out


def build():
    land(); hut(); rail(8.5, 19, -1, 'fenceL'); rail(8.5, 19, 1, 'fenceR')
    for i, (a, z, s, n) in enumerate(WALLS): wall(a, z, s, n, 'wall%d' % i)
    for i, l in enumerate(C.kicks): lip(l, 'lip%d' % i)
    bridge(); snowfolk(); bear(); icetunnel(); hollowlog(); festoon(); finish(); camp(); poles()
    x, z = -12.0, 328.5; SIGN = [x, round(float(ground(x, z)), 3), z, 1.9]   # by the main road, facing who comes from the inn
    r = lambda a: [round(float(v), 3) for v in a]; lamps = [[9, -4.8], [30, 4.4], [42, -4.6], [79.2, 3.6], [52, -4.6], [67, 4.5], [92, 4.5], [98, -4.5], [124, -4.4], [152, -4.8], [161.5, 4.4]]
    json.dump({'step': STEP, 'back': BACK, 'lead': LEAD, 'end': round(C.end, 2), 'half': HALF, 'kicks': r(C.kicks), 'x': r(C.xy[:, 0]), 'z': r(C.xy[:, 1]), 'dx': r(C.d[:, 0]), 'dz': r(C.d[:, 1]), 'h': r(C.h), 'bl': r(C.bl), 'br': r(C.br), 'ice': r(C.ice), 'reach': r(HALF + 6 + 1.6 * np.maximum(C.h - C.ground, 0)), 'bells': [[l, round(float(np.interp(l, C.l, C.ice)), 2)] for l in BELLS],
               'lights': LIGHTS, 'lamps': [[a, o, round(frame(a, o, land=True).translation.z, 3)] for a, o in lamps], 'trees': trees(), 'wallmap': WALLMAP, 'sign': SIGN}, open(os.path.join(OUT, 'sledcourse.json'), 'w'), separators=(',', ':'))
    for o in SC.objects: o.select_set(o in OBJ)
    bpy.context.view_layer.objects.active = OBJ[0]; bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'sledcourse.glb'), export_format='GLB', export_yup=True, use_selection=True, use_active_scene=True)
    n = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in OBJ}; print('SLEDCOURSE_OK', sum(n.values()), 'tris', sorted(n.items(), key=lambda a: -a[1])[:14])


build()
