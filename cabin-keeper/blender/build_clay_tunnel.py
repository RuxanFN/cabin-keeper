"""
The tunnel out of the secret cellar (Kevin, 2026-12-31; docs/superpowers/specs/2026-12-31-cellar-tunnel-design.md): its walls, timber and rails bent
along the way it runs, the rocks it comes out of, the frozen waterfall before its mouth, the pump cart, and what Ada left there.

  blender.exe -b --factory-startup --python build_clay_tunnel.py -- tunnel,falls,icefall,cart [--out <dir>] [--preview <png>]

The way itself (WAY, LEVEL) is here only: `tunnel` writes it to godot/data/cellar_tunnel.json, which scripts/cellar_tunnel.gd rides and walls in.
Tunnel, rocks and ice are in the inn's own space (G: the game's x, y, z); the cart and the small things round their own origins, the cart's way along Y.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_cellar import *
import clay_rock as K
SETS.clear(); RES.update(tunnel=2048, falls=4096, icefall=4096, spring=1024, cart=2048)
TIMBER, TIMBER_D = 0x6E4C34, 0x3C2719
timber = lambda axis=0: grain(TIMBER, TIMBER_D, axis, 90, .6)
FROST, ICE, ICE_D = 0xE4F2F8, 0xA9D6EA, 0x4E93BE


# ================================================================ the way: x, z in the inn's space, and how deep by the metre along it
WAY = ((-2.9, 1.2), (-5.5, 1.2), (-10, 1.2), (-17, .5), (-24, -1.8), (-32, -5.2), (-39.5, -7.5), (-45.6, -7.3), (-49.6, -4.3), (-51, .4), (-51, 4.5), (-51, 9.0))
LEVEL = ((0, FLOOR), (8, FLOOR), (19, -4.2), (25, -4.15), (38, -2.1), (51, 1.15), (56, 1.86), (59, 1.98), (64, 2.06), (70, 2.1))
STEP = .25
WALLS = (1.25, 49.25)      # where the built walls begin and end: in front are the cellar, past them the rocks
RAILS = (.10, 54.1)
def _way():
    q = curve(WAY, 40); s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))]); n = int(s[-1] / STEP); S = np.arange(n + 1) * STEP
    x, z = np.interp(S, s, q[:, 0]), np.interp(S, s, q[:, 1]); fine = np.arange(-8, 90, .1); y = np.interp(fine, *zip(*LEVEL)); w = np.exp(-(np.arange(-40, 41) * .1 / 1.5) ** 2); y = np.convolve(np.pad(y, 40, 'edge'), w / w.sum(), 'valid')
    return S, np.stack([x, -z, np.interp(S, fine, y)], 1)   # Blender's axes
SS, PP = _way()
TT = np.gradient(PP[:, :2], axis=0); TT /= np.linalg.norm(TT, axis=1)[:, None]
def bend(l, x, z):   # (along, right of it, up) to the inn's space
    p = np.stack([np.interp(l, SS, PP[:, i]) for i in range(3)], 1); t = np.stack([np.interp(l, SS, TT[:, i]) for i in range(2)], 1); t /= np.linalg.norm(t, axis=1)[:, None]
    return np.stack([p[:, 0] + t[:, 1] * x, p[:, 1] - t[:, 0] * x, p[:, 2] + z], 1)
def near(x, y):   # how far along, and how far off it, each point is
    sh = x.shape; x, y = np.asarray(x, np.float32).ravel(), np.asarray(y, np.float32).ravel(); k = slice(140, None, 3); P, S = PP[k, :2].astype(np.float32), SS[k]; best = np.full(x.shape, 1e9, np.float32); at = np.zeros(x.shape, np.float32)
    for i in range(len(P) - 1):
        e = P[i + 1] - P[i]; t = np.clip(((x - P[i, 0]) * e[0] + (y - P[i, 1]) * e[1]) / (e @ e), 0, 1); d = (x - P[i, 0] - e[0] * t) ** 2 + (y - P[i, 1] - e[1] * t) ** 2; m = d < best; best = np.where(m, d, best); at = np.where(m, S[i] + t * (S[i + 1] - S[i]), at)
    return at.reshape(sh), np.sqrt(best).reshape(sh)


# ================================================================ the tunnel: pieces along Y from 0, the floor at z 0; laid along the way once they are baked
HW, HT = 1.45, 2.42
def hollow(x, z, hw=HW, ht=HT): return smax(smax(np.abs(x) - hw, z - ht, 1.5), -z, .05)
def dug(c, seed):
    win = lambda y: ss(y, 0, .30) * (1 - ss(y, 3.70, 4.0))
    def d(x, y, z): return smax(-hollow(x, z) + win(y) * (K.carve(x + seed * 9, y, z, (.62, .74, .46), .075, .085, seed) + .02 * noise(x, y, z, 7)), hollow(x, z) - .30, .02) * .8
    def col(x, y, z):
        j, r = K.cells(x + seed * 9 + .18 * .62 * noise(x + seed * 9, y, z, 1.7 / .62), y, z, (.62, .74, .46), seed); q = mix(mix(lumpy(0x7C7068, 0x554B46, .6, 11)(x, y, z), 0x96887A, .6 * ss(r, .45, 0)), 0x5E5350, .55 * ss(r, .6, 1))
        q = mix(q, 0x54402F, .75 * (1 - ss(j, 0, .55))); return mix(q, 0x5E4936, .65 * ss(noise(x, y, z, 2.3), .1, .8))   # earth in the joints and in patches
    c.P(d, of(col, 'stone'), (-HW - .26, HW + .26, 0, 4, -.04, HT + .26), .002)
    c.P(lambda x, y, z: (z - .012 - win(y) * (.030 * noise(x, y, z * 0, 3.1) + .016 * noise(x, y, z * 0, 11)) - .10 * ss(np.abs(x), .95, 1.5)) * .8, of(lambda x, y, z: mix(lumpy(0x6A5544, 0x46372C, .6, 12)(x, y, z), 0x8A7B6C, .7 * ss(noise(x, y, z * 0, 24), .35, .8)), 'stone'), (-HW - .05, HW + .05, 0, 4, -.06, .17), .05)

@prop('tunnel', 'Wall', .016)
def walls(p): [dug(p.part('Wall%d' % i, 5200), i + 1) for i in range(3)]

@prop('tunnel', 'Frame', .007)
def frames(p):
    for v in (0, 1):
        c = p.part('Frame%d' % v, 1500); w = .17
        for s in (-1, 1):
            with c.at((s * 1.37, 0, -.05), ay=s * (-3.2 + v)): c.box((0, 0, 0), (w, w * 1.05, 2.16), timber(2), .026, .004, .006)
            with c.at((s * 1.05, 0, 1.72), ay=s * 42): c.box((0, 0, -.13), (.095, .10, .62), timber(2), .016, .003, .003)
            for z in (.35, 2.02): c.ball((s * 1.275, -.02, z), (.012, .018, .018), IRON_)
        with c.at((0, 0, 2.09), ay=(.7, -1.1)[v]): c.box((0, 0, 0), (2.98, .20, .19), timber(0), .028, .004, .008)
        for x in (-.95, .1, .9) if v else (-.5, .62): c.box((x, 0, 2.27), (.30, .62, .035), grain(0x5F4230, 0x35231A, 1, 90, .6), .008)   # lagging over the beam

@prop('tunnel', 'Track', .005)
def track(p):
    c = p.part('Track', 2100); R = random_.Random(5)
    for i in range(4):
        with c.at((R.uniform(-.02, .02), .25 + .5 * i, -.03), az=R.uniform(-3, 3)): c.box((0, 0, 0), (.96, .135, .092), timber(0), .018, .003, .005)
        for s in (-1, 1): c.box((s * .34, .25 + .5 * i, .055), (.11, .07, .018), IRON_, .004); [c.ball((s * .34 + o, .25 + .5 * i, .076), (.012, .012, .009), IRON_) for o in (-.04, .04)]
    steel = lambda x, y, z: mix(lumpy(0x5A4036, 0x37271F, .7, 30)(x, y, z), 0xA9A6A0, .95 * ss(z, .128, .136))   # rusty, worn bright on top
    for s in (-1, 1): c.box((s * .34, 1, .066), (.064, 2.004, .016), steel, .002); c.box((s * .34, 1, .078), (.018, 2.004, .046), steel, .002); c.box((s * .34, 1, .112), (.040, 2.004, .028), steel, .006)

@prop('tunnel', 'Bits', .006)
def bits(p):   # what hangs and lies about in it: round their own middles
    R = random_.Random(8); root = lumpy(0x7A5A40, 0x4A3526, .6, 40)
    c = p.part('Roots', 1700)
    for i in range(9):
        x, y = R.uniform(-.5, .5), R.uniform(-.35, .35); L = R.uniform(.25, .75); pts = [(x, y, .12)]
        for k in range(1, 5): pts.append((x + R.uniform(-.07, .07) * k, y + R.uniform(-.06, .06) * k, .12 - L * k / 4))
        c.line(pts, R.uniform(.012, .026), root, .003, .006)
    c = p.part('Drips', 1300); ice = lumpy(0xBFE0EE, 0x7FB6D2, .5, 18)
    for i in range(13): x, y = R.uniform(-.75, .75), R.uniform(-.3, .3); L = R.uniform(.14, .55); c.rod((x, y, .10), (x + R.uniform(-.01, .01), y, .05 - L), R.uniform(.020, .040), ice, .003, .02)
    c = p.part('Rubble', 1500); stone = lambda h: of(lumpy(h, 0x4C433E, .6, 14), 'stone')
    for i in range(11): r = R.uniform(.05, .17); c.P(lambda x, y, z, q=(R.gauss(0, .17), R.uniform(-.6, .6), r * .45), r=r, i=i: ell(x, y, z, q, (r, r * .85, r * .72)) + .35 * K.carve(x + i, y, z, (r * .9,) * 3, r * .18, r * .14, i), stone((0x857A70, 0x6E645C, 0x96897A)[i % 3]), (-.75, .75, -.95, .95, -.05, .36), .004)


def lay(los):   # the pieces along the way, four or five meshes to cull by, and the way itself for the game
    import bmesh; got = {n.rpartition('|')[2]: o for n, o in los.items()}; R = random_.Random(3); runs = {}
    def arrays(n, o):   # the long rails cut across every 0.4 m, so they can bend; the rest is fine enough as it is
        if n != 'Track': return o.data.copy()
        bm = bmesh.new(); bm.from_mesh(o.data); ys = [v.co.y for v in bm.verts]; y = math.floor(min(ys) / .4) * .4 + .4
        while y < max(ys) - .02 and max(ys) - min(ys) > .8: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, y, 0), plane_no=(0, 1, 0)); y += .4
        bmesh.ops.triangulate(bm, faces=bm.faces[:]); me = bpy.data.meshes.new('cut'); bm.to_mesh(me); bm.free(); [me.materials.append(m) for m in o.data.materials]; return me
    src = {n: arrays(n, o) for n, o in got.items()}
    def put(n, s, x=0.0, z=0.0, turn=0.0, k=1.0):
        me = src[n].copy(); v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) * k; c_, s_ = math.cos(turn), math.sin(turn)
        q = bend(s + v[:, 0] * s_ + v[:, 1] * c_, x + v[:, 0] * c_ - v[:, 1] * s_, z + v[:, 2]); me.vertices.foreach_set('co', q.astype(np.float32).ravel()); me.update()
        o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); runs.setdefault(min(3, int(max(s, 0) // 13)), []).append(o)
    s, i = WALLS[0], 0
    while s < WALLS[1] - .1: put('Wall%d' % (i % 3), s); s += 4; i += 1
    for i in range(int((WALLS[1] - WALLS[0]) / 2) + 1): put('Frame%d' % (i % 2), WALLS[0] + 2 * i)
    for i in range(int((RAILS[1] - RAILS[0]) / 2)): put('Track', RAILS[0] + 2 * i)
    for s in np.arange(6.2, 47, 3.1):
        f = s % 2; kind = 'Roots' if s < 34 else 'Drips'; put(kind, s - f + 1.25 + R.uniform(-.2, .2), R.uniform(-.45, .45), HT - .02, R.uniform(-.4, .4))
        side = R.choice((-1, 1)); put('Rubble', s + .4, side * 1.22, .05, 0 if side > 0 else pi, R.uniform(.7, 1.0))
    roots = []
    for k, obs in sorted(runs.items()): only(*obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = 'Tunnel_%d' % k; roots.append(o)
    for o in got.values(): bpy.data.objects.remove(o)
    f = os.path.join(HERE, '..', '..', 'godot', 'data', 'cellar_tunnel.json')
    json.dump({'about': 'The way of the cellar tunnel, every %s m along it, in the inn\'s space (x, y of the floor, z). Written by cabin-keeper/blender/build_clay_tunnel.py.' % STEP, 'step': STEP, 'walls': WALLS, 'rails': RAILS,
        'half_width': HW, 'height': HT, 'points': [[round(float(a), 3), round(float(c), 3), round(float(-b), 3)] for a, b, c in PP]}, open(f, 'w'), separators=(',', ':')); print('WAY %.1f m, %d points' % (SS[-1], len(SS)))
    return roots


# ================================================================ the rocks it comes out of
MOUTH = -5.95   # the curtain's middle along Y
SPRING = ((-52.15, .9, 10.15), (-52.25, -.5, 9.78), (-51.75, -2.0, 9.50), (-51.95, -3.4, 9.40), (-51.95, -4.6, 9.28))   # out of the cleft, over the flat of the rock and to the lip
def bed(x, y, z, w, h):   # a flat worm along it
    e = np.full(x.shape, 9.0)
    for p, q in zip(SPRING, SPRING[1:]): t = np.clip((y - p[1]) / (q[1] - p[1]), 0, 1); e = np.minimum(e, np.maximum(np.hypot((x - p[0] - (q[0] - p[0]) * t) / w, (z - p[2] - (q[2] - p[2]) * t) / h) - 1, np.maximum(y - p[1], q[1] - y) / h) * h)
    return e
def mound(x, y, z):   # a step of cliff with the falls down its face, two lower shoulders, and the hill behind that it breaks out of
    d = smin(ell(x, y, z, (-50.7, 1.4, 2.2), (5.2, 6.2, 6.6)), ell(x, y, z, (-45.4, 7.4, .2), (5.4, 4.0, 3.5)), 1.2)
    for c, h, r, k in (((-51.5, -2.5, 4.4), (3.0, 2.75, 4.75), .7, .9), ((-52.0, -4.5, 8.55), (2.3, 1.35, .62), .35, .35),   # the face, and the lip the water ran over
                       ((-47.2, -2.5, 3.2), (1.75, 2.45, 3.5), .6, .5), ((-48.9, -4.45, 5.55), (1.75, 1.45, .58), .32, .3),   # the right shoulder, and the ledge over the way in
                       ((-55.7, -2.0, 3.1), (1.6, 2.7, 3.3), .6, .5), ((-44.5, -1.6, 1.9), (1.5, 2.3, 2.5), .55, .5), ((-57.3, -.6, 1.9), (1.2, 2.2, 2.4), .5, .5),
                       ((-54.0, .5, 9.2), (1.35, 1.7, 1.75), .55, .5), ((-50.2, .7, 8.9), (1.45, 1.7, 1.55), .55, .5), ((-52.0, 2.3, 8.9), (2.3, 1.3, 2.0), .6, .5)):   # and the rocks the spring comes out between
        d = smin(d, rbox(x, y, z, c, h, r), k)
    d = smin(d, ell(x, y, z, (-47.9, 2.6, 2.4), (2.6, 2.4, 3.4)), .8)
    d = d - ss(y, .5, 3.0) * (.42 * noise(x, y, z * .6, .55) + .20 * noise(x + 9, y, z, 1.25))   # blown into folds, never an egg
    for c, h, r in (((-52.6, 5.6, 5.3), (1.5, 1.1, 1.5), .35), ((-48.3, 5.2, 4.6), (1.3, 1.0, 1.25), .35), ((-54.6, 4.0, 4.2), (1.2, 1.5, 1.7), .4), ((-46.2, 8.6, 2.7), (1.5, 1.0, 1.15), .35), ((-50.4, 7.2, 3.1), (1.2, .9, 1.1), .3), ((-43.2, 7.0, 2.2), (1.1, 1.3, 1.1), .3)):
        d = smin(d, rbox(x, y, z, c, h, r), .30)   # ledges of the same rock standing out of it
    return smax(d, -bed(x, y, z, .62, .34), .30)
def cave(x, y, z):   # the air in it
    s, q = near(x, y); w = ss(s, 49.3, 53.5); f = np.interp(s, SS, PP[:, 2]); built = s < WALLS[1]; hw = np.where(built, HW + .20, 1.34 + .78 * w); ht = np.where(built, HT + .20, 2.20 + .72 * w); u = z - f
    return smax(smax(q - hw, u - ht, 1.3), -(u + np.where(built, .22, 0)), .06), s
BLOCK = (3.3, 3.0, 2.0)
def snowy_(x, y, z):   # where snow lies on it, thick and smooth: 0 .. 1
    up = (mound(x, y, z + .12) - mound(x, y, z - .12)) / .24; return ss(up + .16 * noise(x, y, z * 0, .8) + .08 * noise(x, y, z, 2.1), .50, .68)
def skin(x, y, z): w = snowy_(x, y, z); return mound(x, y, z) + (1 - w) * (K.carve(x, y, z, BLOCK, .42, .16, 4) + K.carve(x + 7, y, z, (1.1, 1.1, .55), .09, .03, 9) + .05 * noise(x, y, z, 2.7)) - w * (.20 + .05 * noise(x, y, z * 0, 1.3))
def rock(x, y, z):
    a, s = cave(x, y, z); m = mound(x, y, z); inside = ss(-m, .3, 1.1); d = skin(x, y, z)
    return smax(d, -a + inside * np.where(s > WALLS[1], K.carve(x, y, z, (.8, .8, .6), .09, .10, 6), 0) * ss(z - np.interp(s, SS, PP[:, 2]), .1, .5), .10) * .8
@prop('falls', 'Falls_rocks', .060)
def rocks(p):
    c = p.part('Rocks', 64000); B = (-59.2, -39.6, -7.0, 12, -.8, 11.6)
    def col(x, y, z):
        a, s = cave(x, y, z); inn = ss(-mound(x, y, z), .45, .95); e, r0 = K.cells(x + .18 * BLOCK[0] * noise(x, y, z, 1.7 / BLOCK[0]), y - .18 * BLOCK[0] * noise(x, y, z, 1.7 / BLOCK[0]), z + .09 * BLOCK[0] * noise(x, y, z, 1.7 / BLOCK[0]), BLOCK, 4); w = snowy_(x, y, z)
        up = (skin(x, y, z + .06) - skin(x, y, z - .06)) / .12; out = mix(mix(paint(len(x), K.ROCK), K.ROCKD, .60 * ss(r0, .45, 1)), K.ROCKL, .6 * ss(r0, .4, 0)); out = mix(out, 0x6E625A, .35 * ss(noise(x, y, z, 1.9), .1, .9)) * stone_tone_(x * .7, y * .7, z * 1.6, 1.3)[:, None]; out = mix(out, K.ROCKD, .5 * (1 - ss(e, 0, .4)))
        out = mix(out, K.SNOWC, np.maximum(w, .92 * ss(up, .62, .80))); out = mix(out, K.SNOWB, .45 * (w > .5) * ss(noise(x, y, z, 1.2), .2, 1))
        j, r = K.cells(x, y, z, (.8, .8, .6), 6); q = mix(mix(lumpy(0x7A7478, 0x524C50, .6, 5)(x, y, z), 0x989296, .6 * ss(r, .4, 0)), 0x3A3436, .6 * (1 - ss(j, 0, .5))); u = z - np.interp(s, SS, PP[:, 2])
        q = mix(q, 0x6A5544, .8 * (1 - ss(u, .05, .22))); frost = ss(s, 51.5, 57) * ss(noise(x, y, z, 2.6) + .5 * noise(x, y, z, 9), -.5, .5); q = mix(q, 0xC9E2EE, .8 * frost)
        return out * (1 - inn)[:, None] + q * inn[:, None]
    c.P(rock, col, B, .01)
    R = random_.Random(6); w = p.part('Drifts', 7000)   # wind-blown snow round its foot; the yard's own snow takes over from it
    for x, y, z, rx, ry, rz in ((-53.9, -5.3, 1.75, 1.1, .9, .55), (-58.2, -.2, 2.2, 1.7, 3.2, .75), (-56.4, 5.4, 1.6, 2.6, 2.4, .95), (-50.0, 8.6, .9, 3.4, 1.8, .9), (-44.6, 11.0, .6, 4.2, 1.5, .8), (-40.6, 8.0, .6, 1.7, 2.8, .75), (-43.4, 2.6, .9, 2.4, 2.2, .8), (-43.2, -2.4, 1.5, 1.6, 2.4, .7), (-46.0, -5.3, 1.80, 2.1, 1.2, .60), (-56.0, -5.0, 2.0, 2.1, 1.5, .65)):
        w.P(lambda a, b, e, c_=(x, y, z), r_=(rx, ry, rz): smax(ell(a, b, e, c_, r_) - .05 * noise(a, b, e, 1.7), .14 - cave(a, b, e)[0], .05), lambda a, b, e: mix(paint(len(a), K.SNOWC), K.SNOWB, .35 * ss(noise(a, b, e, 1.1), 0, 1)), (x - rx, x + rx, y - ry, y + ry, z - rz, z + rz), .5)   # never into the tunnel
    b = p.part('Buffer', 1500, .010)   # the end of the rails, and ties under it
    l = 54.35; q = lambda u, v, h: tuple(bend(np.array([l + v]), np.array([u]), np.array([h]))[0])
    for s in (-1, 1): b.rod(q(s * .34, .12, -.1), q(s * .34, .12, .66), .070, timber(2), k=.006); b.rod(q(s * .34, .75, -.05), q(s * .34, .18, .52), .050, timber(2), k=.006)
    b.rod(q(-.56, .0, .50), q(.56, .0, .50), .105, lumpy(0x8E3A30, 0x5E2620, .5, 20), k=.008)


# ================================================================ the frozen waterfall
# Three steps of it. At each the water spilled over a ledge and froze into a fat roll, and under every roll hang its icicles. Its colour here is how the ice lies:
# deep and blue in the folds, milky on what stands out, white with spray at the foot. shaders/ice_falls.gdshader gives it its depth.
DEEP = 0x3F86AE
def h1(j, k, seed): return np.modf(np.abs(np.sin(j * 127.1 + k * 74.7 + seed * 13.3) * 43758.5453))[0]
def flutes(x, y, z, sp, y0, r0, r1, seed, top=None, drop=None, k=.07):   # columns side by side, one a cell, each its own; with `drop` they hang from `top` and taper off, so long
    e = np.full(x.shape, 9.0); i = np.floor(x / sp)
    for n in (-1, 0, 1):
        j = i + n; a, b, c = h1(j, 1, seed), h1(j, 2, seed), h1(j, 3, seed); cx = (j + .5 + .55 * (a - .5)) * sp + .05 * np.sin(z * 1.5 + b * 9); r = r0 + (r1 - r0) * c
        r = r * (1 + .15 * np.sin(z * (2.6 + 2 * a) + b * 17) + .07 * np.sin(z * (8 + 4 * b) + a * 11)); d = np.hypot(x - cx, (y - y0 - .16 * (b - .5)) * .9)
        if drop is not None: foot = top - drop[0] - (drop[1] - drop[0]) * h1(j, 4, seed) ** 1.6; t = (z - foot) / (top - foot); r = r * np.clip(t, 0, 1) ** .75; d = np.maximum(d - r, (foot - z) * .7)
        else: d = d - r
        e = smin(e, d, k)
    return e
ROLLS = ((-53.75, -50.9, 7.15, .50), (-52.55, -49.85, 5.35, .46), (-53.95, -51.55, 3.75, .44))   # from, to, how high, how fat
def icefall(x, y, z):
    left, right = -53.95 + .18 * np.sin(z * 1.3), -50.02 - .10 * np.sin(z * 1.9 + 1) + .05 * np.sin(z * 5)
    bow = MOUTH + .16 * np.sin(x * 1.9 + 1) + .10 * np.sin(x * 4.3) + .28 * ss(z, 5.2, 8.6)   # the sheet leans back to the lip
    e = smax(np.abs(y - bow - .20) - .17, np.maximum(left - x, x - right) + .12, .12)   # the sheet behind, then its flutes, wide and narrow
    e = smin(e, smax(flutes(x, y, z, .43, bow + .02, .15, .27, 3), np.maximum(left - x, x - right), .14), .10)
    e = smin(e, smax(flutes(x, y, z, .19, bow - .12, .045, .115, 8), np.maximum(left - x, x - right) + .05, .08), .06)
    for i, (x0, x1, h, f) in enumerate(ROLLS):
        u = np.clip((x - x0) / (x1 - x0), 0, 1); m = ss(u, 0, .16) * ss(u, 1, .84); hh = h + .14 * np.sin(x * 2.7 + i * 2) - .25 * (1 - m); yy = bow - .10 - .16 * m
        body = np.hypot((y - yy) / 1.0, (z - hh) * np.where(z > hh, 1.0, .62)) - f * (.35 + .65 * m) * (1 + .10 * np.sin(x * 9 + i) + .06 * np.sin(x * 17 + z * 5)) - .035 * noise(x, y, z, 5.5)   # knobbly, like candle wax
        e = smin(e, smax(body, np.maximum(x0 - x, x - x1), .25), .16)
        e = smin(e, smax(flutes(x, y, z, .17, yy - f * .42, .05, .095, 20 + i, hh + .05, (.45, 1.75)), np.maximum(x0 + .1 - x, x - x1 + .1) + 0, .05), .06)
        e = smin(e, smax(flutes(x, y, z, .31, yy - f * .30, .08, .15, 30 + i, hh, (.8, 2.3)), np.maximum(x0 + .15 - x, x - x1 + .15), .05), .08)
    for px, r, o in ((-53.35, .25, 0), (-52.3, .31, 2), (-51.35, .22, 4), (-50.45, .27, 1)):   # four pillars standing free before it, thick at both ends
        cx, cy = px + .07 * np.sin(z * 1.1 + o), bow - .36 - .05 * np.sin(z * 1.7 + o); w = r * (.80 + .75 * (1 - ss(z, 1.8, 3.1)) + .35 * ss(z, 6.0, 8.0) + .10 * np.sin(z * 4.1 + o))
        ang = np.arctan2(y - cy, x - cx); e = smin(e, smax(np.hypot(x - cx, y - cy) - w * (1 + .10 * np.sin(ang * 7 + z * .8 + o)), z - 8.5, .2), .14)
    e = smax(e, z - 9.12 - .10 * np.sin(x * 3.1) - .06 * np.sin(x * 7.3) - .30 * (y - bow), .55)   # rounded off where it comes over
    for i in range(12):   # over the lip, and back along the bed it came by
        a = -53.7 + 3.5 * i / 11; e = smin(e, cap(x, y, z, (a, MOUTH + .02 + .05 * math.sin(i * 3), 8.75), (a + .1, MOUTH + 2.6, 9.42 + .05 * math.sin(i * 2)), .30 + .05 * math.sin(i * 5), .22), .22)
    for a, b, r, q in ((-53.3, -.25, .80, .62), (-52.3, -.55, .95, .85), (-51.2, -.30, .85, .70), (-50.55, -.15, .62, .52), (-51.8, -.95, .80, .40)):   # the cone of spray ice at its foot, in frozen splashes
        e = smin(e, ell(x, y, z, (a, MOUTH + b, 1.85), (r, r * .82, q)) - .05 * noise(x, y, z, 3.1) - .022 * noise(x, y, z, 8.5), .22)
    return (e - .010 * noise(x, y, z * .45, 12) - .012 * soft_noise(x * 9, y * 9, z * 1.3)) * .8
def blue(x, y, z): q = mix(mix(paint(len(x), ICE), ICE_D, .75 * ss(soft_noise(x * 2.2, y * 2.2, z * .7), -.1, 1.1)), FROST, .9 * ss(soft_noise(x * 5 + 3, y * 5, z * 1.1), .25, 1.1)); return q
def iced(x, y, z):
    o = .11; fold = (icefall(x, y - o, z) + .8 * o) / o; q = blue(x, y, z)   # how much ice stands before it: 0 out in the open, 1 down in a fold
    wide = (icefall(x - .09, y, z) + icefall(x + .09, y, z)) / .18; q = mix(q, DEEP, .60 * ss(-wide, -.1, .9)); q = mix(q, FROST, .80 * ss(wide, .05, .7) + .3 * ss(-fold, 0, .5)); q = mix(q, 0xF2F8FC, .8 * ss(soft_noise(x * 7, y * 7, z * .55) + .5 * soft_noise(x * 2.1, y * 2, z * .8), .30, .95))   # white runs of it, and white patches
    up = (icefall(x, y, z + .05) - icefall(x, y, z - .05)) / .08; q = mix(q, 0xF2F8FC, .97 * ss(up + .25 * noise(x, y, z, 6), .22, .60))   # snow on its rolls
    return mix(q, 0xEAF4F9, .85 * (1 - ss(z + .25 * noise(x, y, z, 3), 2.0, 3.0)))
@prop('icefall', 'Falls_ice', .021)
def curtain(p):
    R = random_.Random(21); c = p.part('Curtain', 52000); c.P(icefall, iced, (-54.6, -49.5, MOUTH - 1.9, MOUTH + 2.9, 1.5, 9.85), .01)
    f = p.part('Fringe', 34000, .012)   # icicles one by one: under the lip, the ledge over the way in, and the shoulders. Each crooked in its own way
    for x0, x1, y, h, n, lo, hi in ((-54.2, -49.8, MOUTH + .02, 8.15, 30, .25, 1.1), (-50.2, -47.2, MOUTH - .02, 5.12, 27, .16, .78), (-50.1, -47.3, MOUTH + .30, 5.10, 15, .2, .62), (-48.8, -45.6, -5.02, 6.1, 15, .15, .6), (-57.1, -54.2, -4.8, 5.8, 15, .15, .65)):
        for i in range(n):
            x = x0 + (x1 - x0) * (i + .5 + R.uniform(-.4, .4)) / n; L = lo + (hi - lo) * R.random() ** 1.8; r = .026 + .032 * L + R.uniform(0, .012); a, b = R.uniform(-.03, .03), R.uniform(-.03, .03); yy = y + R.uniform(-.07, .07)
            f.line([(x, yy, h + .22), (x + a * .4, yy + b * .4, h - L * .4), (x + a, yy + b, h - L)], r, blue, .005, .004)
    for i, (x0, x1, h, w) in enumerate(ROLLS + ((-53.5, -50.3, 8.45, .30),)):   # and a thick row under every roll of it, the long ones between the short
        n = int((x1 - x0) / .075)
        for j in range(n):
            x = x0 + .12 + (x1 - x0 - .24) * (j + R.uniform(.1, .9)) / n; yy = MOUTH + .16 * math.sin(x * 1.9 + 1) + .10 * math.sin(x * 4.3) + .28 * float(ss(h, 5.2, 8.6)) - .26 - w * .62 + R.uniform(-.07, .10); L = .22 + 1.15 * R.random() ** 2.2; hh = h + .14 * math.sin(x * 2.7 + i * 2) - .10
            if float(icefall(*(np.array([v]) for v in (x, yy + .12, hh + .02)))[0]) > -.03: continue   # no ice there to hang from
            f.line([(x, yy + .42, hh + .10), (x, yy + .10, hh + .03), (x + R.uniform(-.015, .015), yy, hh - L * .35), (x + R.uniform(-.03, .03), yy + R.uniform(-.02, .02), hh - L)], .024 + .030 * L + R.uniform(0, .014), blue, .005, .012)
    for k, (x0, n) in enumerate(((-49.98, 8), (-49.20, 8))):   # thin ones that close the way round its end, until somebody goes through
        q = p.part('Thin%d' % k, 3400, .012)
        for i in range(n): x = x0 + .104 * i; y = MOUTH + .45 + R.uniform(-.14, .14); z = R.choice((1.95, 1.95, 2.3, 2.9, 3.4)); q.line([(x, y, 5.15), (x + R.uniform(-.03, .03), y, 3.9), (x + R.uniform(-.02, .02), y, z)], R.uniform(.060, .100), blue, .050 if z < 2 else .008, .006)

@prop('spring', 'Falls_spring', .024)
def spring(p):   # the stream above, frozen as it ran: sheet over sheet of it, out of the cleft and to the lip
    def d(x, y, z): return (smin(bed(x, y, z + .10, .74, .26), bed(x + .18 * np.sin(y * 2.1), y, z + .02, .42, .25), .15) - .05 * noise(x, y, z, 2.6) - .018 * noise(x, y * .5, z, 9)) * .7
    p.part('Spring', 7000).P(d, lambda x, y, z: mix(blue(x, y, z), 0xEFF6FB, .75 * ss(noise(x, y, z * 0, 1.7) + .4 * noise(x, y, z, 7), .1, .7)), (-53.3, -50.7, -4.8, 1.0, 8.7, 10.6), .01)
    f = p.part('SpringFringe', 2600, .010); R = random_.Random(5)
    for i in range(13): x = -52.75 + 1.1 * i / 12 + R.uniform(-.03, .03); f.line([(x, .55, 10.75), (x, .53, 10.5), (x + R.uniform(-.02, .02), .52, 10.42 - .35 * R.random())], R.uniform(.025, .045), blue, .006, .004)   # in the mouth of the cleft

@prop('icefall', 'Ice_shard', .006)
def shard(p):
    for i, (L, r) in enumerate(((.30, .045), (.17, .036), (.11, .050))): p.part('Shard%d' % i, 120).rod((-L / 2, 0, 0), (L / 2, 0, 0), r, lumpy(0xC8E6F2, 0x8CC0DA, .5, 20), r * .35)

@prop('icefall', 'Ice_lantern', .004)
def icelamp(p):   # Ada's: a pail of ice turned out whole, pine sprigs frozen in its wall, a candle in the hollow
    c = p.part('IceLamp', 2600); 
    def sprig(x, y, z):   # five sprigs of fir standing in the wall: a stem and its needles
        u = (np.arctan2(y, x) / tau * 5) % 1 - .5; u = u * .155; v = z - .045; n = np.abs(np.abs(u) * 1.1 - ((-v) % .017)) < .0032; return np.maximum(np.abs(u) < .0028, n * (np.abs(u) < .034 * (1 - v / .165))) * (v > 0) * (v < .160)
    def berry(x, y, z): u = ((np.arctan2(y, x) / tau * 5) % 1) * .155; return np.hypot(u - .1555 * .999 * (u > .077), z - .075) < .009
    c.P(lambda x, y, z: smax(smax(np.hypot(x, y) - .118 - .012 * (z / .27) - .003 * noise(x, y, z, 30), np.abs(z - .135) - .135, .022), -smax(np.hypot(x, y) - .078, .045 - z, .012), .010), lambda x, y, z: mix(mix(lumpy(0xCDE9F4, 0x8FC4DE, .5, 16)(x, y, z), 0x3E6B4E, .85 * sprig(x, y, z)), 0xF4FBFF, .7 * ss(z, .24, .27)), (-.15, .15, -.15, .15, 0, .28), .002)
    for i in range(7): a = i * tau / 7; c.ball((.150 * math.cos(a), .150 * math.sin(a), .006), (.060, .055, .024), lambda x, y, z: paint(len(x), K.SNOWC), .02)
    q = p.part('IceCandle', 300); q.cyl((0, 0, .04), .026, .085, lumpy(0xF3E6C8, 0xDCC698, .4, 50), .008); q.rod((0, 0, .125), (0, 0, .138), .0025, 0x2A211C)
    q.P(lambda x, y, z: np.hypot(np.hypot(x, y) * (1 + 14 * np.maximum(z - .156, 0)), (z - .158) * .55) - .0105, 0xFFC35A, (-.02, .02, -.02, .02, .135, .182), .001)


# ================================================================ the pump cart: it runs along Y, the same both ways
@prop('cart', 'Cart', .0055)
def cart(p):
    c = p.part('CartBody', 9000); red = grain(0x9A3B2E, 0x662219, 1, 90, .5); WR, AX = .155, .62
    for i in range(7): c.box((-.405 + .135 * i, 0, .375), (.128, 2.10, .040), grain(*((0x8A5F3C, 0x553621), (0x7C5335, 0x4B2F1D), (0x966A44, 0x5E3D25))[i % 3], 1, 90, .6), .009, .002, .002)
    for s in (-1, 1): c.box((s * .43, 0, .285), (.085, 2.14, .095), red, .014); c.box((0, s * 1.05, .285), (.94, .075, .110), red, .014); c.box((s * .30, s * 0 + 0, .20), (.07, 1.55, .09), timber(1), .010)
    for e in (-1, 1):   # seats: a plank on two blocks, a folded blanket; a bumper; a stirrup step
        c.box((0, e * .90, .415), (.70, .26, .20), timber(0), .014); c.box((0, e * .90, .615), (.80, .33, .045), oak(0), .014)
        c.box((0, e * .90, .655), (.62, .29, .045), check((0x8E3530, 0x3F6076)[e > 0], 0xE8D9BC, .055, (0, 1)), .020, .004, .004); c.box((0, e * 1.115, .30), (.50, .060, .085), lumpy(0x3A3634, 0x24201F, .6, 30), .022)
        for s in (-1, 1): c.ball((s * .40, e * 1.092, .335), (.016, .012, .016), BRASS_)
    for e in (-1, 1):   # the frame the lever rocks in
        for s in (-1, 1): c.rod((s * .17, e * .26, .40), (s * .095, e * .025, 1.14), .027, lumpy(0x3F4A3E, 0x283028, .5, 40), k=.004)
    c.rod((-.15, 0, 1.14), (.15, 0, 1.14), .024, IRON_); [c.ball((s * .15, 0, 1.14), .036, BRASS_) for s in (-1, 1)]; c.box((0, 0, .395), (.46, .66, .030), IRON_, .006)
    for s in (-1, 1): c.rod((s * .37, -s * 1.0, .40), (s * .37, -s * 1.0, 1.02), .016, IRON_); c.line([(s * .37, -s * 1.0, 1.02), (s * .37, -s * 1.03, 1.10), (s * .37, -s * 1.10, 1.10)], .013, IRON_); p.node('Lamp%d' % (s > 0), (s * .37, -s * 1.10, 1.085))
    c.box((-.25, .50, .415), (.24, .30, .15), grain(0x52664E, 0x35442F, 1), .010); c.box((-.25, .50, .565), (.26, .32, .022), grain(0x52664E, 0x35442F, 1), .008)   # a tool box
    k = p.part('Pump', 1900, pivot=('PumpPivot', (0, 0, 1.14)))   # the lever: two bars to hold
    k.box((0, 0, 1.115), (.060, .74, .055), red, .014); k.cyl((0, 0, 1.11), .045, .070, IRON_, .008)
    for e in (-1, 1): k.rod((0, e * .36, 1.145), (0, e * .36, 1.195), .024, IRON_); k.rod((-.27, e * .36, 1.20), (.27, e * .36, 1.20), .0190, oak(0)); [k.ball((s * .275, e * .36, 1.20), .025, BRASS_) for s in (-1, 1)]
    k.rod((0, .14, 1.13), (0, .14, .50), .016, IRON_)
    for i, y in enumerate((-AX, AX)):
        w = p.part('Wheels%d' % i, 1700, pivot=('Axle%d' % i, (0, y, WR + .002))); w.rod((-.42, y, WR), (.42, y, WR), .024, IRON_)
        for s in (-1, 1):
            w.P(lambda x, a, z, s=s, y=y: (lambda q, u: np.minimum(smax(np.abs(q - WR + .018) - .018, np.abs(u) - .030, .004), np.minimum(smax(np.abs(q - WR - .004) - .020, np.abs(u + .030) - .007, .003), smax(q - .045, np.abs(u) - .034, .006))))(np.hypot(a - y, z - WR), (x - s * .34) * s), lambda x, a, z, y=y: mix(lumpy(0x4A4442, 0x2C2827, .6, 50)(x, a, z), 0xA9A6A0, .7 * bump(np.hypot(a - y, z - WR), WR, .004)), (s * .34 - .06, s * .34 + .06, y - WR - .03, y + WR + .03, -.03, 2 * WR + .03), .003)
            for a in range(6): t = a * tau / 6; w.rod((s * .34, y, WR), (s * .34, y + math.cos(t) * (WR - .02), WR + math.sin(t) * (WR - .02)), .0135, IRON_)

@prop('cart', 'Ada_trunk', .0042)
def trunk(p):   # its front to -Y; the lid lifts from the back
    W, D, H = .88, .50, .40; hide = lambda x, y, z: mix(lumpy(0x5B6B4E, 0x3A4633, .5, 26)(x, y, z), 0x8A7A58, .35 * ss(noise(x, y, z, 9), .4, .9)); band = oak
    c = p.part('TrunkBox', 4200); c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, H / 2 + .02), (W / 2, D / 2, H / 2), .014), -rbox(x, y, z, (0, 0, H / 2 + .09), (W / 2 - .022, D / 2 - .022, H / 2), .008), .004), hide, (-W / 2, W / 2, -D / 2, D / 2, 0, H + .03), .002)
    for x in (-.30, .30): c.box((x, 0, .015), (.055, D + .022, H), band(2), .008)
    for s in (-1, 1): c.box((0, s * (D / 2 + .002), .02), (W + .012, .020, .045), band(0), .006); [c.box((t * (W / 2 - .012), s * (D / 2 - .012), .012), (.060, .060, .075), BRASS_, .010) for t in (-1, 1)]; c.line([(s * (W / 2 + .004), -.09, .27), (s * (W / 2 + .040), -.06, .235), (s * (W / 2 + .040), .06, .235), (s * (W / 2 + .004), .09, .27)], .011, lumpy(0x7A4A30, 0x50301E, .5, 50))
    for x in (-.17, .17): c.box((x, -D / 2 - .008, H - .085), (.052, .018, .085), BRASS_, .006)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .20), (W / 2 - .024, D / 2 - .024, .012), .006) - .012 * noise(x, y, z * 0, 22), lumpy(0xD8C6A0, 0xA8946C, .5, 60), (-W / 2, W / 2, -D / 2, D / 2, .16, .24), .003)   # straw
    l = p.part('TrunkLid', 2600, pivot=('TrunkHinge', (0, D / 2, H + .022))); z0 = H + .022
    l.P(lambda x, y, z: smax(smax(np.hypot(y, (z - z0) * 1.75) - D / 2, np.abs(x) - W / 2, .016), -smax(smax(np.hypot(y, (z - z0) * 1.75) - D / 2 + .022, np.abs(x) - W / 2 + .022, .01), z - z0 - .2, .01), .004) if True else 0, hide, (-W / 2, W / 2, -D / 2, D / 2, z0, z0 + .16), .002)
    for x in (-.30, .30): l.P(lambda a, y, z, x=x: smax(np.abs(np.hypot(y, (z - z0) * 1.75) - D / 2 - .004) - .012, np.abs(a - x) - .0275, .005), band(1), (x - .03, x + .03, -D / 2 - .02, D / 2 + .02, z0, z0 + .17), .002)
    for x in (-.17, .17): l.box((x, -D / 2 - .012, z0 - .030), (.040, .012, .075), BRASS_, .004)
    with l.at((0, -D / 2 - .004, z0 + .050)): l.box((0, -.002, -.018), (.13, .012, .034), BRASS_, .004)

@prop('cart', 'Ada_photo', .0020)
def photo(p):   # the frame her photograph hangs in: the picture itself is the game's (PhotoAt, .36 by .27)
    c = p.part('PhotoFrame', 2600); picture_frame(c, .36, .27, .046, .030); c.box((0, .004, -.155), (.40, .008, .31), lumpy(0xE9DCC0, 0xCDB98F, .3, 40), .002); hang_cord(c, .30, .165, .27); p.node('PhotoAt', (0, -.002, 0))


# ================================================================ build
def thin_backs(sculpt_):   # what nobody sees is gone before the bake, so what is seen has the map to itself
    def f(c):
        o = sculpt_(c); low = o['low']; n = c.name.rpartition('|')[2]
        if n.startswith('Wall'): cull(o, lambda q, nn: (hollow(q[:, 0], q[:, 2] + low) > .17) | (q[:, 2] + low < -.03) | (q[:, 1] < .001) & (nn[:, 1] < -.7) | (q[:, 1] > 3.999) & (nn[:, 1] > .7))
        elif n == 'Rocks':
            def hid(q, nn):
                x, y, z = q[:, 0], q[:, 1], q[:, 2] + low; a, s = cave(x, y, z); return (z < -.70) | (s < WALLS[1] - .15) & (a > -.3) & (a < .45) & (mound(x, y, z) < -.25) | (z < .15) & (mound(x, y, z) < .6) & (s < 44)
            cull(o, hid)
        elif n == 'Drifts': cull(o, lambda q, nn: nn[:, 2] < -.15)
        return o
    return f
def build_way():
    t0, props = build_clay_props.make('tunnel'); cs = [c for p in props for c in p.parts.values()]; his = [build_clay_props.sculpt(c) for c in cs]; print('  sculpted, %.0f s' % (time.time() - t0), flush=True); low = [o['low'] for o in his]
    los = bake(his, [c.tris for c in cs], RES['tunnel'], 'Tunnel', .012)
    for c, l in zip(cs, low): los[c.name].data.transform(Matrix.Translation((0, 0, l)))
    keep = lay(los); only(*keep); f = os.path.join(OUT, 'clay_tunnel.glb')
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('CLAY tunnel: %d triangles, %.0f s' % (sum(len(o.data.polygons) for o in keep), time.time() - t0), flush=True)


if __name__ == '__main__':
    import build_clay_props; from clay_front import cull; from mathutils import Matrix; build_clay_props.sculpt = thin_backs(build_clay_props.sculpt)
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: bpy.ops.wm.read_factory_settings(use_empty=True); build_way() if k == 'tunnel' else build(k)
