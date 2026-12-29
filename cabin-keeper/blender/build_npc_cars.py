"""
The other people's cars (2.0; remodelled 2026-12-23, Kevin: "completely remodel the npc cars ... put love into it"): guests' cars at
the inn (guest_car.gd), oncoming cars on the mountain road (road_traffic.gd), the town's traffic. Four kinds on one footprint, their
shapes and what they carry in npc_car_kinds.py: npc_wagon, npc_sedan, npc_pickup, npc_hatch.

  blender.exe -b --factory-startup --python build_npc_cars.py -- <out_dir> [--only wagon,sedan] [--draft] [--preview <dir>]

Panels are solids (car_kit.py) with real openings, so there is a cabin to see through the glass. Writes one .glb a kind (glTF Y up), front
toward Blender +Y (Godot -Z); --draft only previews. What guest_car.gd / road_traffic.gd / car.gd look for:
  WheelFL/FR/BL/BR  pivots at the wheel centres (x +-.80, y +-1.30, z .34; tyre radius .34). The taxi's rear axle is 40 cm further back.
  DoorL / DoorR     hinge pivots on each front door's front edge (y .15); the door runs back to about y -.80 (the taxi's to -.64).
  DoorBL / DoorBR   the taxi only: the same for its back doors, hinged at y -.685.
  DriverOut         where the driver steps out. SeatL / SeatR: the front seats, at the top of the cushion.
  Materials         CarPaint (the game repaints it), Headlight, Taillight. Lamps about (+-.65, 2.0, .72).
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
bpy.ops.wm.read_homefile(use_empty=True)
from car_kit import *
import clay_kit as ck
from clay_kit import Clay, mix, paint as flat
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[0] if A and not A[0].startswith('--') else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
arg = lambda k: A[A.index(k) + 1] if k in A else None
ONLY, PREVIEW, DRAFT = arg('--only'), arg('--preview'), '--draft' in A
VOX = .009 if DRAFT else .005
WX, WY, WR = .80, 1.30, .34
RUBBER, DARK, SNOW, PLATE, INK, AMBER = 0x201F20, 0x121213, 0xEEF2F8, 0xF2E9D0, 0x2A3B5C, 0xE8902A
HINGE = .15

class Car:
    def __init__(s, name, **k):
        s.name, s.k = name, k; s.belt, s.top = k['belt'], k['top']; s.parts = {'Body': [], 'DoorL': [], 'DoorR': [], 'DoorBL': [], 'DoorBR': []}; g = k['glass']; s.rdoor = Out(soft(k['rdoor'], .05)) if 'rdoor' in k else None   # a back door, its window the first of `side`
        both = lambda p: [(-u, v) for u, v in reversed(p)] + p   # a section or a screen: right half given
        s.side, s.plan, s.sec = Out(soft(k['side'], .09)), Out(soft(mirror(k['plan']), .16)), Out(soft(both(k['sec']), .07))
        s.wings = [(Out(soft(p, .16)), xc, hw, r) for p, xc, hw, r in k['wings']]
        s.gs, s.gc, s.ym = Out(soft(k['green'], .10)), Out(soft(both(k['gsec']), .12)), k.get('ym', -.4)
        s.door, s.dwin, s.swin = Out(soft(k['door'], .055)), Out(soft(g['door'], .035)), [Out(soft(p, .035)) for p in g.get('side', [])]
        s.fwin, s.rwin = Out(soft(both(g['front']), .05)), Out(soft(both(g['rear']), .05))
        s.grille = Out(soft(k['grille'], k.get('grille_r', .05))); s.ry = k.get('axle', -WY)   # where the rear axle is
    # ---- the outside of the car
    def outer(s, x, y, z):
        ax = np.abs(x); k = s.k
        d = rmax(k.get('r', .07), s.side(y, z + k.get('crown', .035) * (ax / .8) ** 2), s.plan(y, x), s.sec(x, z))
        for o, xc, hw, r in s.wings:   # each wing's end domed, not cut off flat
            dome = k.get('dome', .15) * np.clip((ax - xc) / hw, -1.2, 1.2) ** 2; yw = y + dome * (ss(y, 1.45, 2.0) - ss(-y, -s.ry + .15, -s.ry + .70))
            d = rmin(k.get('blend', .07), d, rmax(r, o(yw, z), np.abs(ax - xc) - hw))
        yb = y + k.get('bow', .10) * (ax / .7) ** 2 * np.clip((y - s.ym) / .35, -1, 1)
        d = rmin(.035, d, rmax(k.get('gr', .10), s.gs(yb, z), s.gc(x, z)))
        for sy in (WY, s.ry):   # a rolled lip round each arch
            d = d - .015 * np.exp(-((np.hypot(y - sy, z - WR) - .437) / .017) ** 2) * ss(ax, .6, .72)
        return d
    def rr(s, y, z): return np.minimum(np.hypot(y - WY, z - WR), np.hypot(y - s.ry, z - WR))
    def cavity(s, x, y, z):
        arch = np.maximum(s.rr(y, z) - .44, .46 - np.abs(x))
        return np.maximum(rmax(.03, s.outer(x, y, z) + .032, .40 - z, y - .60, s.k['back'] - y), -arch)
    def holes(s, x, y, z):   # the windows
        ax = np.abs(x); h = np.maximum(s.dwin(y, z), .35 - ax)
        for w in s.swin: h = np.minimum(h, np.maximum(w(y, z), .35 - ax))
        return np.minimum(h, np.minimum(np.maximum(s.fwin(x, z), s.ym + .1 - y), np.maximum(s.rwin(x, z), y - s.ym + .1)))
    def shell(s, x, y, z):
        o = s.outer(x, y, z); ax = np.abs(x)
        d = np.maximum(o, -s.cavity(x, y, z)); d = np.maximum(d, -np.maximum(s.rr(y, z) - .405, .50 - ax)); d = rmax(.009, d, -np.maximum(s.door(y, z), .42 - ax))
        if s.rdoor: d = rmax(.009, d, -np.maximum(s.rdoor(y, z), .42 - ax))
        d = np.maximum(d, -s.holes(x, y, z))
        return np.maximum(d, -rmax(.01, s.grille(x, z), 1.5 - y, -(o + .06)))
    def leaf(s, x, y, z, back=False):   # a door
        door, win = (s.rdoor, s.swin[0]) if back else (s.door, s.dwin)
        o = s.outer(x, y, z); th = np.where(z < s.belt - .02, .065, .034); ax = np.abs(x)
        return np.maximum(rmax(.009, o, door(y, z) + .006, -(o + th)), np.maximum(.42 - ax, -np.maximum(win(y, z), .3 - ax)))
    def look(s, lining, deep=1):   # paint outside; the lining and the arches are trim
        def f(c, n, q):
            o = s.outer(*c.T); x, y, z = c.T; idx = np.zeros(len(c), int); qx, qy, qz = q.T
            salt = (1 - ss(qz + .05 * noise(qx, qy, qz, 14), .30, .62))[:, None] * .75; col = 1 - salt + np.array([.62, .57, .52]) * salt; col = np.broadcast_to(col, (len(c), 3)).copy()   # road salt along the sills
            m = (o < -.02) & ((n * grad(s.outer, c, .004)).sum(1) < -.4) & ((z < s.belt - .03) | (n[:, 2] < -.5) | s.lined) | (o < -.045) & (z < s.belt) & (deep > 0) | (o < -.006) & (z > s.belt) & (deep > 0) & s.lined; idx[m] = 1; col[m] = np.where((z[m] < .43)[:, None], rgb(0x3A332E), np.where((z[m] > s.belt)[:, None], rgb(0xD8CDB4), rgb(lining)))
            w = (s.rr(y, z) < .412) & (np.abs(x) < .87) & (o < -.006) | (z < .32) & (n[:, 2] < -.6); idx[w] = 1; col[w] = rgb(DARK)
            g = (y > 1.5) & (s.grille(x, z) < .003) & (o < -.008); idx[g] = 1; col[g] = rgb(DARK)
            return idx, col
        return f
    # ---- putting things on it
    def on_side(s, pts, sg): p = onto(s.outer, [(0, u, v) for u, v in pts], 0, sg, .25, 1.05); return p, grad(s.outer, p, .004)
    def on_end(s, pts, sg): p = onto(s.outer, [(u, 0, v) for u, v in pts], 1, sg, .1, max(2.2, .15 - s.k['tail_y'])); return p, grad(s.outer, p, .004)
    def on_top(s, pts): p = onto(s.outer, [(u, v, 0) for u, v in pts], 2, 1, .5, 1.9); return p, grad(s.outer, p, .004)
    def add(s, *o, to='Body'): s.parts[to] += [q for q in o if q]
    def band(s, where, pts, sg, w, h, m, col=None, to='Body', closed=True, step=.05):
        p, n = {'side': s.on_side, 'end': s.on_end, 'top': lambda a, _: s.on_top(a)}[where](dense(pts, step, closed), sg)
        s.add(sweep('Band', p, n, half_round(w, h), m, col, closed), to=to)

def grown(o, d):   # an outline, d further out
    P = np.asarray(o.pts); n = np.roll(P, -1, 0) - np.roll(P, 1, 0); n = np.stack([n[:, 1], -n[:, 0]], 1); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    return P + n * d * np.sign(((P - P.mean(0)) * n).sum())

# ---------------------------------------------------------------- a wheel, its outer face +X
def wheel(kind):
    w = .11; X = (1, 0, 0); O = (0, 0, 0)
    ps = [turn('Tyre', O, X, [(-w + .03, .18), (-w + .006, .20), (-w - .006, .255), (-w + .002, .305), (-w + .022, .328), (-.03, .334), (.03, .334), (w - .022, .328), (w - .002, .305), (w + .006, .255), (w - .006, .20), (w - .03, .18)], TRIM, RUBBER, 36, 60)]
    for k in range(46):   # tread blocks in a herringbone
        for sd in (-1, 1):
            b = k / 46 * math.tau + (.068 if sd > 0 else 0); T = Matrix.Rotation(b, 4, 'X') @ Matrix.Translation((sd * .046, 0, .3325)) @ Matrix.Rotation(sd * .45, 4, 'Z')
            bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(.080, .024, .010), verts=bm.verts); bmesh.ops.transform(bm, matrix=T, verts=bm.verts)
            me = bpy.data.meshes.new('Tread'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('Tread', me); bpy.context.collection.objects.link(o); me.materials.append(TRIM); ps.append(tint(o, 0x2A292A))
    if kind == 'white': ps.append(turn('Whitewall', O, X, [(w - .002, .207), (w + .005, .215), (w + .0095, .255), (w + .006, .282), (w - .002, .288)], TRIM, 0xEFE9DC, 36, 60))
    if kind == 'thin': ps.append(turn('Whitewall', O, X, [(w - .002, .222), (w + .006, .226), (w + .009, .244), (w - .002, .250)], TRIM, 0xEFE9DC, 36, 60))
    rim = {'thin': 0xC9CCD0, 'white': 0xEADFC4, 'cream': 0xEADFC4, 'steel': 0xC9CCD0, 'red': 0xA8362B}[kind]
    ps.append(turn('Rim', O, X, [(w - .05, 0), (w - .05, .09), (w - .024, .115), (w - .03, .15), (w - .045, .176), (w - .012, .186), (w + .004, .197), (w + .002, .205), (w - .02, .206), (-w + .02, .20), (-w + .02, .12), (-w + .04, 0)], TRIM, rim, 32, 35))
    for k in range(10):
        a = (k + .5) / 10 * math.tau; ps.append(bar('Slot', (.006, .020, .034), Vector((w - .030, math.cos(a) * .142, math.sin(a) * .142)), TRIM, DARK, .003, Matrix.Rotation(a - math.pi / 2, 3, 'X')))
    ps += [turn('Ring', O, X, [(w - .006, .184), (w + .008, .192), (w + .008, .200), (w - .004, .206)], CHROME, None, 32), turn('Cap', O, X, [(w - .04, .106), (w - .012, .104), (w + .006, .088), (w + .010, .060), (w + .022, .052), (w + .026, .030), (w + .027, 0)], CHROME, None, 28),
           turn('CapDot', (w + .0265, 0, 0), X, [(0, .022), (.002, .020), (.0025, 0)], TRIM, 0xA8362B, 14)]
    return join('Wheel', ps)

# ---------------------------------------------------------------- the cabin
def cabin(c, k):
    if k.get('bare'): return   # it has an inside of its own (build_taxi_inside.py)
    main, pipe, lin = k['seat']; b = c.belt; q = Clay('Cabin', .011 if DRAFT else .007); n = k.get('pleats', 5)
    def pleated(h): return lambda x, y, z: ck.rbox(x, y, z, (0, 0, h[2]), h, .05) + .007 * (1 - np.abs(np.sin(x / h[0] * n * math.pi / 2)))
    def seat(x, y, w, back=.54, z=.42):
        col = lambda X, Y, Z: mix(mix(flat(len(X), main), 0, .3 * (1 - ss(np.abs(np.sin(X / (w / 2) * n * math.pi / 2)), 0, .3))), pipe, ss(np.abs(X), w / 2 - .035, w / 2 - .028))
        with q.at((x, y, z), ax=4): q.P(pleated((w / 2, .235, .085)), col, (-w / 2 - .01, w / 2 + .01, -.25, .25, -.01, .19))
        with q.at((x, y - .215, z + .07), ax=13): q.P(pleated((w / 2, .065, back / 2)), col, (-w / 2 - .01, w / 2 + .01, -.08, .08, -.01, back + .01))
    for x, w in ([(0, 1.16)] if k.get('bench') else [(-.33, .50), (.33, .50)]): seat(x, -.36, w)
    if k.get('rear') is not None:
        for x, w in ([(-.235, .46), (.235, .46)] if k.get('four') else [(0, 1.10)]): seat(x, k['rear'], w, .48)
    # dashboard: a padded top, a painted face, two dials, a radio, a glovebox
    q.box((0, .47, b - .22), (1.10, .13, .19), main, .04); py, pd = k.get('pad', (.43, .17)); q.box((0, py, b - .055), (.94, pd, .05), 0x3A2E28, .022)
    for x in (-.42, -.27):
        with q.at((x, .417, b - .10), ax=90): q.cyl((0, 0, 0), .065, .014, 0xC9CCD0); q.cyl((0, 0, .010), .055, .008, lambda X, Y, Z: mix(flat(len(X), 0xF4ECD2), 0x33302C, (np.abs(np.sin(np.arctan2(Y, X) * 6)) < .2) * (np.hypot(X, Y) > .036)))
    q.box((.02, .41, b - .145), (.22, .02, .08), 0x2E2A28, .008)
    for x in (-.065, .105):
        with q.at((x, .402, b - .105), ax=90): q.cyl((0, 0, 0), .016, .02, 0xE9DDBE)
    q.box((.38, .412, b - .165), (.34, .012, .12), 0x6A4A34, .005); q.box((.38, .404, b - .09), (.06, .012, .014), 0xC9CCD0, .005)
    wy = k.get('wheel_y', .245)
    with q.at((-.34, wy, b - .035), ax=63):   # the steering wheel, leaning back to the driver
        q.torus((0, 0, 0), .172, .0125, 0x2A2420); q.cyl((0, 0, -.014), .046, .030, 0xE9DDBE, .010); q.rod((0, 0, -.01), (0, 0, wy - .545), .020, 0x3A332E)
        for a in (180, 300, 60): q.rod((0, 0, 0), (.165 * math.sin(math.radians(a)), .165 * math.cos(math.radians(a)), 0), .009, 0xC9CCD0)
    q.rod((-.02, .18, .40), (.0, .10, .66), .008, 0x9A9DA0); q.ball((0, .10, .672), .024, 0x2A2420)
    q.box((0, .16, c.top - .165), (.22, .02, .06), 0x2A2826, .009); q.rod((0, .165, c.top - .14), (0, .12, c.top - .105), .008, 0x9A9DA0)
    for f in k.get('inside', []): f(q, c)
    c.add(clay(q, 6500 + 700 * len(k.get('inside', []))))

# ---------------------------------------------------------------- one car
def build(name, **k):
    c = Car(name, **k); c.lined = k.get('lined', False); g = k['glass']; b, top = c.belt, c.top; two = k.get('two'); L = k.get('len', (2.13, -2.13)); q = .45 if DRAFT else 1
    print(name, flush=True); bnd = (-.98, .98, L[1], L[0], .22, top + .04); mats = lambda up: [ROOF if up else PAINT, TRIM]; look = c.look(k['seat'][2]); card = c.look(k['seat'][2], 0)
    low = lambda f: (lambda x, y, z: np.maximum(f(x, y, z), z - b)); high = lambda f: (lambda x, y, z: np.maximum(f(x, y, z), b - z))
    if two: c.add(panel('Lower', low(c.shell), (*bnd[:5], b + .02), VOX, 15000 * q, look, mats(0)), panel('Upper', high(c.shell), (*bnd[:4], b - .02, bnd[5]), VOX, 7000 * q, look, mats(1)))
    else: c.add(panel('Shell', c.shell, bnd, VOX, 21000 * q, look, mats(0), b if c.lined else None))
    for sg, D in ((-1, 'DoorL'), (1, 'DoorR')):
        db = (.40, .98, -.95, .25) if sg > 0 else (-.98, -.40, -.95, .25)
        if two: c.add(panel(D, low(c.leaf), (*db, .3, b + .02), VOX, 2000 * q, card, mats(0)), panel(D, high(c.leaf), (*db, b - .02, top), VOX, 1500 * q, card, mats(1)), to=D)
        else: c.add(panel(D, c.leaf, (*db, .3, top), VOX, 5000 * q, card, mats(0)), to=D)
        R = 'DoorB' + D[-1]
        if c.rdoor:
            c.add(panel(R, lambda x, y, z: c.leaf(x, y, z, True), (*db[:2], -1.55, -.6, .3, top), VOX, 5000 * q, card, mats(0)), to=R)
            p, n = c.on_side(dense(grown(c.rdoor, .004), .05), sg); c.add(sweep('Seal', p - n * .024, n, oval(.018, .018, 8), TRIM, RUBBER, True))
        for o, to in [(c.dwin, D)] + [(w, R if c.rdoor and w is c.swin[0] else 'Body') for w in c.swin]:   # glass, each pane in a rubber with a bright bead
            c.add(pane('SideGlass', o.pts, 0, sg, c.outer, .25, 1.05, .014), to=to); c.band('side', grown(o, .004), sg, .020, .005, TRIM, RUBBER, to); c.band('side', grown(o, .015), sg, .009, .0065, CHROME, None, to)
        p, n = c.on_side([(k.get('edge', -.80) + .14 + d, b - .112 - abs(d) * .04) for d in (.075, .04, 0, -.04, -.075)], sg); lift = np.array([.006, .026, .030, .026, .006])[:, None]
        c.add(sweep('Handle', p + n * lift, n, oval(.020, .012), CHROME), *(turn('HandleFoot', p[i] - n[i] * .004, n[i], [(0, .017), (.007, .015), (.009, 0)], CHROME, None, 12) for i in (0, 4)), to=D)
        m, mn = c.on_side([(.05, b + .025)], sg); m = m[0]; u = k.get('mirror', 1); e = m + np.array([sg * .085 * u, .012, .085 * u]); disc = lambda P: [(y, r * u) for y, r in P]; c.k.setdefault('glass_at', {})[sg] = e + np.array([0, -.0165, 0])
        c.add(sweep('MirrorArm', [m, m + (e - m) * .45 + np.array([0, 0, -.012]), e], [mn[0]] * 3, oval(.014, .014, 8), CHROME), turn('MirrorHead', e + np.array([0, -.014, 0]), (0, 1, 0), disc([(0, .056), (.006, .062), (.020, .056), (.034, .034), (.040, 0)]), CHROME, None, 20),
              turn('MirrorGlass', e + np.array([0, -.0135, 0]), (0, -1, 0), disc([(0, .054), (.002, .052), (.0025, 0)]), TRIM, 0x8FA0AC, 20), *([] if k.get('bare') else [bar('Armrest', (.05, .36, .045), Vector((sg * (abs(m[0]) - .085), -.34, b - .27)), TRIM, k['seat'][1], .018)]), to=D)
        if two:   # the belt moulding, cut at the door
            for y0, y1, to in ((k['beltline'][0], HINGE + .012, 'Body'), (HINGE - .012, k.get('edge', -.80) + .015, D), (k.get('edge', -.80) - .015, k['beltline'][1], 'Body')): c.band('side', [(y, b) for y in np.linspace(y0, y1, 16)], sg, .030, .012, CHROME, None, to, closed=False, step=.2)
        p, n = c.on_side(dense(grown(c.door, .004), .05), sg); c.add(sweep('Seal', p - n * .024, n, oval(.018, .018, 8), TRIM, RUBBER, True))   # the door's rubber
        for o in [c.door, c.rdoor] if c.lined else []:   # and a dark strip inside over the gap, or its painted edges show from the seats
            pts = dense(grown(o, .004), .05); p, n = c.on_side(pts, sg); deep = np.where(np.asarray(pts)[:, 1] < b - .02, .070, .039)[:, None]; c.add(sweep('Gap', p - n * deep, n, oval(.034, .010, 8), TRIM, RUBBER, True))
        c.band('side', [(y, .345) for y in np.linspace(.83, c.ry + .47, 12)], sg, .05, .008, TRIM, DARK, closed=False, step=.2)
        c.band('side', k['gutter'], sg, .016, .012, CHROME, None, closed=False)
    for o, sg, lo, hi in ((c.fwin, 1, -.4, 1.2), (c.rwin, -1, -.1, 2.1)):   # windscreen and back glass
        c.add(pane('Screen', o.pts, 1, sg, c.outer, lo, hi, .014))
        for d, w, h, m, col in ((.004, .024, .006, TRIM, RUBBER), (.018, .010, .008, CHROME, None)):
            p = onto(c.outer, [(u, 0, v) for u, v in dense(grown(o, d), .05)], 1, sg, lo, hi); c.add(sweep('ScreenBead', p, grad(c.outer, p, .004), half_round(w, h), m, col, True))
    zw = min(v for _, v in c.fwin.pts) + .015
    for x0, x1 in ((-.40, -.06), (.06, .40)):   # wipers, parked
        p = onto(c.outer, [(x0 + (x1 - x0) * t, 0, zw + .03 + .03 * t) for t in np.linspace(0, 1, 6)], 1, 1, -.4, 1.2); n = grad(c.outer, p, .004)
        c.add(sweep('Blade', p + n * .012, n, oval(.010, .012, 6), TRIM, RUBBER), sweep('Arm', np.array([p[0] + n[0] * .004 + np.array([0, .02, -.035]), p[1] + n[1] * .024, p[3] + n[3] * .022]), [n[0], n[1], n[3]], oval(.010, .007, 6), CHROME))
    # nose: the grille's surround and bars, lamps, indicators, badge
    c.band('end', grown(c.grille, .006), 1, .030, .016, CHROME); gp = np.asarray(c.grille.pts); gx, z0, z1 = np.abs(gp[:, 0]).max(), gp[:, 1].min(), gp[:, 1].max(); way, count = k.get('bars', ('h', 5))
    for i in range(count):
        t = (i + 1) / (count + 1); run = [(x, z0 + (z1 - z0) * t) for x in np.linspace(-gx, gx, 24)] if way == 'h' else [(-gx + 2 * gx * t, z) for z in np.linspace(z0, z1, 10)]
        run = [r for r in run if c.grille(np.array([r[0]]), np.array([r[1]]))[0] < .004]
        if len(run) > 2: p, n = c.on_end(run, 1); c.add(sweep('Bar', p - n * .012, n, oval(.016 if way == 'h' else .010, .018, 8), CHROME))
    for a, pts, r in k['seams']:   # shut lines: seen from above (2), behind (1) or the right (0)
        P = soft(pts, r); c.band(('side', 'end', 'top')[a], [(u, v) for v, u in P] if a == 2 else P, -1 if a == 1 else 1, .009, .0015, TRIM, DARK, step=.03)
    lx, lz, lr = k['lamp']
    for sx, lx in [(sx, u) for sx in (-1, 1) for u in [lx] + ([k['lamp2']] if 'lamp2' in k else [])]:
        p, n = c.on_end([(sx * lx, lz)], 1); ax = np.array([0, .8, 0]) + n[0] * .2; ax /= np.linalg.norm(ax); P0 = p[0] - ax * .012
        c.add(turn('LampRing', P0, ax, [(-.05, lr + .016), (.004, lr + .020), (.022, lr + .016), (.030, lr + .004), (.022, lr - .004)], CHROME, None, 28), turn('Lens', P0, ax, [(.016, lr + .002), (.030, lr * .88), (.042, lr * .55), (.047, 0)], HEAD, None, 24))
        if lx == k.get('lamp2'): continue
        p, n = c.on_end([(sx * v if i == 0 else v for i, v in enumerate(k.get('blink', (lx, lz - lr - .075))))], 1); P0 = p[0] - n[0] * .01
        c.add(turn('BlinkRing', P0, n[0], [(0, .036), (.014, .034), (.016, .028)], CHROME, None, 18), turn('Blinker', P0, n[0], [(.010, .029), (.022, .022), (.027, 0)], TRIM, AMBER, 16))
    p, n = c.on_end([(0, z1 + .055)], 1); c.add(turn('Badge', p[0] - n[0] * .004, n[0], [(0, .034), (.008, .032), (.011, .026)], CHROME, None, 20), turn('BadgeFace', p[0] - n[0] * .004, n[0], [(.007, .027), (.010, .024), (.012, 0)], TRIM, k.get('badge', 0xA8362B), 18))
    # tail lamps, reversing lamps, exhaust
    tx, tz, tr = k['tail']; ty = k['tail_y']
    for sx in (-1, 1):
        for dz, r, m, col in ((0, tr, TAIL, None), (-tr - .040, .026, TRIM, 0xF2F0EA)):
            p, n = c.on_end([(sx * tx, tz + dz)], -1); a = np.array([0, -.75, 0]) + n[0] * .25; a /= np.linalg.norm(a); P0 = p[0] - a * .006
            c.add(turn('TailRing', P0, a, [(-.03, r + .010), (.006, r + .012), (.014, r + .007), (.012, r - .002)], CHROME, None, 22), turn('TailLens', P0, a, [(.008, r), (.020, r * .85), (.032, r * .5), (.036, 0)], m, col, 20))
    c.add(turn('Exhaust', (.46, ty + .10, .265), (0, -1, 0), [(-.2, .026), (.13, .026), (.145, .032), (.150, .030), (.145, .023), (.05, .022), (.05, 0)], CHROME, None, 16))
    # bumpers: a fluted bar that wraps the corners, with overriders, and the plate on it
    for sg, ye in ((1, k['nose_y']), (-1, -ty)):
        w = k.get('bump_w', .90); zb = .43; bh = k.get('bump_h', 1); at = lambda x: ye + .062 - .075 * (x / w) ** 2; rc = .13; turn_ = np.linspace(0, math.pi / 2, 7)   # round the corners, then back along the flanks
        half = [(x, at(x), .15 * x / w, 1) for x in np.linspace(0, w - rc, 8)[1:]] + [(w - rc + rc * math.sin(a), at(w - rc) - rc + rc * math.cos(a), math.sin(a), math.cos(a) + .05) for a in turn_[1:]] + [(w, at(w - rc) - rc - .14, 1, .05)]
        run = [(-x, y, -u, v) for x, y, u, v in reversed(half)] + [(0, at(0), 0, 1)] + half; p = [(x, sg * y, zb) for x, y, _, _ in run]; n = [(u, sg * v, 0) for _, _, u, v in run]
        c.add(sweep('Bumper', p, n, [(u * bh, v) for u, v in ((-.052, -.018), (-.058, .000), (-.051, .018), (-.034, .032), (-.012, .038), (.012, .038), (.034, .032), (.051, .018), (.058, .000), (.052, -.018))], CHROME, deg=35))
        for x in (-.37, .37): c.add(bar('Overrider', (.055, .062, .205 * bh), Vector((x, sg * (at(x) + .022), zb + .012)), CHROME, None, .024), bar('Iron', (.05, .16, .05), Vector((x, sg * (at(x) - .09), zb)), TRIM, DARK, .01))
        yp = sg * (ye + .092); zp = zb - .012; R = Matrix.Rotation(math.pi / 2, 4, 'X') if sg < 0 else Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X')
        c.add(bar('Plate', (.36, .010, .125), Vector((0, yp, zp)), TRIM, PLATE, .004), bar('PlateRim', (.38, .008, .145), Vector((0, yp - sg * .003, zp)), CHROME, None, .004),
              lettering('PlateNo', k['plate'], .062, Matrix.Translation((0, yp + sg * .005, zp - .012)) @ R, INK, th=.0015), lettering('PlateTown', 'MAPLEWOOD', .021, Matrix.Translation((0, yp + sg * .005, zp + .045)) @ R, 0xA8362B, th=.0015))
    for i, (x0, x1, y0, y1, zmin) in enumerate(k['snow']):   # snow left on the roof and against the screen
        seed = i * 3.1 + len(name); cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
        def f(x, y, z):
            wob = .035 * noise(x + seed, y, z * 0, 9) + .012 * noise(x, y + seed, z * 0, 23); o = c.outer(x, y, z)
            return np.maximum(rmax(.026, o - .040 - .012 * noise(x, y, z * 0, 8), ck.rbox(x, y, z * 0, (cx, cy, 0), (hx, hy, 1), min(hx, hy) * .6) + wob), np.maximum(-(o + .004), zmin - z))
        c.add(panel('Snow', f, (x0 - .06, x1 + .06, y0 - .06, y1 + .06, zmin, top + .1), .010, 1300 * q, lambda C, n, Q: (np.zeros(len(C), int), np.tile(rgb(SNOW), (len(C), 1))), [TRIM]))
    if k.get('aerial', 1): p, n = c.on_top([(-.62, .74)]); c.add(sweep('Aerial', p[0] + np.array([(0, 0, 0), (-.01, -.05, .30), (-.02, -.14, .62)]), [(1, 0, 0)] * 3, oval(.007, .007, 6), CHROME), turn('AerialFoot', p[0], n[0], [(-.004, .018), (.010, .014), (.022, .007), (.024, 0)], CHROME, None, 12))
    cabin(c, k)
    for f in k.get('extras', []): f(c)
    # ---- the nodes
    root = bpy.data.objects.new('Npc_' + name, None); bpy.context.collection.objects.link(root)
    def node(n, at): o = bpy.data.objects.new(n, None); bpy.context.collection.objects.link(o); o.parent = root; o.location = at; return o
    def hang(o, n): o.data.transform(Matrix.Translation(-n.location) @ o.matrix_basis); o.matrix_basis = Matrix(); o.parent = n
    hang(join(name + 'Body', c.parts['Body']), node('Shell', (0, 0, 0)))
    for D, sg in (('DoorL', -1), ('DoorR', 1)): hang(join(D + 'Mesh', c.parts[D]), node(D, (c.on_side([(HINGE, .6)], sg)[0][0][0], HINGE, 0)))
    if c.rdoor:
        for D, sg in (('DoorBL', -1), ('DoorBR', 1)): h = k['rdoor'][0][0]; hang(join(D + 'Mesh', c.parts[D]), node(D, (c.on_side([(h, .6)], sg)[0][0][0], h, 0)))
    src = wheel(k['wheel'])
    for n, x, y in (('WheelFL', -WX, WY), ('WheelFR', WX, WY), ('WheelBL', -WX, c.ry), ('WheelBR', WX, c.ry)):
        o = src.copy(); o.name = n + 'Mesh'; bpy.context.collection.objects.link(o); o.parent = node(n, (x, y, WR)); o.rotation_euler = (0, 0, 0 if x > 0 else math.pi)
    bpy.data.objects.remove(src); node('DriverOut', (1.4, .1, 0)); node('SeatL', (-.33, -.38, .575)); node('SeatR', (.33, -.38, .575))
    if k.get('bare'): node('MirrorL', c.k['glass_at'][-1]); node('MirrorR', c.k['glass_at'][1])   # where the game puts a picture on them (taxi.gd)
    return root

def stage():   # Cycles, a low winter sun, snow
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 40; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1100, 620
    pr = bpy.context.preferences.addons['cycles'].preferences
    for t in ('OPTIX', 'CUDA'):
        try: pr.compute_device_type = t; pr.get_devices(); [setattr(d, 'use', True) for d in pr.devices]; sc.cycles.device = 'GPU'; break
        except Exception: pass
    sc.world = bpy.data.worlds.new('W'); sc.world.use_nodes = True; bg = next(n for n in sc.world.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (.55, .68, .85, 1); bg.inputs[1].default_value = .8
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.2; sun.data.angle = .03; sun.rotation_euler = (.85, .25, .9); bpy.context.collection.objects.link(sun)
    obj('Ground', [(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], material('Ground', 0xDDE4EC, .9)); sc.camera = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); bpy.context.collection.objects.link(sc.camera); sc.camera.data.lens = 48
VIEWS = (('front', (3.6, 4.6, 1.7), (0, .1, .72)), ('rear', (-3.6, -4.7, 1.9), (0, -.1, .72)), ('side', (6.4, 0, 1.2), (0, 0, .75)), ('close', (1.9, 3.0, 1.25), (.35, 1.4, .72)), ('screen', (1.5, 2.9, 1.95), (0, .2, 1.2)), ('door', (2.7, -1.5, 1.7), (.3, -.1, .8)))

from npc_car_kinds import CARS
if PREVIEW: os.makedirs(PREVIEW, exist_ok=True); stage()
for n, k in CARS.items():
    if ONLY and n not in ONLY.split(','): continue
    was = set(bpy.data.objects); r = build(n, **k); kids = list(r.children_recursive)
    print('NPC_CAR', n, sum(len(o.data.polygons) and sum(len(p.vertices) - 2 for p in o.data.polygons) for o in kids if o.type == 'MESH'), 'tris', flush=True)
    if PREVIEW:
        cam = bpy.context.scene.camera
        for v, eye, to in VIEWS:
            for d in kids:
                if d.name in ('DoorR', 'DoorBR'): d.rotation_euler.z = 1.0 if v == 'door' else 0
            cam.location = eye; cam.rotation_euler = (Vector(to) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.render.filepath = os.path.join(PREVIEW, n + '_' + v + '.png'); bpy.ops.render.render(write_still=True)
        for d in kids:
            if d.name in ('DoorR', 'DoorBR'): d.rotation_euler.z = 0
    if not DRAFT:
        bpy.ops.object.select_all(action='DESELECT')
        for o in [r] + kids: o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'npc_%s.glb' % n), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_vertex_color='ACTIVE', export_cameras=False, export_lights=False)
    for o in set(bpy.data.objects) - was: bpy.data.objects.remove(o)   # the next kind takes the same names
print('NPC_CARS_OK')
