"""
The fishing village on the valley lake, in clay (docs/superpowers/specs/2026-12-22-fishing-village-design.md): the harbour, the bait
shop, the boathouse, the net loft, the smokehouse, the sauna, four cottages, the boats and the gear. clay_shop.py explains how a building is built.
    blender -b --factory-startup --python blender/build_village.py -- bait [--out dir] [--preview prefix --only a,b --views front]
Writes village_<key>.glb. build_road.py sets them down (PropAt_fv<key>_<n>), godot/scripts/fishing_village.gd loads them.
Every model faces -Y (the lake), z 0 the ground; the harbour's z 0 is the lake bed, its water at .07, its deck at DECK, and the bait shop
and the boathouse stand in the harbour's own space (AT), so the deck runs up to their doors.
Windows look into a lit room: a five-sided box painted per vertex (material VillageRoom; the game lights it by the hour), with
curtains and something on the sill in front of it.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

KEY = next(a for a in A if not a.startswith('--'))
DECK = .80
FALU, MUSTARD, SLATE, SEA, TAR, WHITE = 0x9C3B2C, 0xD19A3C, 0x4F6F88, 0x5F8C7C, 0x4A3A30, 0xEFE6D4
def tone(c, t): return sum(int(max(0, min(255, ((c >> s) & 255) * t))) << s for s in (16, 8, 0))
def tar(ax=2): return grain(0x5B4636, 0x3A2B22, ax, 28, .5)
def weathered(ax=0): return grain(0x94806A, 0x6A5744, ax, 26, .5)
def oak(ax=0): return grain(0x9A6C42, 0x6A4526, ax, 40, .5)
def hemp(x, y, z): return mix(paint(len(x), 0xC9A66A), 0x8A6A3A, .6 * ss(np.sin((x + y + z) * 160), .1, .9))
cream = wood(WHITE, tone(WHITE, .86), 7, .35)


# ---------------------------------------------------------------- what the village's buildings share
def battens(c, wall, a, z0, top, zmax, bw=.32):
    """Upright boards, each its own shade, a batten over every seam."""
    def relief(u, z): q = np.abs((u / bw) % 1 - .5) * bw; return .012 + .030 * (1 - ss(q, .034, .046)) + .004 * np.sin(np.floor(u / bw + .5) * 9)
    def col(u, z):
        r = np.floor(u / bw + .5); q = mix(paint(len(u), a), tone(a, .80), .8 * hash2(r, r * 0 + 3)); q = mix(q, tone(a, 1.18), .35 * ss(noise(u * 3, z * .35, z * 0, 9), .1, .9))
        return mix(q, tone(a, .62), .45 * (1 - ss(z - z0, .0, .55)) * ss(noise(u * 2, z, z * 0, 7), -.4, .6))   # damp and scuffed at the foot
    wall.skin(c, relief, rows(col, -bw / 2, bw, True), z0, top, zmax)
ROOMS = []
def room_mat():
    m = bpy.data.materials.get('VillageRoom')
    if m: return m
    m, b = principled('VillageRoom', 0xFFFFFF, .9); v = m.node_tree.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Room'
    m.node_tree.links.new(v.outputs['Color'], b.inputs['Base Color']); m.node_tree.links.new(v.outputs['Color'], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
    return m
def room(w, t, at, deep=.62, m=.30, wall=0xF2B45C, seed=0):
    """The box behind a window w x t whose sill middle is `at` (x, y, z, yaw): lit from a lamp up to one side, darker into the corners."""
    n = 9; V, F, C = [], [], []; X, Z0, Z1 = w / 2 + m, -.22, t + .16; rng = np.random.default_rng(seed); lamp = np.array((rng.uniform(-.3, .3) * w, deep * .7, t * .78))
    def face(p0, u, v, k):
        b = len(V)
        for i in range(n):
            for j in range(n):
                p = np.array(p0) + np.array(u) * i / (n - 1) + np.array(v) * j / (n - 1); d = np.linalg.norm((p - lamp) * (1, 1, 1.15)); q = .20 + .95 * math.exp(-(d / .62) ** 2)
                V.append(tuple(p)); warm = rgb(wall) * k * q + rgb(0xFFE2A0) * .55 * math.exp(-(d / .26) ** 2); C.append((*np.minimum(warm, 1), 1))
        F.extend((b + i * n + j, b + (i + 1) * n + j, b + (i + 1) * n + j + 1, b + i * n + j + 1) for i in range(n - 1) for j in range(n - 1))
    face((-X, deep, Z0), (2 * X, 0, 0), (0, 0, Z1 - Z0), 1); face((-X, .05, Z0), (0, deep - .05, 0), (0, 0, Z1 - Z0), .8); face((X, deep, Z0), (0, .05 - deep, 0), (0, 0, Z1 - Z0), .8)
    face((-X, .05, Z0), (2 * X, 0, 0), (0, deep - .05, 0), .55); face((-X, deep, Z1), (2 * X, 0, 0), (0, .05 - deep, 0), .7)
    o = mesh_of('room', V, F); a = o.data.color_attributes.new('Room', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.array(C, np.float32).ravel()); o.data.materials.append(room_mat())
    o.location = at[:3]; o.rotation_euler = (0, 0, math.radians(at[3])); return o
def rooms():   # called by build() once the clay is done: every window's room as one mesh, plus the plain solids
    obs = [room(*r[0], seed=i, **r[1]) for i, r in enumerate(ROOMS)]; out = []
    if obs: only(*obs); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = 'NoColRoom'; out.append(o)
    if SOLID: out.append(boxes('Solid-colonly', SOLID))
    for i, (pts, fcs) in enumerate(RAMPS): out.append(mesh_of('Ramp%d-colonly' % i, pts, fcs))
    return out
SOLID, RAMPS = [], []   # (centre x, y, bottom z, size x, y, z)
def ramp(x0, x1, y0, z0, y1, z1, under=-.6):   # a wedge you walk up, from (y0, z0) to (y1, z1)
    v = [(x, y, z) for x in (x0, x1) for y, z in ((y0, z0), (y1, z1), (y1, under), (y0, under))]
    RAMPS.append((v, [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]))

SILL = {
    'boat': lambda c: (c.P(lambda x, y, z: np.maximum(ell(x, y, z, (0, 0, .075), (.17, .05, .06)), z - .075), 0xB8433A, (-.18, .18, -.06, .06, 0, .09), .004), c.rod((0, 0, .06), (0, 0, .30), .009, 0x6A4526), c.slab([(.02, .10), (.13, .11), (.02, .28)], .012, 0xF2EAD8, (0, 0, 0), .004), c.box((0, 0, 0), (.16, .07, .025), 0x6A4526, .006)),
    'jar': lambda c: (c.cyl((-.08, 0, 0), .055, .15, 0x7FA0A8, .012), c.cyl((-.08, 0, .15), .045, .03, 0xB8433A, .008), c.cyl((.07, .01, 0), .045, .11, 0xC98E4E, .01), c.cyl((.07, .01, .11), .038, .025, 0xE6DAC0, .008)),
    'mug': lambda c: (c.cup((-.06, 0, 0), .048, .10, 0x4F6F88, .010, fill=0x3A2014), c.torus((-.115, 0, .05), .028, .010, 0x4F6F88, axis=1), c.box((.09, 0, 0), (.15, .10, .03), 0xB8433A, .008), c.box((.085, 0, .03), (.13, .09, .025), 0xE0C27A, .008)),
    'plant': lambda c: (c.lathe([(0, 0), (.055, 0), (.075, .11), (0, .11)], 0xB4663E, r=.008), sprigs(c, (0, 0, .17), .055, 40, 3, long=(.03, .07))),
    'cat': lambda c: (c.ball((0, 0, .10), (.085, .07, .115), 0xD98A3E, .02), c.ball((0, -.03, .235), .065, 0xD98A3E, .015), [c.rod((g * .038, -.03, .275), (g * .046, -.03, .325), .022, 0xD98A3E, .006) for g in (-1, 1)], c.ball((0, -.085, .225), (.022, .014, .016), 0xF2E6D4), c.line([(.06, .02, .03), (.15, -.01, .03), (.17, -.05, .06)], .02, 0xC2752E)),
    'lamp': lambda c: (c.lathe([(0, 0), (.06, 0), (.045, .03), (.02, .06), (.055, .10), (.02, .14), (0, .14)], BRASS, r=.006), c.lathe([(0, .14), (.10, .14), (.055, .27), (0, .27)], 0xE8D3A0, r=.008)),
}
def windows(sh, wins, wall, curtain, sills, name='win', tall=2600):
    """wins: (axis, along, side, sill z, width, height). One piece per size, its curtains and its room; sills goes round `sills`."""
    sig = {}
    for w in wins: sig.setdefault((w[4], w[5]), []).append(w)
    at = lambda w: (w[1], 0, w[3], 0) if w[0] == 'x' else (w[2] * wall.X2, w[1], w[3], 90 * w[2])
    back = lambda w: (w[1], wall.D, w[3], 180) if w[0] == 'b' else at(w)
    for i, ((w, t), q) in enumerate(sig.items()):
        @sh.piece('%s%d' % (name, i), 2.4 if w > 1 else 2.0, tall if w > 1 else 1900, *[back(v) for v in q])
        def _(c, w=w, t=t):
            casing(c, w, t, cream); sash(c, w, t, 3 if w > 1.2 else 2, y=-.02, t=.08, col=WHITE); c.box((0, -.025, t * .56), (w - .06, .06, .05), WHITE, .018)
            cu = lambda x, y, z: mix(mix(paint(len(x), curtain), tone(curtain, .72), .6 * ss(np.sin(x * 62), -.2, .9)), WHITE, .8 * ((z < .10) & (z > .04)))
            for g in (-1, 1):   # drawn back at the waist, full at the top
                c.P(lambda x, y, z, g=g: smax(np.abs(y - .13 - .018 * np.sin(x * 62)) - .016, np.maximum(np.abs(g * x - w / 2 - .02) - w * (.17 + .13 * ss(np.abs(z - t * .38), 0, t * .6)), np.maximum(-.02 - z, z - t)), .012), cu, (-w / 2 - .1, w / 2 + .1, .08, .19, -.04, t + .02), .004)
            c.box((0, .13, t - .02), (w + .10, .06, .10), curtain, .02)
            c.box((0, .14, -.055), (w + .1, .26, .05), oak(), .014)
        for j, v in enumerate(q): ROOMS.append(((w, t, back(v)), {}))
    for j, v in enumerate(wins):
        n = sills[j % len(sills)]
        if n:
            x, y, z, a = back(v); r = math.radians(a); dx = (-.24 if j % 2 else .22) * v[4]
            sh.pieces.setdefault('sill_' + n, (lambda c, n=n: SILL[n](c), 1.2, 700, [], .003, None, False))[3].append((x + math.cos(r) * dx - math.sin(r) * .17, y + math.sin(r) * dx + math.cos(r) * .17, z - .01, a))
def plank_door(c, w, h, col, bright=WHITE, glass=True):   # its bottom middle on the origin, flat on the wall
    s = grain(col, tone(col, .68), 2, 24, .5); n = 5
    for k in range(n): c.box(((k - (n - 1) / 2) * w / n, 0, .01), (w / n - .012, .08, h - .02), s, .016)
    for z in (.20, h - .34): c.box((0, -.05, z), (w - .06, .045, .15), s, .018); c.box((-w / 2 + .20, -.080, z + .045), (.38, .018, .055), IRON, .008)
    if glass: c.box((0, -.045, h * .58), (.36, .04, .42), wood(bright, tone(bright, .85)), .015); c.box((0, -.058, h * .58 + .05), (.27, .03, .32), 0xF6C873, .008); c.box((0, -.070, h * .58 + .19), (.28, .02, .03), bright, .006); c.box((0, -.070, h * .58 + .05), (.03, .02, .32), bright, .006)
    c.box((w / 2 - .12, -.055, h * .43), (.06, .02, .16), IRON, .008); c.ball((w / 2 - .12, -.095, h * .43 + .09), .034, BRASS)
def doorcase(c, w, h, s=None):
    s = s or cream
    for g in (-1, 1): c.box((g * (w / 2 + .08), -.02, -.02), (.16, .14, h + .06), s, .03)
    c.box((0, -.03, h), (w + .40, .17, .17), s, .035); c.box((0, -.07, h + .15), (w + .52, .26, .06), s, .022); snowcap(c, -w / 2 - .22, w / 2 + .22, -.18, .0, h + .20, .07, .035, .012, 7)
def buoy(c, at, a, b, l=.17, r=.09):
    x, y, z = at; c.ball(at, (r, r, l), lambda X, Y, Z: mix(paint(len(X), a), b, (np.abs(Z - z) < l * .32).astype(float)), .008); c.rod((x, y, z + l * .9), (x, y, z + l * 1.35), .014, b); c.rod((x, y, z - l), (x, y, z - l * 1.5), .012, oak())
FLOATS = ((0xE0A62C, 0x2E4A6E), (0xC23A2E, 0xF0E8D8), (0x4F8F8A, 0xF0E8D8), (0xE8E0CC, 0xC23A2E), (0x3E6FA8, 0xE0A62C))
def net(c, f, box, col=0x3F6B62, step=.13, r=.011):   # a net lying on the surface f(x, y, z) = 0, its cords crossing on the slant in x and z
    def d(x, y, z):
        s = f(x, y, z); w = min(1, 1); a, b = ((x + z) / step) % 1 - .5, ((x - z) / step) % 1 - .5
        return np.maximum(np.abs(s) - r, np.minimum(np.abs(a), np.abs(b)) * step * .7 - r)
    c.P(d, lambda x, y, z: mix(paint(len(x), col), tone(col, 1.5), .4 * ss(noise(x, y, z, 20), 0, 1)), box, .006)
def fish(c, at, l, col, belly=0xD9D2C0, yaw=0, hang=False):   # a whole fish: along +X, or hanging head down
    with c.at(at, ay=90 if hang else 0, az=yaw):
        k = lambda x, y, z: mix(mix(paint(len(x), col), belly, ss(-z, -l * .01, l * .07)), tone(col, .6), .6 * ss(np.sin(x * 150 / (l * 3)) * np.sin(z * 210 / (l * 3) + 1), .4, .9) * (z > 0))
        c.ball((0, 0, 0), (l * .40, l * .075, l * .125), k, .01); c.P(lambda x, y, z: smax(poly2(x, z, [(-l * .34, 0), (-l * .54, l * .13), (-l * .50, 0), (-l * .54, -l * .13)]) - .004, np.abs(y) - l * .018, .004), tone(col, .75), (-l * .57, -l * .3, -l * .03, l * .03, -l * .15, l * .15), .012)
        c.P(lambda x, y, z: smax(poly2(x, z, [(-l * .10, l * .09), (l * .08, l * .10), (-l * .06, l * .20)]) - .003, np.abs(y) - l * .014, .004), tone(col, .75), (-l * .14, l * .12, -l * .02, l * .02, l * .07, l * .22), .01)
        for g in (-1, 1): c.ball((l * .30, g * l * .058, l * .03), l * .018, 0x201C1A)
def crate(c, at, size, col=None, yaw=0):
    with c.at(at, az=yaw):
        w, d, h = size; q = col or weathered()
        for k in range(2):
            for g in (-1, 1): c.box((0, g * (d / 2 - .015), .02 + k * h / 2), (w, .035, h / 2 - .03), q, .01); c.box((g * (w / 2 - .015), 0, .02 + k * h / 2), (.035, d, h / 2 - .03), q, .01)
        for i in (-1, 1): [c.box((i * (w / 2 - .035), j * (d / 2 - .035), 0), (.06, .06, h + .01), q, .01) for j in (-1, 1)]
        c.box((0, 0, .02), (w - .03, d - .03, .04), q, .008)
def barrel(c, at, r=.27, h=.74, col=None, snow=True):
    x, y, z = at; q = col or oak(2)
    c.lathe([(0, 0), (r * .82, 0), (r * .97, h * .3), (r, h * .5), (r * .97, h * .7), (r * .82, h), (r * .74, h), (r * .74, h - .04), (0, h - .04)], q, at, .010, ribs=16, rib=.010)
    for k in (.14, .34, .66, .86): c.torus((x, y, z + h * k), r * (1.0 - .62 * (k - .5) ** 2) + .002, .016, IRON, flat=1.7)
    if snow: c.ball((x, y, z + h), (r * .80, r * .80, .07), snowy, .02)
def coil(c, at, r=.17, n=4): x, y, z = at; [c.torus((x + .012 * math.sin(k * 5), y + .012 * math.cos(k * 3), z + .025 + k * .042), r - .010 * (k % 2), .026, hemp) for k in range(n)]; c.line([(x + r, y, z + .02), (x + r + .16, y - .08, z + .02), (x + r + .22, y - .24, z + .02)], .024, hemp)


def hut(sh, W2, D, H, FL, pitch, col, roofcol, door, wins, ridge='y', OV=.42, snow=.055, z0=-1.0, stone=True, porch=None, curtain=0xB8433A, sills=('boat', 'lamp', 'cat', 'plant'), chim=None, open_front=None, doorcol=None, trimmed=True, holes=(), box=True, tar_=False, back_open=()):
    """A village building: upright boards under a snowy shingle roof on a stone or timber foot. ridge 'y' puts the gable to the front.
    door: (x, w, h) or None. wins: see windows(). open_front: extra openings in the front wall. Returns its Walls and the ridge height."""
    piece, glows = sh.piece, sh.glows; YAW = 90 if ridge == 'y' else 0; U, V = (D / 2, W2) if ridge == 'y' else (W2, D / 2); T = math.tan(math.radians(pitch)); TOP = FL + H; RISE = V * T; EAVE = TOP - OV * T
    fr = [(a - w / 2, a + w / 2, z, z + t) for ax, a, g, z, w, t in wins if ax == 'x'] + list(open_front or []) + ([(door[0] - door[1] / 2 + .02, door[0] + door[1] / 2 - .02, FL, FL + door[2])] if door else [])
    sd = [(g, a - w / 2, a + w / 2, z, z + t) for ax, a, g, z, w, t in wins if ax == 'y'] + list(holes)
    wall = Walls(W2, D, fr, sd); bk = [(a - w / 2, a + w / 2, z, z + t) for ax, a, g, z, w, t in wins if ax == 'b'] + list(back_open)
    if bk:   # windows in the back wall
        old = wall.cut
        def cut(x, y, z):
            h = old(x, y, z)
            for a, b, p, q in bk: h = np.maximum(h, np.minimum(np.minimum(np.minimum(x - a, b - x), np.minimum(z - p, q - z)), y - D + .3))
            return h
        wall.cut = cut
    top = lambda x, y: TOP + np.maximum(V - (np.abs(x) if ridge == 'y' else np.abs(y - D / 2)), 0) * T + .02
    @piece('siding', 6, 9000, (0, 0, 0, 0), vox=.0027, hide=wall.hidden())
    def _(c): battens(c, wall, col, FL, top, TOP + RISE)
    if stone:
        @piece('footing', 5, 5200, (0, 0, 0, 0), vox=.0028, hide=lambda x, y, z, n: wall.off(x, y) < -.015)
        def _(c): wall.footing(c, FL, z0=z0)
    @piece('trim', 5.5, 3000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: wall.off(x, y) < -.05)
    def _(c):
        s = tar(2) if tar_ else cream
        for g in (-1, 1):
            for y in (.03, D - .03): c.box((g * (W2 - .03), y, FL - .02), (.20, .20, H - .02), s, .035)
            c.box((g * W2, D / 2, FL - .07), (.15, D + .1, .13), s, .03); c.box((g * W2, D / 2, TOP - .16), (.13, D, .16), s, .03)
        for y in (0, D):
            if y or not open_front: c.box((0, y, FL - .07), (2 * W2 + .1, .15, .13), s, .03)
            c.box((0, y, TOP - .12), (2 * W2 + .04, .13, .15), s, .03)
    L = (V + OV) / math.cos(math.radians(pitch)); mid = (EAVE + TOP + RISE) / 2; both = ((0, D / 2, 0, YAW), (0, D / 2, 0, YAW + 180))
    @piece('roof', 6, 5200, *both, vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (np.abs(x) < U - .1) & (y > -V + .1))
    def _(c):
        with c.at((0, -(V + OV) / 2, mid + .07), ax=pitch): slope(c, U + OV, L, .38, (roofcol, tone(roofcol, 1.2), tone(roofcol, .82), tone(roofcol, 1.08)), snow=snow, th=.03)
        c.rod((-U - OV + .10, 0, TOP + RISE + .17), (U + OV - .10, 0, TOP + RISE + .17), .115, snowy, k=.12)
    @piece('eaves', 5.5, 2600, *both, vox=.0027)
    def _(c):
        s = tar(0) if tar_ else cream; c.box((0, -V - OV + .06, EAVE - .10), (2 * (U + OV) - .06, .07, .17), s, .025); icicles(c, -U - OV + .16, U + OV - .1, -V - OV + .05, EAVE - .08, .29, .06, .30, .032, int(W2 * 10))
        for g in (-1, 1):
            with c.at((U + OV - .04, g * (V + OV) / 2, mid - .03), ax=-g * pitch): c.box((0, 0, -.13), (.08, L + .02, .22), s, .03)
        for y in np.arange(-U + .2, U, .72): c.box((y, -V - OV / 2, EAVE + OV * T / 2 - .02), (.08, OV - .06, .10), s, .02)   # rafter ends
    if chim:
        x, y = chim[:2]; foot = TOP + RISE - (abs(x) if ridge == 'y' else abs(y - D / 2)) * T - .15; t = TOP + RISE + .55 - foot
        @piece('chimney', 2.8, 2000, (x, y, foot, 0))
        def _(c): bricks(c, (0, 0, 0), (.52, .52, t), STONES, MORTAR, .25, .14); c.box((0, 0, t - .02), (.66, .66, .10), STONES[1], .03); snowcap(c, -.31, .31, -.31, .31, t + .07, .11, .05, .015, 8); c.torus((0, 0, .60), .36, .06, snowy, k=.05); c.lathe([(0, t), (.09, t), (.08, t + .30), (.10, t + .33), (0, t + .33)], 0xB4663E, r=.008)
        SMOKE.append((x, y, foot + t + .35))
    if door:
        dx, dw, dh = door
        @piece('door', 2.2, 2800, (dx, .0, FL, 0))
        def _(c): plank_door(c, dw - .04, dh - .02, doorcol or 0x2E4A6E); doorcase(c, dw, dh, tar(2) if tar_ else None)
        @piece('step', 3, 1300, (dx, 0, 0, 0))
        def _(c):
            for k in range(3): c.box((0, -.24 - k * .30, -.4), (dw + .50 - .0 * k, .36, FL - .04 - k * .19 + .4), stony(STONES[0], STONES[1], 9, .6), .045, .01, .006)
            doormat(c, -.24, FL - .05, dw - .15, 0xA57C48, doorcol or 0x2E4A6E)
            for g in (-1, 1): c.ball((g * (dw / 2 + .12), -.52, FL - .25), (.16, .14, .05), snowy, .03)
        @piece('lantern', 1.5, 900, (dx - (dw / 2 + .36) * (1 if dx > 0 else -1), 0, FL + 1.75, 0))
        def _(c): lantern(c)
        @glows('VillageLamp', 0xFFC878, 3.0, 1.5, 120, (dx - (dw / 2 + .36) * (1 if dx > 0 else -1), 0, FL + 1.75, 0))
        def _(c): lantern_flame(c)
        LAMPS.append((dx - (dw / 2 + .36) * (1 if dx > 0 else -1), -.25, FL + 1.62))
    windows(sh, wins, wall, curtain, sills)
    if stone:
        @piece('drift', 2.6, 260, *[p for p in drifts_at(W2, D)])
        def _(c): drift(c)
    if box: SOLID.append((0, D / 2, z0, 2 * W2 + .1, D + .1, TOP - z0 + RISE * .5))
    return wall, TOP + RISE, TOP
SMOKE, LAMPS = [], []
def marks():   # empties the game hangs its smoke and lights on
    out = []
    for n, P in (('Smoke', SMOKE), ('Lamp', LAMPS), *EXTRA.items()):
        for i, p in enumerate(P): e = bpy.data.objects.new('%s_%d' % (n, i), None); bpy.context.collection.objects.link(e); e.location = p[:3]; e.rotation_euler = (0, 0, math.radians(p[3] if len(p) > 3 else 0)); out.append(e)
    return out
EXTRA = {}
S_ = Shop('V' + KEY.capitalize()); piece, glows = S_.piece, S_.glows; MOVERS, SIZE = {}, 2048
VIEWS = {'front': ((0, -9.5, 3.4), (0, 0, 2.2)), 'left': ((-8, -7, 4), (0, 2, 2)), 'right': ((8, -7, 4.6), (0, 2, 2)), 'back': ((6, 14, 5), (0, 2, 2)), 'door': ((1.2, -3.4, 1.8), (.2, 0, 1.5)), 'top': ((0, -6, 14), (0, 0, 0))}


# ---------------------------------------------------------------- the four cottages: colour, shape and what is by the door
def own_pots(c): pots(c, 0, 0, 2)
def pots(c, x, y, n, seed=2):   # crab pots: a hooped cage under net, stacked
    rng = np.random.default_rng(seed)
    for k in range(n):
        with c.at((x + rng.uniform(-.05, .05), y + rng.uniform(-.04, .04), k * .40), az=rng.uniform(-9, 9)):
            for i in range(5): c.box((-.36 + i * .18, 0, 0), (.06, .52, .04), weathered(1), .01)
            for i in (-1, 0, 1): c.line([(i * .40, -.24, .02), (i * .40, -.23, .22), (i * .40, 0, .37), (i * .40, .23, .22), (i * .40, .24, .02)], .020, oak(1), n=4)
            for y_, z_ in ((-.24, .04), (.24, .04), (-.22, .24), (.22, .24), (0, .37)): c.rod((-.42, y_, z_), (.42, y_, z_), .016, oak())
            f = lambda X, Y, Z: np.hypot(Y, (Z - .02) * .72) - .238
            net(c, f, (-.41, .41, -.26, .26, .03, .37), (0x3F6B62, 0xC98E4E, 0x4F6F88)[(k + seed) % 3], .11, .009)
            for g in (-1, 1): c.torus((g * .40, 0, .17), .09, .013, hemp, axis=0); net(c, lambda X, Y, Z, g=g: X - g * .40, (g * .40 - .02, g * .40 + .02, -.22, .22, .04, .33), 0x3F6B62, .11, .008)
COTS = {
    'cota': dict(W2=2.9, D=4.8, H=2.35, FL=.45, pitch=42, col=MUSTARD, roofcol=0x4E4540, door=(1.25, .95, 2.0), doorcol=0x2E4A6E, ridge='y', curtain=0xB8433A, chim=(-1.25, 3.2),
                 wins=[('x', -1.15, 0, 1.25, 1.5, 1.15), ('x', 0, 0, 3.25, .75, .85), ('y', 1.5, -1, 1.3, .85, 1.1), ('y', 3.4, -1, 1.3, .85, 1.1), ('y', 2.5, 1, 1.3, .85, 1.1), ('b', 0, 0, 1.3, .85, 1.1)]),
    'cotb': dict(W2=3.2, D=4.4, H=2.45, FL=.45, pitch=40, col=FALU, roofcol=0x54423C, door=(0, .95, 2.0), doorcol=0xD19A3C, ridge='x', curtain=0xE6DAC0, chim=(2.1, 2.9), sills=('plant', 'boat', 'lamp', 'mug', 'cat', 'jar'),
                 wins=[('x', -1.85, 0, 1.25, 1.15, 1.15), ('x', 1.85, 0, 1.25, 1.15, 1.15), ('y', 2.2, -1, 1.3, .85, 1.1), ('y', 2.2, 1, 1.3, .85, 1.1), ('y', 2.2, -1, 3.25, .7, .7), ('y', 2.2, 1, 3.25, .7, .7), ('b', -1.2, 0, 1.3, .85, 1.1)]),
    'cotc': dict(W2=2.6, D=5.2, H=3.0, FL=.45, pitch=46, col=SLATE, roofcol=0x463C3E, door=(-1.0, .95, 2.0), doorcol=0xB8433A, ridge='y', curtain=0xE0B45C, chim=(1.2, 3.8), sills=('cat', 'jar', 'plant', 'boat', 'lamp'),
                 wins=[('x', 1.0, 0, 1.25, 1.15, 1.15), ('x', -.75, 0, 3.55, .75, .95), ('x', .75, 0, 3.55, .75, .95), ('y', 1.5, 1, 1.3, .85, 1.1), ('y', 3.6, 1, 1.3, .85, 1.1), ('y', 2.6, -1, 1.3, .85, 1.1), ('b', 0, 0, 1.3, .85, 1.1)]),
    'cotd': dict(W2=2.7, D=4.2, H=2.2, FL=.45, pitch=36, col=0x8A9C78, roofcol=0x6A3E30, door=(-1.35, .95, 1.95), doorcol=0x9C3B2C, ridge='x', curtain=0x5F8C7C, chim=(1.5, 2.6), sills=('lamp', 'cat', 'mug', 'plant'),
                 wins=[('x', .75, 0, 1.2, 1.5, 1.1), ('y', 2.1, 1, 1.25, .85, 1.1), ('y', 2.1, -1, 1.25, .85, 1.1), ('b', .6, 0, 1.3, .85, 1.1)]),
}
if KEY in COTS:
    K = COTS[KEY]; hut(S_, **K); W2, FL = K['W2'], K['FL']; dx = K['door'][0]; side = -1 if dx >= 0 else 1
    if KEY == 'cota':
        @piece('own', 2.4, 4800, (-1.9, -.62, 0, 6), block=True)
        def _(c): pots(c, 0, 0, 3)
        @piece('floats', 2.2, 2600, (-1.15, -.02, 2.98, 0))
        def _(c):   # painted floats strung under the attic window
            rope(c, [(-1.1, -.06, .10), (-.5, -.09, -.05), (0, -.1, -.09), (.5, -.09, -.05), (1.1, -.06, .10)], .016); [buoy(c, (x, -.13, -.26 - .03 * (i % 2)), *FLOATS[i]) for i, x in enumerate((-.9, -.45, 0, .45, .9))]
    if KEY == 'cotb':
        @piece('porch', 4, 5200, (0, 0, 0, 0))
        def _(c):   # a small roof on two posts over the door
            for g in (-1, 1): c.box((g * .95, -1.05, -.3), (.13, .13, 2.95), cream, .03); c.line([(g * .95, -1.0, 2.1), (g * .80, -1.0, 2.4), (g * .55, -1.0, 2.55)], .05, cream)
            c.box((0, -1.05, 2.55), (2.2, .16, .16), cream, .03); [c.box((g * .95, -.52, 2.60), (.12, 1.1, .12), cream, .03) for g in (-1, 1)]
            c.slab([(-1.05, 2.70), (1.05, 2.70), (0, 3.56)], .10, wood(FALU, tone(FALU, .8), 9, .5), (0, -1.05, 0), .02); fish(c, (0, -1.13, 2.96), .62, 0xD19A3C, 0xF0D8A0)
            for x in np.arange(-.80, .85, .20): c.box((x, -1.115, 2.72), (.035, .03, max(.04, .80 - abs(x) * .82)), tone(FALU, 1.1), .01)
        @piece('porchroof', 3.4, 2600, (0, -.12, 3.17, 90), (0, -.12, 3.17, -90), hide=lambda x, y, z, n: (x > 1.25) & (n[:, 2] < -.3))
        def _(c):   # one slope of its gable, running back into the main roof
            with c.at((0, -.63, 0), ax=40): slope(c, 1.42, 1.68, .22, (0x54423C, 0x62504A, 0x463632), snow=.05)
            c.box((0, -1.22, -.62), (2.8, .06, .13), cream, .02); icicles(c, -1.3, .9, -1.24, -.58, .27, .05, .18, .026, 3); c.rod((-1.36, 0, .62), (1.36, 0, .62), .09, snowy, k=.1)
            for g in (-1, 1):
                with c.at((g * 1.40, -.63, -.04), ax=40): c.box((0, 0, -.10), (.06, 1.72, .19), cream, .02)
        @piece('own', 2.4, 4200, (2.1, -.55, 0, 0), block=True)
        def _(c):   # firewood under its own little snow, an axe in the block
            rng = np.random.default_rng(5)
            for r in range(4):
                for k in range(7): c.rod((-.62 + k * .205 + .1 * (r % 2), -.20, .10 + r * .175), (-.62 + k * .205 + .1 * (r % 2), .22, .10 + r * .175), .088 + rng.uniform(-.012, .008), lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 1, 50, .6)(x, y, z), 0xD9B27C, (y < -.24).astype(float)))
            [c.box((g * .86, 0, 0), (.08, .10, .92), oak(2), .015) for g in (-1, 1)]; snowcap(c, -.84, .84, -.28, .28, .76, .13, .06, .025, 6)
    if KEY == 'cotc':
        @piece('own', 2.6, 5200, (1.75, -.60, 0, -4), block=True)
        def _(c): barrel(c, (-.35, 0, 0)); coil(c, (.32, -.06, 0), .21, 5); [buoy(c, (.32 + .22 * i, .16, .20), *FLOATS[i + 2], .16, .10) for i in range(2)]; c.rod((-.02, .22, 0), (.12, .30, 1.5), .022, oak(2)); c.line([(.12, .30, 1.5), (.14, .27, 1.62), (.05, .18, 1.62), (.03, .16, 1.54)], .014, IRON)   # a gaff
        @piece('oars', 2.8, 2200, (0, 0, .55, 0))
        def _(c):   # crossed over the attic windows
            for g in (-1, 1):
                with c.at((0, -.09 - .04 * (g > 0), 4.55), ay=g * 62): c.rod((0, 0, -.62), (0, 0, .75), .024, oak(2)); c.box((0, 0, -1.02), (.15, .035, .46), 0xF0E8D8, .015); c.box((0, 0, -.90), (.155, .04, .10), 0xC23A2E, .015)
    if KEY == 'cotd':
        @piece('own', 2.6, 5600, (1.55, -.70, 0, 0), block=True)
        def _(c):   # a bench with a knitted throw and a pair of boots
            bench(c, 1.5, 0x9A6C42, 0x6A4526); c.P(lambda x, y, z: smax(np.abs(np.maximum(np.abs(y + .02) - .21, 0) + np.maximum(z - .47, 0) - np.maximum(.45 - z, 0) * 0 - .012) - .016, np.maximum(np.abs(x - .38) - .24, .22 - z), .01), stripes(0xB8433A, 0xF0E8D8, .11), (.10, .66, -.28, .24, .2, .54), .006)
            for x in (-.42, -.22): c.ball((x, -.36, .05), (.055, .12, .055), 0x34302E, .02); c.cyl((x, -.31, .04), .055, .24, 0x34302E, .012, r1=.062); c.torus((x, -.31, .28), .055, .012, 0xC98E4E)
        @piece('wreath', 1.8, 2400, (dx, -.12, FL + 1.35, 0))
        def _(c): leaf_wreath(c, .17)


# ---------------------------------------------------------------- the carrot farm by the brook under the train's bridge (falls_course.py FARM_*)
if KEY == 'farm':   # a red farmhouse, five rows of carrots before it, what they are pulled and carted with
    W2, D, FL, H, SIZE = 2.9, 4.8, .45, 2.5, 4096; CARROT, CARROT2, TOPS = 0xF07F22, 0xC95A14, (0x4E8A3A, 0x3A7030, 0x6BA548)
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 47, FALU, 0x4E4540, (-1.3, 1.0, 2.05), [('x', 1.2, 0, 1.25, 1.4, 1.15), ('x', 0, 0, 3.45, .8, .9), ('y', 1.5, -1, 1.3, .85, 1.1), ('y', 3.4, -1, 1.3, .85, 1.1), ('y', 2.4, 1, 1.3, .85, 1.1), ('b', 0, 0, 1.3, .85, 1.1)], curtain=0xE0A62C, sills=('plant', 'cat', 'lamp', 'jar'), chim=(1.35, 3.3), doorcol=0x5F8C5A)
    def carrot(c, at=(0, 0, 0), l=.42, r=.085, ax=0, az=0, tops=True):   # lying along its own -Z, its crown on `at`
        with c.at(at, ax=ax, az=az):
            c.lathe([(0, -l), (r * .28, -l * .86), (r * .72, -l * .45), (r, -.05), (r * .82, 0), (0, .015)], lambda x, y, z: mix(paint(len(x), CARROT), CARROT2, .6 * ss(np.sin(z * 95 + 1.5 * np.sin(np.arctan2(y, x) * 2)), .55, 1)), r=.012)
            if tops: [c.line([(0, 0, 0), (.05 * math.cos(a), .05 * math.sin(a), .13), (.13 * math.cos(a), .13 * math.sin(a), .24)], .018, TOPS[i % 3], .008, n=3) for i, a in enumerate(np.linspace(0, 5, 5))]
    X0, X1, ROWS = -2.4, 6.0, [-2.9 - 1.05 * k for k in range(5)]; rng = np.random.default_rng(12)
    @piece('bed', 6, 1500, *[((X0 + X1) / 2, y, 0, 180 * (i % 2)) for i, y in enumerate(ROWS)])
    def _(c):   # a ridge of dark earth, crumbly, snow left along its foot
        L = (X1 - X0) / 2; h = lambda x, y: .22 * np.exp(-(y / .27) ** 2) * ss(L - np.abs(x), .0, .45) + .02 + .025 * noise(x, y, x * 0, 5) + .012 * noise(x, y, x * 0, 16)
        c.P(lambda x, y, z: smax(smax(np.maximum(z - h(x, y), -.14 - z), np.abs(x) - L, .10), np.abs(y) - .47, .06), lambda x, y, z: mix(mix(paint(len(x), 0x5A3D29), 0x3E291B, ss(noise(x, y, z, 9), -.2, .9)), SNOW, .95 * ss(np.abs(y) + .06 * noise(x, y, z * 0, 3), .33, .40)), (-L - .05, L + .05, -.5, .5, -.15, .36), .02)
    grown = [(x + rng.uniform(-.07, .07), y + rng.uniform(-.03, .03), .20, rng.uniform(0, 360), rng.uniform(.85, 1.25)) for k, y in enumerate(ROWS) for x in np.arange(X0 + .35, X1 - .2, .46) if not (k == 4 and x > 3.4)]   # the last row is being pulled
    @piece('carrot', 1.2, 300, *grown)
    def _(c):   # a fat orange shoulder out of the earth under its feathery top
        c.ball((0, 0, .0), (.105, .105, .085), CARROT, .01)
        for i in range(9):
            a = i * 2.4; q = .10 + .12 * (i % 3) / 2; h = .46 - .07 * (i % 3); c.line([(0, 0, .06), (q * .4 * math.cos(a), q * .4 * math.sin(a), h * .55), (q * math.cos(a), q * math.sin(a), h)], .017, TOPS[i % 3], .012, n=3)
            for t in (.62, .82, 1): c.ball((q * t * math.cos(a), q * t * math.sin(a), h * t), (.050, .050, .032), TOPS[(i + 1) % 3], .01)
    @piece('pulled', 2, 2600, (4.7, ROWS[4], .0, 0))
    def _(c):   # the bare end of that row: a heap just out of the ground, the fork stood in the earth
        for i in range(9): carrot(c, (-.75 + .19 * i, .02 * (i % 3), .31 + .05 * (i % 2)), .40, .08, 78 + 6 * (i % 2), 14 * math.sin(i * 5))
        c.rod((1.05, .05, .05), (1.12, .05, 1.10), .022, oak(2)); c.rod((1.02, .05, 1.10), (1.22, .05, 1.10), .022, oak(0)); c.box((1.05, .05, .24), (.24, .03, .04), IRON, .01); [c.rod((1.05 + g * .09, .05, .26), (1.04 + g * .09, .05, .06), .012, IRON) for g in (-1, 0, 1)]
    @piece('scarecrow', 2.6, 4200, (1.6, -5.52, .05, -8))
    def _(c):
        sh_ = lambda x, y, z: mix(mix(paint(len(x), 0x4F6F88), 0x34506A, .8 * (np.sin(x * 46) > .3)), 0xE8DCC0, .55 * (np.sin(z * 46) > .7)); straw = lambda x, y, z: mix(paint(len(x), 0xE2BE68), 0xB98F3E, ss(noise(x * 3, y * 3, z, 24), -.2, .8))
        c.rod((0, 0, -.2), (0, 0, 1.75), .045, oak(2)); c.rod((-.72, .02, 1.36), (.72, .02, 1.36), .034, oak(0))
        c.lathe([(0, .74), (.24, .74), (.20, 1.05), (.17, 1.40), (.09, 1.47), (0, 1.47)], sh_, r=.03, k=.02); [c.rod((g * .12, 0, 1.37), (g * .54, 0, 1.33), .085, sh_, .095, k=.03) for g in (-1, 1)]
        for g in (-1, 1): [c.rod((g * .56, 0, 1.33), (g * (.70 + .02 * k), .05 * (k - 1), 1.27 + .04 * (k % 2)), .020, straw, .008) for k in range(4)]
        for k in range(9): a = k * .7; c.rod((.18 * math.cos(a), .18 * math.sin(a), .78), (.23 * math.cos(a), .23 * math.sin(a), .60 - .04 * (k % 2)), .024, straw, .010)
        c.ball((0, -.01, 1.66), (.17, .16, .19), 0xDCC292, .02); c.torus((0, 0, 1.47), .125, .050, 0xB8433A); c.box((.09, -.14, 1.12), (.11, .05, .34), 0xB8433A, .02)
        [c.ball((g * .06, -.155, 1.70), .021, 0x2A2320) for g in (-1, 1)]; c.rod((0, -.15, 1.655), (0, -.30, 1.63), .028, CARROT, .008); c.line([(-.07, -.145, 1.59), (0, -.165, 1.565), (.07, -.145, 1.59)], .009, 0x2A2320)
        c.lathe([(0, 1.79), (.32, 1.75), (.32, 1.78), (.17, 1.82), (.14, 1.99), (0, 2.02)], straw, r=.012); c.torus((0, 0, 1.83), .165, .022, 0xB8433A); c.ball((0, 0, 2.01), (.13, .13, .05), snowy, .02)
    @piece('cart', 3, 6200, (-4.0, -3.4, 0, 24), block=True)
    def _(c):   # a two-wheeled handcart heaped with carrots
        q = grain(0x6E8F6A, 0x4C6B4A, 0, 28, .4)
        c.box((0, 0, .52), (1.30, .82, .06), q, .02); [c.box((0, g * .40, .56), (1.34, .06, .30), q, .02) for g in (-1, 1)]; [c.box((g * .65, 0, .56), (.06, .82, .30), q, .02) for g in (-1, 1)]
        for g in (-1, 1):
            c.torus((.12, g * .52, .42), .37, .040, oak(), axis=1); c.cyl((.12, g * .52, .37), .07, .10, IRON, .02); [c.rod((.12, g * .52, .42), (.12 + .36 * math.cos(a), g * .52, .42 + .36 * math.sin(a)), .021, oak(2)) for a in np.arange(8) * tau / 8]
            c.rod((-.6, g * .30, .60), (-1.50, g * .27, .74), .030, oak())
        c.rod((.12, -.55, .42), (.12, .55, .42), .035, IRON); c.rod((-1.45, -.30, .74), (-1.45, .30, .74), .028, oak(1)); c.rod((-.55, 0, .02), (-.55, 0, .54), .035, oak(2))
        c.ball((0, 0, .74), (.60, .36, .17), CARROT2, .02); r_ = np.random.default_rng(3)
        for i in range(30): x, y = r_.uniform(-.50, .50), r_.uniform(-.28, .28); carrot(c, (x, y, .93 - .35 * x * x - .8 * y * y + .02 * (i % 3)), .36, .075, 90 + r_.uniform(-14, 14), r_.uniform(0, 360), i % 3 == 0)
    @piece('crates', 2.6, 5200, (.35, -.62, 0, 0), block=True)
    def _(c):   # by the step, washed and bunched, and the rain barrel
        for i, (x, z, a) in enumerate(((0, 0, 3), (.72, 0, -5), (.32, .36, 6))):
            crate(c, (x, 0, z), (.62, .46, .34), yaw=a); [carrot(c, (x - .22 + .11 * k, .14, z + .36 + .02 * (k % 2)), .34, .06, 82, 5 * math.sin(k * 3 + i)) for k in range(5) if i > 0 or k < 1]
        barrel(c, (1.75, .08, 0))
    @piece('carrotsign', 2.6, 2600, (0, -.05, TOP + 2.05, 0))
    def _(c):   # carved in the gable
        with c.at((0, -.05, 0), ay=58): c.slab([(0, -.62), (.07, -.48), (.17, -.02), (.19, .16), (.12, .27), (-.12, .27), (-.19, .16), (-.17, -.02), (-.07, -.48)], .10, CARROT, r=.03); [c.box((.04 * g, -.055, z), (.12, .02, .022), CARROT2, .006) for g, z in ((1, .10), (-1, -.06), (1, -.22))]; [c.rod((0, 0, .24), (.17 * g, 0, .56 - .07 * abs(g)), .045, TOPS[g % 3], .028) for g in (-1, 0, 1)]
    F_ = [(x, -8.05, 0, 0) for x in np.arange(-1.35, 7, 2.1)] + [(7.05, y, 0, 90) for y in np.arange(-7.0, -1, 2.1)]
    @piece('fence', 3.6, 900, *F_)
    def _(c):   # two rails between posts, snow along the top one
        for x in (-1.05, 1.05): c.box((x, 0, -.5), (.13, .13, 1.32), weathered(2), .03); c.ball((x, 0, .84), (.09, .09, .05), snowy, .02)
        for z, k in ((.28, .02), (.60, -.02)): c.rod((-1.08, -.02, z + k), (1.08, -.02, z - k), .050, weathered(0))
        c.rod((-.95, -.02, .665), (.95, -.02, .640), .040, snowy, k=.03)
    @piece('frame', 3, 2600, (-4.6, -6.3, 0, 90), (-6.4, -6.3, 0, 90))
    def _(c):   # a cold frame for the seedlings: a plank box, its glass lid sloping to the sun
        q = oak(); [c.box((0, g * .55, -.1), (1.9, .07, .42 + .14 * (g > 0)), q, .02) for g in (-1, 1)]; [c.box((g * .93, 0, -.1), (.07, 1.1, .46), q, .02) for g in (-1, 1)]
        with c.at((0, 0, .41), ax=7):
            c.box((0, 0, -.01), (1.84, 1.10, .025), lambda x, y, z: mix(mix(paint(len(x), 0xBFDCE0), 0x7FAE74, .75 * ss(noise(x, y, z * 0, 7), -.1, .5)), 0xE8F4F4, .5 * ss(np.sin((x + y) * 5), .75, 1)), .008)
            [c.box((x, 0, 0), (.055, 1.16, .05), cream, .015) for x in (-.93, -.31, .31, .93)]; [c.box((0, y, 0), (1.92, .06, .05), cream, .015) for y in (-.56, .56)]
        snowcap(c, -.90, .90, .32, .56, .50, .07, .03, .015, 5)
    for x, y, _, a in F_: SOLID.append((x, y, -.5, *((2.2, .16) if not a else (.16, 2.2)), 1.35))
    SOLID.append((1.6, -5.52, 0, .4, .3, 1.9)); SOLID.extend((x, -6.3, 0, 1.2, 1.95, .5) for x in (-4.6, -6.4))
    VIEWS = {'front': ((1.5, -21, 9), (0, -2, 1)), 'field': ((4.5, -10.5, 2.4), (1, -4, .6)), 'left': ((-10, -9, 4), (0, -2, 1.4)), 'close': ((-1.6, -6.6, 1.9), (-3.8, -3.0, .7)), 'door': ((1.5, -4.6, 2.0), (0, 0, 1.5))}


# ---------------------------------------------------------------- the net loft, the smokehouse, the sauna
if KEY == 'netloft':
    W2, D, FL, H = 3.0, 5.0, .45, 4.7
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 38, 0xDDD3BE, 0x4A4648, None, [('x', -1.9, 0, 3.55, .85, 1.1), ('x', 1.9, 0, 3.55, .85, 1.1), ('x', 0, 0, 5.75, .7, .75), ('y', 1.4, -1, 1.3, .85, 1.1), ('y', 3.6, -1, 1.3, .85, 1.1), ('y', 1.4, 1, 3.6, .85, 1.1), ('y', 3.6, 1, 3.6, .85, 1.1), ('b', -1.2, 0, 1.3, .85, 1.1), ('b', 1.2, 0, 3.6, .85, 1.1)], curtain=0x4F6F88, sills=('jar', None, 'lamp', 'boat', None), chim=(-1.4, 3.9))
    def leaves(c, w, h, col):   # a pair of braced doors, middle on the origin
        s = grain(col, tone(col, .70), 2, 26, .5); n = 4
        for g in (-1, 1):
            for k in range(n): c.box((g * w / 2 * (k + .5) / n, -.03, .02), (w / 2 / n - .012, .09, h - .04), s, .018)
            for z in (.12, h - .28): c.box((g * w / 4, -.09, z), (w / 2 - .06, .05, .14), cream, .02); c.box((g * (w / 2 - .20), -.125, z + .04), (.36, .02, .06), IRON, .01)
            c.line([(g * .08, -.09, .20), (g * (w / 2 - .08), -.09, h - .22)], .05, cream, n=1); c.line([(g * .10, -.13, h * .42), (g * .10, -.18, h * .44), (g * .10, -.18, h * .52), (g * .10, -.13, h * .54)], .016, IRON); c.box((g * (w / 2 + .08), -.03, -.02), (.17, .15, h + .06), cream, .03)
        c.box((0, -.04, h), (w + .44, .17, .18), cream, .03); c.box((0, -.08, h + .16), (w + .56, .26, .06), cream, .022); snowcap(c, -w / 2 - .24, w / 2 + .24, -.19, .0, h + .21, .08, .04, .014, 6)
    @piece('bigdoors', 3.2, 4600, (0, 0, FL, 0))
    def _(c): leaves(c, 2.3, 2.35, 0x8E3A2C)
    @piece('loftdoor', 2.4, 2800, (0, 0, FL + 3.0, 0))
    def _(c): leaves(c, 1.15, 1.55, 0x8E3A2C)
    @piece('hoist', 2.8, 2600, (0, 0, TOP + .18, 0))
    def _(c):   # the beam over the loft door, a pulley, a net bundle on the hook
        c.box((0, -.55, -.12), (.17, 1.5, .19), tar(1), .03); c.torus((0, -1.12, -.24), .12, .036, IRON, axis=0); c.rod((0, -1.0, -.24), (0, -1.0, -1.35), .014, hemp); c.torus((0, -1.0, -1.40), .05, .014, IRON, axis=1)
        c.ball((0, -1.0, -1.78), (.27, .25, .33), lambda x, y, z: mix(paint(len(x), 0x3F6B62), 0x2A4A44, ss(np.abs(np.sin((x + z) * 26)) * np.abs(np.sin((x - z) * 26)), .15, .5)), .03, .02, 14); [c.ball((.18 * math.cos(a), -1.0 + .18 * math.sin(a) - .02, -1.92 + .10 * (i % 2)), .055, 0xE0843C) for i, a in enumerate((0, 1.4, 2.7, 4.2, 5.4))]
        snowcap(c, -.09, .09, -1.28, -.05, .07, .07, .03, .012, 7)
    @piece('drynet', 4, 7800, (W2 + .05, D / 2, FL + .15, 90))
    def _(c):   # a net hung out along the wall from a pole, floats along its top edge
        c.rod((-2.05, -.16, 2.62), (2.05, -.16, 2.62), .035, oak()); [c.line([(x, .02, 2.45), (x, -.10, 2.50), (x, -.18, 2.58)], .025, IRON) for x in (-1.7, 0, 1.7)]
        net(c, lambda x, y, z: y + .17 + .05 * np.sin(x * 3.1) * (2.7 - z) / 2, (-1.95, 1.95, -.32, -.02, .55, 2.66), 0x3A7A6E, .19, .014)
        for i, x in enumerate(np.linspace(-1.85, 1.85, 12)): c.ball((x, -.19, 2.62), (.085, .06, .06), (0xE0843C, 0xE8B45C)[i % 2])
        for i, x in enumerate(np.linspace(-1.8, 1.8, 9)): c.ball((x, -.18 - .05 * math.sin(x * 3.1), .56), (.05, .035, .05), 0x6A7276)
        snowcap(c, -1.9, 1.9, -.20, -.12, 2.68, .05, .022, .012, 9)
    @piece('stairs', 4, 5200, (-W2 - .05, 0, 0, 0))
    def _(c):   # an outside stair up the left wall to the loft
        q = weathered()
        for k in range(13): c.box((-.48, .35 + k * .27, .28 + k * .235), (.92, .30, .055), weathered(), .014)
        for x in (-.05, -.92): c.line([(x, .22, .10), (x, .35 + 12.4 * .27, .20 + 12.4 * .235)], .06, q, n=1)
        for y in (1.6, 3.45): c.box((-.92, y, -.5), (.10, .10, .5 + .28 + (y - .35) / .27 * .235), q, .02)
        c.line([(-.95, .30, 1.15), (-.95, .35 + 12.4 * .27, 1.12 + 12.4 * .235)], .038, q, n=1); [c.rod((-.95, .35 + k * .27, .30 + k * .235), (-.95, .35 + k * .27, 1.18 + k * .235), .024, q) for k in range(0, 13, 2)]
        c.box((-.48, 4.25, 3.33), (.95, 1.2, .07), weathered(1), .015); [c.box((-.92, y, -.5), (.10, .10, 4.8), q, .02) for y in (3.75, 4.8)]; c.rod((-.95, 3.7, 4.27), (-.95, 4.85, 4.27), .036, q); c.rod((-.95, 4.82, 4.27), (0, 4.82, 4.27), .036, q)
        for k in (1, 4, 7, 10): c.ball((-.75, .35 + k * .27, .34 + k * .235), (.20, .12, .045), snowy, .03)
    SOLID.append((-W2 - .55, 2.6, -.5, 1.05, 4.6, 3.4))
    @piece('own', 2.8, 6200, (-2.25, -.70, 0, 4), (2.2, -.75, 0, 178), block=True)
    def _(c): barrel(c, (-.42, .05, 0)); crate(c, (.28, 0, 0), (.72, .50, .34)); [c.ball((.28 + .15 * i, .06 * (-1) ** i, .34), .095, FLOATS[i + 2][0], .01) for i in range(-2, 3)]; coil(c, (-.42, .05, .74), .16, 3)
if KEY == 'smoke':
    W2, D, FL, H = 1.55, 3.0, .35, 2.5
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 50, TAR, 0x3E3634, (-.55, .85, 1.85), [('x', .75, 0, 1.35, .55, .6)], doorcol=0x6A4526, tar_=True, curtain=0x8E3A2C, sills=(None,), OV=.40)
    @piece('vent', 2.4, 2600, (0, D / 2, RIDGE - .12, 0))
    def _(c):   # a slatted hood on the ridge, smoke seeping out of it
        q = tar(0); [c.box((g * .24, 0, 0), (.06, .95, .50), q, .015) for g in (-1, 1)]; [c.box((0, g * .45, 0), (.5, .06, .50), q, .015) for g in (-1, 1)]; [c.box((g * .28, 0, .16 + k * .11), (.04, .86, .06), 0x7A5F48, .012) for k in range(3) for g in (-1, 1)]
        for g in (-1, 1):
            with c.at((g * .20, 0, .60), ay=g * 40): c.box((0, 0, -.02), (.56, 1.2, .05), q, .014); c.box((0, 0, .03), (.50, 1.14, .08), snowy, .035)
    SMOKE.append((0, D / 2, RIDGE + .55))
    @piece('hanging', 2.4, 6800, (0, -.02, FL + 2.18, 0))
    def _(c):   # the day's fish on a rail under the eave
        c.rod((-1.4, -.30, 0), (1.4, -.30, 0), .026, oak()); [c.line([(x, .0, .08), (x, -.18, .10), (x, -.30, .04)], .018, IRON) for x in (-1.25, .0, 1.25)]
        for i, x in enumerate((-1.18, -.98, .20, .40, .60, .80, 1.0, 1.18)): c.rod((x, -.30, 0), (x, -.30, -.10), .008, hemp); fish(c, (x, -.30, -.27), .40 + .05 * (i % 3), (0xB07A3E, 0x9A6430, 0xC08A48)[i % 3], 0xD8A860, 90 * 0 + 12 * (i % 2), True)
    @piece('own', 2.4, 5200, (1.05, -.60, 0, 0), block=True)
    def _(c):   # alder logs for the smoke
        for r in range(3):
            for k in range(4 - r): c.rod((-.30 + k * .20 + .1 * r, -.22, .10 + r * .17), (-.30 + k * .20 + .1 * r, .24, .10 + r * .17), .092, lambda x, y, z: mix(grain(0x8A7A68, 0x5A4C40, 1, 50, .6)(x, y, z), 0xD49A62, (y < -.26).astype(float)))
        c.ball((.0, .0, .55), (.16, .2, .05), snowy, .03)
if KEY == 'sauna':
    R, L_, ZC = 1.28, 3.4, 1.42; stave = 26
    def tub(x, y, z): return np.hypot(x, z - ZC)
    @piece('barrel', 4.4, 9500, (0, 0, 0, 0), hide=lambda x, y, z, n: (np.hypot(x, z - ZC) < R - .10) & (y > .62) & (y < L_ - .1))
    def _(c):   # staves round a barrel, a porch cut into its front, the wall set back .6
        a = lambda x, z: np.arctan2(z - ZC, x) / tau * stave
        c.P(lambda x, y, z: smax(np.abs(tub(x, y, z) - R + .045) - .055 + .022 * (1 - ss(np.abs(a(x, z) % 1 - .5), .5, .42)), np.maximum(-y, y - L_), .015), lambda x, y, z: mix(grain(0xA87448, 0x74492A, 1, 22, .5)(x, y, z), 0x5A3A24, .45 * hash2(np.floor(a(x, z)), np.floor(a(x, z)) * 0 + 2)), (-R - .05, R + .05, 0, L_, ZC - R - .05, ZC + R + .05), .006)
        for y in (.62, L_ - .14):
            c.P(lambda x, Y, z, y=y: np.maximum(np.maximum(np.abs(Y - y) - .045 + .012 * (1 - ss(np.abs((x / .21) % 1 - .5), .5, .43)), tub(x, Y, z) - R + .05), np.minimum(np.minimum(.27 - np.abs(x + .62 * 0 - .62), np.minimum(z - ZC - .02, ZC + .56 - z)), 1) if y < 1 else -9 + 0 * x), grain(0xB98652, 0x84592E, 2, 26, .5), (-R, R, y - .06, y + .06, ZC - R, ZC + R), .006)
        for y in (.10, 1.25, 2.35, L_ - .10): c.P(lambda x, Y, z, y=y: np.maximum(np.abs(tub(x, Y, z) - R - .018) - .014, np.abs(Y - y) - .045), IRON, (-R - .05, R + .05, y - .05, y + .05, ZC - R - .05, ZC + R + .05), .004)
        c.box((0, .32, ZC - .98), (1.55, .60, .06), weathered(0), .015)
    @piece('cradle', 3.4, 2200, (0, 0, 0, 0))
    def _(c):
        for y in (.45, L_ - .5): c.P(lambda x, Y, z, y=y: np.maximum(np.maximum(np.abs(Y - y) - .10, np.maximum(np.abs(x) - 1.12, np.maximum(-.6 - z, z - .72))), R + .012 - tub(x, Y, z)), tar(0), (-1.15, 1.15, y - .11, y + .11, -.6, .74), .01)
        for k in range(2): c.box((-.35, -.24 - k * .30, -.3), (1.0, .28, .44 + .30 - k * .20), stony(STONES[0], STONES[1], 9, .6), .04, .01, .006)
    @piece('snow', 3.6, 1500, (0, 0, 0, 0))
    def _(c): c.P(lambda x, y, z: smax(np.abs(tub(x, y, z) - R - .07) - .07 - .02 * noise(x, y, z * 0, 3), np.maximum(ZC + R * .52 + .10 * np.sin(y * 3) - z, np.maximum(.03 - y, y - L_ + .03)), .07), snowy, (-R, R, 0, L_, ZC, ZC + R + .22), .02); [c.rod((g * (R * .86), y, ZC + R * .5), (g * (R * .86), y, ZC + R * .5 - .1 - .07 * (i % 3)), .026, ICE, .008, k=.03) for i, y in enumerate(np.arange(.15, L_, .3)) for g in (-1, 1)]
    @piece('door', 2, 2600, (-.35, .57, ZC - .92, 0))
    def _(c): plank_door(c, .80, 1.72, 0xB98652)
    @piece('port', 1.6, 1400, (.62, .57, ZC + .29, 0))
    def _(c): c.torus((0, 0, 0), .29, .05, tar(0), axis=1); c.box((0, 0, -.27), (.04, .05, .54), TAR, .01); c.box((0, 0, -.02), (.54, .05, .04), TAR, .01)
    ROOMS.append(((.56, .56, (.62, .57, ZC + .01, 0)), dict(wall=0xE88A3C, m=.05)))
    @piece('stovepipe', 2, 1500, (.55, 2.6, ZC + 1.05, 0))
    def _(c): c.cyl((0, 0, 0), .085, .95, IRON, .01); c.lathe([(0, 1.02), (.18, 1.02), (.03, 1.14), (0, 1.14)], IRON, r=.01); [c.rod((g * .06, 0, .9), (g * .06, 0, 1.05), .012, IRON) for g in (-1, 1)]; c.torus((0, 0, .18), .13, .06, snowy, k=.04)
    SMOKE.append((.55, 2.6, ZC + 2.25))
    @piece('own', 2.2, 4600, (1.55, -.1, 0, 0), block=True)
    def _(c):   # a bucket and ladle, birch whisks, a towel rail
        c.cup((0, -.2, 0), .17, .28, oak(2), .025, .14, fill=0x7FA0B0); c.torus((0, -.2, .20), .165, .012, IRON); c.rod((.08, -.2, .2), (.24, -.3, .52), .014, oak(2))
        [c.rod((g * .42, .25, 0), (g * .42, .25, 1.25), .034, oak(2)) for g in (-1, 1)]; c.rod((-.5, .25, 1.12), (.5, .25, 1.12), .028, oak())
        c.P(lambda x, y, z: smax(np.abs(np.abs(y - .25) - .032) - .012, np.maximum(np.abs(x + .14) - .17, np.maximum(.58 - z, z - 1.15)), .01), stripes(0xF0E8D8, 0xB8433A, .16, 2, .75), (-.33, .05, .18, .32, .56, 1.17), .01)
        for i in range(16): a = i * 2.4; c.rod((.26, .24, 1.05), (.26 + .10 * math.cos(a) * (i % 4) / 3, .24 + .06 * math.sin(a), .70 + .02 * (i % 3)), .020, (GREEN, GREEN3)[i % 2], .012, k=.006)
    @piece('drift', 2.6, 260, (-1.25, 1.2, 0, -90), (1.25, 2.4, 0, 90), (0, L_ + .2, 0, 180))
    def _(c): drift(c)
    SOLID += [(0, L_ / 2 + .3, 0, 2.4, L_ - .5, 2.7)]
    VIEWS['front'] = ((-2.5, -5.5, 2.2), (0, .5, 1.3))


# ---------------------------------------------------------------- the harbour, and in its space the bait shop and the boathouse
AT = {'bait': (5.8, -3.25), 'boat': (-6.4, -9.25)}   # the middle of each front wall: the shop faces the land (turned 180), the boathouse the lake
QX, QY, BAY = (-9.6, 9.6), (-3.2, 1.6), 2.4
if KEY == 'harbour':
    SIZE = 4096
    decks = [(x, y) for x in np.arange(QX[0] + BAY / 2, QX[1], BAY) for y in (-2.0, .4)] + [(0, y) for y in (-4.4, -6.8, -9.2)] + [(0, -11.6), (-2.4, -11.6)]
    @piece('deck', 3.6, 1500, *[(x, y, 0, 180 * ((i * 7 // 3) % 2) + (90 if y < -3.3 and x == 0 and y > -11 else 90)) for i, (x, y) in enumerate(decks)], vox=.0028)
    def _(c):   # a 2.4 m bay: ten planks on three beams
        rng = np.random.default_rng(3)
        for k in range(8):
            t = rng.uniform(.86, 1.1); q = grain(tone(0x94806A, t), tone(0x6A5744, t), 0, 26, .5); y = -1.05 + k * .30
            c.box((rng.uniform(-.012, .012), y, DECK - .085 + rng.uniform(-.004, .004)), (2.40, .272, .085), q, .02, .003, .003); [c.ball((x, y + g * .07, DECK + .002), (.016, .016, .008), IRON) for x in (-1.02, 0, 1.02) for g in (-1, 1)]
        for x in (-1.02, 0, 1.02): c.box((x, 0, DECK - .27), (.15, 2.40, .18), tar(1), .025)
    SOLID += [(0, -.8, -.4, 19.2, 4.8, DECK + .4), (0, -6.8, -.4, 2.4, 7.2, DECK + .4), (-1.2, -11.6, -.4, 4.8, 2.4, DECK + .4)]
    piles = [(x, y) for x in np.arange(-9.5, 9.6, 2.375) for y in (-3.12,) if not (-8.9 < x < -3.9 or 3.3 < x < 8.3 or abs(x) < 1)] + [(g * 1.14, y) for y in (-4.6, -6.9, -9.2) for g in (-1, 1)] + [(1.14, -12.7), (-1.2, -12.7), (-3.5, -12.7), (-3.5, -10.5)]
    @piece('pile', 2.8, 1500, *[(x, y, 0, 40 * i, 1) for i, (x, y) in enumerate(piles)])
    def _(c):   # a round pile, wet and mossy at the water, capped with snow
        q = lambda x, y, z: mix(mix(grain(0x7E6650, 0x4E3D30, 2, 34, .6)(x, y, z), 0x2E332C, .85 * ss(-z, -.42, -.10)), 0xDCE8F0, .9 * ss(noise(x, y, z, 24), .1, .7) * bump(z, .12, .045))
        c.rod((0, 0, -.5), (.02, 0, DECK + .82), .125, q, .115); c.torus((.015, 0, DECK + .62), .125, .020, hemp); c.torus((.015, 0, DECK + .58), .125, .020, hemp); c.ball((.02, 0, DECK + .93), (.145, .145, .085), snowy, .02)
    under = [(x, y) for x in np.arange(-9.4, 9.5, 2.35) for y in (-.8, 1.45)] + [(x, -3.0) for x in (-8.2, -5.9, -3.9, 3.6, 5.8, 8.0)]
    @piece('stub', 2.4, 420, *[(x, y, 0, 0) for x, y in under])
    def _(c): c.rod((0, 0, -.5), (0, 0, DECK - .22), .12, tar(2))
    @piece('swag', 2.6, 700, *[(g * 1.14, y, 0, 90) for y in (-5.75, -8.05) for g in (-1, 1) if not (g > 0 and y < -7)], (-2.35, -12.7, 0, 0), (-3.5, -11.6, 0, 90))
    def _(c): rope(c, [(-1.05, 0, DECK + .60), (-.5, 0, DECK + .42), (0, 0, DECK + .36), (.5, 0, DECK + .42), (1.05, 0, DECK + .60)], .026)
    @piece('edgesnow', 3, 620, (-9.2, .3, DECK, 90), (-7.6, 1.42, DECK, 0), (-3.0, 1.42, DECK, 5), (3.6, 1.45, DECK, 0), (9.2, -1.0, DECK, 88), (-2.7, -2.95, DECK, 0), (-.98, -5.7, DECK, 92, .8), (1.0, -10.3, DECK, 90, .8), (-3.3, -11.7, DECK, 90, .8), (2.3, -2.95, DECK, 4, .8))
    def _(c): c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.03), (1.05, .17 + .05 * np.sin(x * 4.1), .085)) - .05 * noise(x, y, z * 0, 6), snowy, (-1.15, 1.15, -.3, .3, -.01, .16), .02)
    @piece('gangway', 3.6, 3200, (0, 1.6, 0, 0))
    def _(c):   # down to the land, cleats across it
        a = math.degrees(math.atan2(DECK - .20, 2.9))
        with c.at((0, 1.42, (DECK + .20) / 2 - .05), ax=-a):
            for x in np.arange(-1.05, 1.1, .30): c.box((x, 0, -.04), (.275, 3.05, .08), grain(tone(0x94806A, .9 + .15 * math.sin(x * 9)), 0x6A5744, 1, 26, .5), .02)
            for y in np.arange(-1.3, 1.4, .43): c.box((0, y, .035), (2.2, .07, .035), tar(0), .012)
        for g in (-1, 1): c.rod((g * 1.12, 2.7, -.3), (g * 1.12, 2.7, 1.02), .06, weathered(2)); c.line([(g * 1.12, .05, DECK + .78), (g * 1.12, 1.4, .98), (g * 1.12, 2.7, .92)], .024, hemp); c.ball((g * 1.12, 2.7, 1.05), (.08, .08, .05), snowy, .02); c.rod((g * 1.12, .02, .2), (g * 1.12, .02, DECK + .82), .07, weathered(2)); c.ball((g * 1.12, .02, DECK + .85), (.09, .09, .05), snowy, .02)
    ramp(-1.2, 1.2, 1.6, DECK, 4.6, .16)
    @piece('sidesteps', 3, 1500, (7.2, 1.6, 0, 180), (-8.2, 1.6, 0, 180))
    def _(c):
        for k in range(2): c.box((0, -.16 - k * .30, DECK - .27 - k * .24), (1.5, .32, .07), weathered(), .02)
        for g in (-1, 1): c.line([(g * .66, .0, DECK - .22), (g * .66, -.62, .16)], .06, tar(1), n=1)
    for x in (7.2, -8.2): ramp(x - .75, x + .75, 1.6, DECK, 2.6, .16)
    lamps = [(-1.14, -3.45), (-1.14, -10.25), (9.2, 1.2), (-9.2, 1.2), (2.35, 1.2)]
    @piece('lamppost', 2.6, 2400, *[(x, y, DECK, a) for (x, y), a in zip(lamps, (90, 90, 0, 0, 0))])
    def _(c): lamp_post(c)
    def lamp_post(c):
        q = tar(2); c.box((0, 0, -.3), (.15, .15, 2.95), q, .03); c.line([(0, 0, 2.45), (0, -.22, 2.60), (0, -.42, 2.55)], .035, q); c.ball((0, 0, 2.67), (.11, .11, .06), snowy, .02); c.rod((0, -.42, 2.55), (0, -.42, 2.44), .010, IRON)
        with c.at((0, -.42, 2.18)): c.lathe([(0, .20), (.15, .20), (.05, .30), (0, .31)], IRON, r=.008); c.cyl((0, 0, -.06), .10, .035, IRON, .008); [c.rod((.082 * math.cos(a), .082 * math.sin(a), -.04), (.082 * math.cos(a), .082 * math.sin(a), .21), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]; c.ball((0, 0, .30), (.10, .10, .035), snowy, .012)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.4, 160, *[(x + (.42 if a == 90 else 0), y - (0 if a == 90 else .42), DECK + 2.14, 0) for (x, y), a in zip(lamps, (90, 90, 0, 0, 0))])
    def _(c): c.lathe([(0, 0), (.055, 0), (.065, .10), (.045, .20), (0, .21)], 0, r=.008)
    LAMPS += [(x + (.42 if a == 90 else 0), y - (0 if a == 90 else .42), DECK + 2.2) for (x, y), a in zip(lamps, (90, 90, 0, 0, 0))]
    # things left about on the planks
    @piece('bollard', 1.8, 900, (.92, -8.4, DECK, 0), (.92, -11.9, DECK, 0), (-2.9, -10.75, DECK, 0), (2.7, -2.8, DECK, 0))
    def _(c): c.lathe([(0, 0), (.13, 0), (.10, .05), (.085, .24), (.13, .30), (.12, .37), (0, .38)], IRON, r=.012); c.torus((0, 0, .11), .105, .024, hemp); c.torus((0, 0, .155), .100, .024, hemp); c.ball((0, 0, .385), (.09, .09, .03), snowy, .012)
    @piece('gearA', 2.8, 6800, (-2.45, 1.0, DECK, -8), block=True)
    def _(c):   # crab pots and a coil
        pots(c, -.45, 0, 3, 3); pots(c, .48, .05, 2, 4); coil(c, (.05, -.52, 0), .20, 4); [buoy(c, (.48 + .2 * i, -.05, .86 + .02 * i), *FLOATS[i + 1], .14, .09) for i in (0, 1)]
    @piece('gearB', 2.6, 6200, (-.62, -9.6, DECK, 90), (3.05, .95, DECK, 170), block=True)
    def _(c):   # crates of fish on ice
        for x, y, z in ((-.40, 0, 0), (.42, .02, 0), (.38, .0, .30)):
            crate(c, (x, y, z), (.72, .46, .27)); c.box((x, y, z + .14), (.64, .39, .09), lambda X, Y, Z: mix(paint(len(X), 0xDCE8EE), 0xA9C2D0, ss(noise(X, Y, Z, 45), -.1, .6)), .02, .004, .02)
            if z or x < 0: [fish(c, (x + .02 * (k % 2), y - .13 + k * .085, z + .265 + .012 * (k % 2)), .52, (0x7F98A2, 0x8A9A74, 0x9AA6B0, 0x7A8C6A)[k], 0xE6E2D4, 180 * (k % 2) + 6 * k) for k in range(4)]
    @piece('bench', 2.6, 2400, (-5.6, .95, DECK, 0), (7.9, 1.05, DECK, 0))
    def _(c): bench(c, 1.6, 0x94806A, 0x6A5744); snowcap(c, -.75, -.2, -.18, .16, .455, .06, .03, .014, 8)
    @piece('ring', 1.8, 1500, (-1.27, -8.05, DECK + .42, -90, 1))
    def _(c): c.torus((0, 0, 0), .29, .075, lambda x, y, z: mix(paint(len(x), 0xD04A3A), 0xF4EFE4, (np.abs((np.arctan2(z, x) / (pi / 2) + .5) % 1 - .5) < .17).astype(float)), axis=1); c.torus((0, 0, 0), .375, .012, hemp, axis=1)
    EXTRA['Bait'] = [(AT['bait'][0], AT['bait'][1], 0, 180)]; EXTRA['Boathouse'] = [(*AT['boat'], 0, 0)]
    EXTRA['Trawler'] = [(2.95, -11.4, .07, 0)]; EXTRA['Skiff'] = [(-2.1, -7.4, .07, 8)]; EXTRA['Launch'] = [(-6.4, -6.95, .07, 0)]; EXTRA['Step'] = [(-4.45, -6.9, DECK), (-1.3, -10.0, DECK), (-.9, -12.3, DECK), (4.3, -2.6, DECK)]   # where you can step off a boat
    EXTRA['Fish'] = [(-1.4, -15.2, .07)]; EXTRA['Stand'] = [(-1.3, -12.2, DECK)]
    VIEWS = {'front': ((-3, -24, 7), (0, -4, 1.5)), 'land': ((4, 12, 5), (0, -4, 1)), 'pier': ((.3, -1, 2.5), (-.6, -12, 1.4)), 'gear': ((-2, -2.2, 2.3), (-2.5, 1, 1))}

if KEY == 'bait':   # own space: the hatch wall at y 0 faces -Y (the quay); its back looks over the lake
    SIZE = 4096; W2, D, H, FL = 2.6, 4.2, 3.1, DECK; HX0, HX1, HZ0, HZ1 = -2.0, .45, FL + .95, FL + 2.18
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 40, SEA, 0x4E4540, (1.55, .95, 2.05), [('x', 0, 0, FL + H + .46, .65, .65), ('y', 2.9, -1, FL + .85, 1.15, 1.15), ('y', 2.9, 1, FL + .85, 1.15, 1.15), ('b', -1.15, 0, FL + .85, 1.15, 1.15), ('b', 1.15, 0, FL + .85, 1.15, 1.15)],
                           stone=False, z0=0, doorcol=0xB8433A, curtain=0xE0B45C, sills=('boat', 'jar', 'lamp', 'plant', 'cat'), chim=(1.35, 3.0), open_front=[(HX0, HX1, HZ0, HZ1)], box=False)
    del S_.pieces['step']
    T_ = .1
    SOLID += [(-W2 + .05, D / 2, 0, .2, D, FL + H), (W2 - .05, D / 2, 0, .2, D, FL + H), (0, D, 0, 2 * W2, .2, FL + H), (0, .05, 0, 2 * W2, .2, FL + .95), (1.55, .05, 0, 2.1, .25, FL + H), (0, .05, HZ1, 2 * W2, .2, H - 2.18), (0, D / 2, 0, 2 * W2, D, FL), (-.78, -.2, 0, 2.6, .45, FL + .95)]
    @piece('booth', 4, 6200, (0, 0, 0, 0))
    def _(c):   # the room behind the hatch
        a = grain(0xC99A62, 0x9A6C42, 2, 20, .45); x0, x1, y1 = HX0 - .42, HX1 + .42, 1.95
        for k in range(12): c.box((x0 + .14 + k * (x1 - x0) / 12, y1, FL), ((x1 - x0) / 12 - .012, .07, 2.6), a, .012)
        for x in (x0, x1): c.box((x, y1 / 2 + .06, FL), (.07, y1 - .10, 2.6), a, .015)
        c.box(((x0 + x1) / 2, y1 / 2, FL), (x1 - x0, y1 + .05, .05), weathered(), .01); c.box(((x0 + x1) / 2, y1 / 2, FL + 2.55), (x1 - x0, y1 + .05, .07), a, .01)
        for z in (1.0, 1.42, 1.84): c.box(((x0 + x1) / 2, y1 - .17, FL + z), (x1 - x0 - .08, .30, .045), oak(), .012)
    @piece('goods', 2.6, 11000, ((HX0 + HX1) / 2, 1.78, FL + 1.045, 0))
    def _(c):   # tins, jars of lures, reels and floats on the shelves
        rng = np.random.default_rng(12); cols = (0xB8433A, 0x3E6FA8, 0xD8A63A, 0x5F8C7C, 0xE6DAC0, 0x7A5C8C, 0xC98E4E)
        for r in range(3):
            x = -1.45; z = r * .42
            while x < 1.42:
                k, q = rng.integers(5), cols[rng.integers(7)]; w = rng.uniform(.15, .22)
                if k == 0: c.cyl((x + w / 2, 0, z), w * .42, .16, q, .01); c.torus((x + w / 2, 0, z + .08), w * .42, .008, 0xF0E8D8, flat=4)
                elif k == 1: c.cyl((x + w / 2, 0, z), w * .40, .19, 0xA9C4C8, .015); c.cyl((x + w / 2, 0, z + .19), w * .36, .035, q, .008); c.ball((x + w / 2, -.02, z + .08), (w * .34, w * .36, .06), q)
                elif k == 2: c.box((x + w / 2, 0, z), (w - .02, .17, rng.uniform(.13, .22)), q, .012); c.box((x + w / 2, -.088, z + .04), (w - .07, .01, .06), 0xF0E8D8, .004)
                elif k == 3: c.torus((x + w / 2, 0, z + .09), .062, .024, q, axis=1); c.cyl((x + w / 2, 0, z), .02, .09, IRON, .005)
                else: buoy(c, (x + w / 2, 0, z + .12), q, 0xF0E8D8, .09, .055)
                x += w + .025
    @piece('counter', 3, 2600, ((HX0 + HX1) / 2, 0, HZ0 - .07, 0))
    def _(c): c.box((0, -.12, 0), (2.62, .62, .075), oak(), .025); [c.line([(x, -.02, -.36), (x, -.16, -.26), (x, -.36, -.02)], .035, cream) for x in (-1.1, 0, 1.1)]; [c.box((g * 1.27, -.02, .05), (.13, .15, 1.24), cream, .03) for g in (-1, 1)]; c.box((0, -.02, 1.28), (2.70, .15, .13), cream, .03)
    @piece('ontop', 2, 6400, ((HX0 + HX1) / 2, -.12, HZ0, 0))
    def _(c):   # on the counter: worm tins, a jar of minnows, scales, a brass bell
        for i in range(4): x, y, z = (-1.0 + .17 * (i % 3), -.08 + .05 * (i // 3), .11 * (i // 3)); c.cyl((x, y, z), .072, .10, (0xB8433A, 0x5F8C7C, 0xD8A63A, 0xB8433A)[i], .010); c.torus((x, y, z + .05), .072, .006, 0xF0E8D8, flat=4)
        c.cyl((-.36, -.02, 0), .12, .25, 0x9CC0CC, .02); c.cyl((-.36, -.02, .25), .10, .04, oak(), .01); [fish(c, (-.36 + .05 * math.cos(i * 2), -.115, .06 + i * .045), .09, 0x6A7E88, 0xE6E2D4, 180 * (i % 2)) for i in range(4)]
        c.box((.92, 0, 0), (.30, .24, .10), 0xB8433A, .02); c.rod((.92, 0, .10), (.92, 0, .17), .022, IRON); c.lathe([(0, .17), (.12, .17), (.15, .20), (.14, .205), (0, .185)], BRASS, (.92, 0, 0), .005); c.ball((.92, -.125, .055), (.045, .01, .035), 0xF0E8D8)
        c.lathe([(0, 0), (.07, 0), (.06, .02), (.035, .055), (.012, .07), (0, .07)], BRASS, (.42, -.12, 0), .006); c.ball((.42, -.12, .083), .012, BRASS)
    @piece('awning', 3.4, 5200, ((HX0 + HX1) / 2, 0, 0, 0))
    def _(c): awning(c, -1.42, 1.42, FL + 2.72, FL + 2.30, 1.05, 9, 0xB8433A, 0xF2EAD8)
    @piece('sign', 3, 5600, (-.05, -.05, TOP + .02, 0))
    def _(c):
        c.box((0, -.06, -.26), (4.3, .10, .54), cream, .04); c.box((0, -.10, -.21), (4.16, .09, .44), grain(0x2E4A6E, 0x20344E, 0, 40, .5), .035); c.text('BAIT & TACKLE', (0, -.15, .01), .27, 0xF2EAD8, .026); snowcap(c, -2.1, 2.1, -.13, -.02, .27, .06, .03, .012, 6)
    def trout(c, L=1.9):
        fish(c, (0, 0, 0), L, 0x5F7A4A, 0xE0A070); [c.ball((x * L, -.066 * L, z * L), .026, 0xC2453A) for x, z in ((-.1, .02), (.02, .045), (.12, .01), (-.02, -.01), (-.2, .015))]
    @piece('trout', 3, 5200, (.0, -.62, RIDGE - .55, 0), (0, D + .62, RIDGE - .55, 180))
    def _(c): trout(c); [c.rod((x, 0, .16), (x, 0, .42), .018, IRON) for x in (-.35, .35)]; c.rod((-.5, .0, .42), (.5, .0, .42), .024, IRON); c.rod((0, 0, .42), (0, .60, .42), .026, IRON)
    @piece('lakesign', 3, 3600, (0, D + .05, TOP - .10, 180))
    def _(c): c.box((0, -.06, -.26), (3.0, .10, .54), cream, .04); c.box((0, -.10, -.21), (2.86, .09, .44), grain(0xB8433A, 0x8E2E26, 0, 40, .5), .035); c.text('SMOKED FISH', (0, -.15, .01), .26, 0xF2EAD8, .026); snowcap(c, -1.45, 1.45, -.13, -.02, .27, .06, .03, .012, 6)
    @piece('board', 2, 3600, (2.35, -1.15, FL, -14), block=True)
    def _(c): chalkboard(c, [('TODAY', .70, .085, 0xF6E3A8), ('WORMS', .54, .062, 0xF2EAD8), ('MINNOWS', .43, .062, 0xF2EAD8), ('GLOW LURES', .32, .058, 0xBFE8C8)], lambda c: fish(c, (0, -.02, .20), .26, 0xF2EAD8, 0xF2EAD8))
    @piece('rods', 2.4, 4200, (-2.38, -.42, FL, 0), block=True)
    def _(c):   # a barrel of rods for hire
        barrel(c, (0, 0, 0), .24, .62, snow=False)
        for i in range(5):
            a = i * 1.26; q = (.09 * math.cos(a), .09 * math.sin(a)); e = (.30 * math.cos(a), .16 * math.sin(a)); c.rod((*q, .3), (q[0] + e[0] * .3, q[1] + e[1] * .3, .95), .020, 0xC49A62); c.rod((q[0] + e[0] * .3, q[1] + e[1] * .3, .95), (q[0] + e[0], q[1] + e[1], 2.05), .012, oak(2), .006); c.torus((q[0] + e[0] * .22, q[1] + e[1] * .22 - .03, .82), .035, .013, IRON, axis=0)
    @piece('piles', 3, 1300, *[(x, y, 0, 30 * i) for i, (x, y) in enumerate((x, y) for x in (-2.45, 0, 2.45) for y in (1.4, 2.8, 4.1))])
    def _(c): c.rod((0, 0, -.5), (0, 0, FL - .10), .14, lambda x, y, z: mix(tar(2)(x, y, z), 0x2E332C, .8 * ss(-z, -.40, -.1)))
    @piece('floats', 2.2, 3200, (W2 + .02, 1.25, FL + 1.75, 90))
    def _(c): c.box((0, -.05, 0), (1.5, .07, .10), oak(), .018); [(c.rod((x, -.13, .03), (x, -.13, -l), .009, hemp), buoy(c, (x, -.14, -l - .16), *FLOATS[i % 5], .16, .095)) for i, (x, l) in enumerate(((-.6, .18), (-.3, .42), (0, .12), (.3, .50), (.6, .25)))]
    EXTRA['Clerk'] = [(-.75, .95, FL + .05, 0)]; EXTRA['Counter'] = [(-.75, -.95, FL, 0)]; LAMPS.append((-.75, .75, FL + 2.3))
    @piece('ceillamp', 1.6, 900, (-.75, .75, FL + 2.02, 0))
    def _(c): c.rod((0, 0, .2), (0, 0, .55), .010, IRON); c.lathe([(0, .22), (.03, .22), (.17, .06), (.175, .04), (.15, .05), (.02, .18), (0, .18)], 0x5F8C7C, r=.008)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 160, (-.75, .75, FL + 2.02, 0))
    def _(c): c.ball((0, 0, .06), .062, 0)
    VIEWS = {'front': ((-1, -7, 2.8), (0, 0, 2.6)), 'hatch': ((-1.3, -2.8, 2.35), (-.7, .4, 1.95)), 'right': ((7.5, -5, 4.5), (0, 2, 2.2)), 'back': ((-4, 12, 3), (0, 3, 2.4)), 'gable': ((0, -4, 4.4), (0, 0, 4.2))}

if KEY == 'boat':   # the boathouse: open to the lake, a skiff in the slip, big doors to the quay
    W2, D, H, FL = 2.6, 6.0, 2.9, DECK; O = 1.75
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 40, FALU, 0x463C3E, None, [('y', 1.6, -1, FL + .9, .85, 1.1), ('y', 4.2, -1, FL + .9, .85, 1.1), ('y', 1.6, 1, FL + .9, .85, 1.1), ('y', 4.2, 1, FL + .9, .85, 1.1), ('x', 0, 0, FL + H + .3, .8, .8)], stone=False, z0=0, curtain=0xE6DAC0, sills=(None, 'lamp', 'jar', 'boat', None), open_front=[(-O, O, FL - .3, FL + 2.45)], back_open=[(-1.3, 1.3, FL, FL + 2.35)], box=False)
    ROOMS[:] = [r for r in ROOMS if r[0][2][2] > FL + 2]   # only the loft's window has a room: the others look through
    for g in (-1, 1): SOLID += [(g * (W2 - .06), D / 2, 0, .16, D, FL + H), (g * 2.1, D / 2, 0, 1.0, D, FL), (g * 1.95, D - .06, 0, 1.3, .2, FL + H)]
    SOLID += [(0, D - .06, FL + 2.35, 2.6, .2, H - 2.35), (0, D - .6, 0, 2 * W2, 1.2, FL)]
    @piece('inside', 4.5, 6200, (0, 0, 0, 0))
    def _(c):   # dark boards, a walkway down each side, the slip between, tools on the back wall
        a = grain(0x7A5C44, 0x4E3828, 2, 20, .5)
        for x in (-W2 + .12, W2 - .12):
            for k in range(20): c.box((x, .20 + k * .296, FL - .04), (.06, .272, H - .02), grain(tone(0x7A5C44, .86 + .22 * (k * .37 % 1)), 0x4E3828, 2, 26, .5), .014)
        for k in range(17): x = -W2 + .22 + k * .298; lo = FL + 2.35 if abs(x) < 1.4 else FL - .04; c.box((x, D - .12, lo), (.274, .06, FL + H - .06 - lo), grain(tone(0x7A5C44, .86 + .22 * (k * .53 % 1)), 0x4E3828, 2, 26, .5), .014)
        c.box((0, D / 2, TOP - .10), (2 * W2 - .1, D - .1, .06), a, .015); [c.box((0, y, TOP - .30), (2 * W2 - .2, .15, .20), tar(0), .025) for y in (.6, 2.2, 3.8, 5.4)]
        for g in (-1, 1):
            for k in range(20): c.box((g * 2.05, .17 + k * .297, FL - .08), (.92, .275, .08), weathered(), .016)
            c.box((g * 1.62, D / 2, FL - .28), (.12, D - .1, .20), tar(1), .02); [c.rod((g * 1.62, y, -.4), (g * 1.62, y, FL + .02), .10, tar(2)) for y in (.3, 2.1, 3.9, 5.7)]
        for k in range(4): c.box((0, D - .30 - k * .297, FL - .08), (3.24, .275, .08), weathered(), .016)   # and across its end, inside the doors
        c.box((0, D - 1.16, FL - .28), (3.3, .12, .20), tar(1), .02)
        with c.at((-W2 + .16, 2.9, FL + 1.55), az=90):   # floats and a line on a rail between the windows
            c.box((0, -.04, 0), (1.5, .05, .10), oak(), .015); [buoy(c, (x, -.13, -.28), *FLOATS[i], .17, .10) for i, x in enumerate((-.6, -.2, .2))]; [c.torus((.58, -.10 - .03 * k, -.22 - .02 * k), .22 - .02 * k, .032, hemp, axis=1) for k in range(3)]
        with c.at((W2 - .16, 2.9, FL + 1.2), az=-90): [c.rod((x, -.06, -1.1), (x + .1, -.05, .95), .024, oak(2)) for x in (-.5, -.2)]; [c.box((x + .13, -.05, .85), (.15, .035, .46), 0xF0E8D8, .015) for x in (-.5, -.2)]; c.torus((.35, -.06, .25), .27, .06, 0xF4EFE4, axis=1); c.box((0, -.04, .3), (1.5, .05, .08), oak(), .012)
    @piece('frame', 3.6, 2600, (0, 0, 0, 0))
    def _(c):   # the opening's heavy frame, braced, with the doors swung back flat against the wall
        s = cream
        for g in (-1, 1): c.box((g * (O + .06), -.03, -.4), (.20, .18, FL + 2.88), s, .035); c.line([(g * O, -.02, FL + 1.75), (g * (O - .28), -.02, FL + 2.25), (g * (O - .75), -.02, FL + 2.48)], .06, s)
        c.box((0, -.04, FL + 2.45), (2 * O + .50, .20, .22), s, .035); snowcap(c, -O - .2, O + .2, -.13, .0, FL + 2.66, .08, .04, .014, 6)
    @piece('landdoors', 5.4, 5200, (0, D, FL, 180))
    def _(c):   # both leaves thrown open, hooked back flat on the wall
        w, h = 2.6, 2.35; s = grain(0xE4DCC8, 0xBFB49A, 2, 26, .5)
        for g in (-1, 1):
            m = g * 1.94
            for k in range(4): c.box((m + (k - 1.5) * .315, -.10, .02), (.303, .07, h - .06), s, .018)
            for z in (.12, h - .28): c.box((m, -.155, z), (1.22, .05, .14), 0x8E3A2C, .02); c.box((g * 1.50, -.185, z + .04), (.36, .02, .06), IRON, .01)
            c.line([(m - g * .54, -.155, .24), (m + g * .54, -.155, h - .24)], .05, 0x8E3A2C, n=1); c.line([(m + g * .46, -.19, h * .42), (m + g * .46, -.24, h * .44), (m + g * .46, -.24, h * .52), (m + g * .46, -.19, h * .54)], .016, IRON); c.box((g * (w / 2 + .02), -.02, -.02), (.10, .24, h + .06), cream, .03)
        c.box((0, -.04, h), (w + .30, .19, .18), cream, .03); c.box((0, -.09, h + .16), (w + .46, .26, .06), cream, .022); snowcap(c, -w / 2 - .2, w / 2 + .2, -.19, .0, h + .21, .08, .04, .014, 6)
    @piece('braces', 4, 3200, (-W2, D / 2, 0, 90), (W2, D / 2, 0, 90))
    def _(c):   # piles and crosses under the long walls
        [c.rod((x, 0, -.5), (x, 0, FL - .05), .13, lambda X, Y, Z: mix(tar(2)(X, Y, Z), 0x2E332C, .8 * ss(-Z, -.40, -.1))) for x in (-2.9, -1, 1, 2.9)]; [c.line([(x, 0, .12), (x + 1.7, 0, FL - .16)], .05, tar(0), n=1) for x in (-2.8, -.85, 1.1)]
    LAMPS.append((0, 1.6, FL + 2.2))
    @piece('lantern', 1.6, 900, (0, .02, FL + 2.86, 0))
    def _(c): lantern(c, (0, 0, 0))
    @glows('VillageLamp', 0xFFC878, 3.0, 1.6, 120, (0, .02, FL + 2.86, 0), (0, 2.6, FL + 2.45, 0))
    def _(c): lantern_flame(c)
    @piece('hanglamp', 1.6, 900, (0, 2.6, FL + 2.45, 0))
    def _(c): c.rod((0, 0, .24), (0, 0, .42), .008, IRON); c.lathe([(0, .22), (.12, .22), (.03, .30), (0, .31)], IRON, r=.008); c.cyl((0, 0, -.09), .08, .03, IRON, .006)
    VIEWS = {'front': ((-2, -8, 2.6), (0, 1, 2)), 'slip': ((0, -3.2, 1.7), (0, 4, 1.3)), 'right': ((8, -4, 4.5), (0, 2, 2.2)), 'back': ((3, 13, 3), (0, 5, 2.2))}


# ---------------------------------------------------------------- the boats: z 0 is the waterline, the bow at -Y
def hull(c, L, B, F, draft, col, rail, boot, sheer=.35, t=.05):
    """An open boat: length L, half beam B, freeboard F amidships. The bow is at -Y, the stern a flat transom."""
    u = lambda y: np.clip((y + L / 2) / L, 0, 1)                                       # 0 at the bow, 1 at the stern
    beam = lambda y: B * np.sqrt(np.clip(1 - (1 - np.minimum(u(y) / .62, 1)) ** 2.1, 0, 1)) * (1 - .14 * ss(u(y), .62, 1))
    edge = lambda y: F + sheer * (1 - u(y)) ** 2.4 + .10 * u(y) ** 3
    def shell(x, y, z, o=0.0):
        h = np.clip((z + draft) / (edge(y) + draft), 0, 1.3); w = np.maximum(beam(y) - o, .001) * np.clip(1 - (1 - np.minimum(h, 1)) ** 2.4, 0, 1) ** .55 * (.94 + .10 * h)
        return np.maximum((np.abs(x) - w) * .72, np.maximum(np.maximum(-draft + o - z, y - L / 2 + o), -L / 2 + o - y))
    lap = lambda z: .010 * ((z / .115) % 1)
    cl = lambda x, y, z: mix(mix(mix(paint(len(x), col), tone(col, .78), .5 * hash2(np.floor(z / .115), np.floor(z / .115) * 0 + 4)), boot, (z < .06).astype(float)), rail, (z > edge(y) - .10).astype(float))
    c.P(lambda x, y, z: smax(np.maximum(shell(x, y, z) - lap(z), -shell(x, y, z, t)), z - edge(y), .02), lambda x, y, z: np.where((shell(x, y, z, t * .5) < 0)[:, None], grain(0xB98652, 0x84592E, 1, 24, .5)(x, y, z), cl(x, y, z)), (-B - .1, B + .1, -L / 2 - .05, L / 2 + .05, -draft - .02, F + sheer + .15), .006)
    for g in (-1, 1): ys = np.linspace(-L / 2 + .06, L / 2, 14); c.line([(g * float(beam(y)) * 1.035, y, float(edge(y))) for y in ys], .036, oak(1), n=2)
    return beam, edge, shell
def sole(c, shell, L, B, z=.10): c.P(lambda x, y, Z: np.maximum(np.abs(Z - z) - .022 + .008 * (1 - ss(np.abs((x / .15) % 1 - .5), .5, .42)), shell(x, y, Z, .02)), weathered(1), (-B, B, -L / 2, L / 2, z - .05, z + .05), .004)   # above the waterline: the lake is one sheet, it would show inside the hull
def skiff(c, snow=True, L=3.6, col=0x5F8C7C):
    beam, edge, shell = hull(c, L, .68, .42, .16, col, 0xF0E8D8, 0x8E3A2C); sole(c, shell, L, .68)
    for y in (-.75, .35, 1.35): c.box((0, y, .20), (2 * float(beam(y)) - .06, .26, .05), oak(), .014)
    for g in (-1, 1): c.rod((g * .30, -1.15, .30), (g * .34, 1.0, .32), .024, oak(1)); c.box((g * .345, 1.22, .31), (.13, .46, .03), 0xF0E8D8, .012); c.torus((g * float(beam(.0)) * 1.03, .0, .50), .04, .012, IRON)
    coil(c, (0, -1.22, .10), .15, 3)
if KEY == 'skiff':
    MOVERS = {'skiff': 'NoColSkiffBody'}
    @piece('skiff', 3.2, 6800, (0, 0, 0, 0), vox=.0026)
    def _(c): skiff(c)
    @piece('float', 1.5, 500, (.74, .3, .30, 0), (-.74, .3, .30, 0))
    def _(c): c.ball((0, 0, 0), (.07, .07, .12), 0xE8843C); c.rod((0, 0, .1), (0, 0, .22), .010, hemp)
    VIEWS = {'front': ((2.6, -3.4, 2), (0, 0, .1)), 'back': ((-2.4, 3.6, 2), (0, 0, .1))}
if KEY == 'launch':   # the one you take out (godot/scripts/lake_boat.gd): the seat is at the stern, the engine turns on the transom
    L, B = 4.6, .86; MOVERS = {'motor': 'NoColMotor'}
    @piece('hull', 4.2, 9500, (0, 0, 0, 0), vox=.0026)
    def _(c):
        beam, edge, shell = hull(c, L, B, .50, .20, 0xE4DCC8, 0x9A6C42, 0x2E5E5A, .34, .055); sole(c, shell, L, B, .12)
        c.line([(0, -L / 2 + .02, -.15), (0, -L / 2 - .02, .4), (0, -L / 2 - .02, .90)], .045, oak(2), n=4)
        for y in (-.95, .15): c.box((0, y, .30), (2 * float(beam(y)) - .08, .28, .05), oak(), .016); [c.line([(g * (float(beam(y)) - .07), y, .32), (g * (float(beam(y)) - .10), y - .02, .46)], .03, oak(2)) for g in (-1, 1)]
        c.box((0, 1.52, .30), (2 * float(beam(1.5)) - .08, .42, .05), oak(), .016); c.box((0, 1.52, .345), (.62, .36, .07), stripes(0xB8433A, 0xF0E8D8, .10), .03)   # yours, with a cushion
        for y in np.arange(-1.7, 1.9, .42):   # ribs
            c.P(lambda x, Y, z, y=y: np.maximum(np.maximum(np.abs(Y - y) - .022, -shell(x, Y, z, .085)), np.maximum(shell(x, Y, z, .04), np.maximum(z - edge(Y) + .06, .12 - z))), oak(2), (-B, B, y - .03, y + .03, .1, .8), .005)
        c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - .56 - .30 * ss(-y, 1.4, 2.3)) - .022, y + 1.52), shell(x, y, z, .03)), oak(1), (-B, B, -L / 2, -1.5, .5, .95), .006)   # a little foredeck
        for g in (-1, 1): c.box((g * float(beam(.55)) * 1.0, .55, .55), (.07, .20, .06), IRON, .012); c.torus((g * float(beam(.55)), .55, .66), .045, .012, IRON, axis=1)
    @piece('names', 2, 1500, (0, L / 2 + .012, .20, 180))
    def _(c): [c.text(w, (x, -.012, .0), .13, 0x2E5E5A, .012) for w, x in (('BIS', -.36), ('CUIT', .38))]
    @piece('stowed', 2.4, 7600, (0, 0, .14, 0))
    def _(c):   # oars along the side, a tackle box, a landing net, the pail, a coil and an anchor up forward
        c.rod((-.36, -1.2, .25), (-.56, 1.0, .26), .022, oak(1)); c.box((-.60, 1.05, .24), (.13, .44, .03), 0xF0E8D8, .012); c.box((-.60, 1.22, .243), (.135, .07, .032), 0xB8433A, .012)
        c.box((.34, .72, 0), (.38, .24, .17), 0x2E5E5A, .02); c.box((.34, .72, .17), (.39, .25, .05), 0x3E7670, .02); c.line([(.24, .72, .22), (.26, .72, .27), (.42, .72, .27), (.44, .72, .22)], .012, IRON); c.box((.34, .592, .14), (.06, .012, .05), BRASS, .005)
        c.cup((-.26, .74, 0), .13, .22, 0x8A9498, .012, .115); c.torus((-.26, .74, .22), .13, .010, 0x6A7478); c.line([(-.39, .74, .20), (-.34, .74, .33), (-.18, .74, .33), (-.13, .74, .20)], .007, IRON)
        coil(c, (.07, -1.24, 0), .115, 3); c.rod((.30, -.55, .03), (.44, .36, .20), .014, oak(1)); c.torus((.27, -.70, .03), .15, .012, IRON); net(c, lambda x, y, z: ell(x, y, z, (.27, -.70, .03), (.15, .15, .11)), (.1, .44, -.87, -.53, -.09, .03), 0x3F6B62, .06, .006)
        c.rod((-.10, -.90, .03), (-.10, -.58, .06), .016, IRON); c.line([(-.22, -.84, .05), (-.12, -.93, .03), (-.08, -.93, .03), (.02, -.84, .05)], .018, IRON); c.torus((-.10, -.55, .06), .03, .008, IRON)
        c.cyl((.60, 1.42, .23), .042, .17, 0xB8433A, .01); c.cyl((.60, 1.42, .40), .036, .05, 0xE6DAC0, .008)   # your thermos by the seat
    @piece('bowlamp', 1.8, 1500, (0, -1.86, .74, 0))
    def _(c): c.rod((0, 0, 0), (0, 0, .42), .022, oak(2)); c.cyl((0, 0, .41), .075, .03, IRON, .006); [c.rod((.06 * math.cos(a), .06 * math.sin(a), .43), (.06 * math.cos(a), .06 * math.sin(a), .60), .007, IRON) for a in (.8, 2.4, 3.9, 5.5)]; c.lathe([(0, .59), (.10, .59), (.035, .67), (0, .68)], IRON, r=.006); c.torus((0, 0, .70), .03, .007, IRON, axis=1)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 140, (0, -1.86, 1.18, 0))
    def _(c): c.lathe([(0, 0), (.04, 0), (.046, .07), (.03, .14), (0, .145)], 0, r=.006)
    LAMPS.append((0, -1.86, 1.26))
    @piece('motor', 1.8, 5200, (0, L / 2 + .05, .52, 0))
    def _(c):   # its origin is the swivel on the transom; the tiller reaches forward to your hand
        R_ = 0xB8433A; c.box((0, -.05, -.18), (.20, .10, .24), IRON, .02); c.rod((0, .06, -.16), (0, .06, .06), .035, IRON)
        c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - .115 + .05 * ss(z, .2, .42), np.maximum(np.abs(y - .13 - .10 * (z - .08)) - .175 + .05 * ss(z, .22, .42), np.abs(z - .24) - .16)), ell(x, y, z, (0, .13, .20), (.19, .27, .23)), .06), lambda x, y, z: mix(paint(len(x), R_), 0xF0E8D8, ((np.abs(z - .17) < .016) | (np.abs(z - .125) < .008)).astype(float)), (-.16, .16, -.12, .38, .04, .46), .004)
        c.box((0, .13, .05), (.19, .28, .05), IRON, .02); c.torus((0, .13, .43), .035, .012, IRON, axis=0)
        c.box((0, .12, -.58), (.075, .13, .64), 0x3A4448, .02); c.box((0, .16, -.46), (.20, .24, .02), 0x3A4448, .008); c.ball((0, .14, -.62), (.05, .16, .05), 0x3A4448, .01); c.P(lambda x, y, z: smax(poly2(y, z, [(.02, -.64), (.17, -.64), (.13, -.80), (.06, -.79)]) - .004, np.abs(x) - .012, .006), 0x3A4448, (-.03, .03, .0, .19, -.82, -.62), .003)   # the skeg under it
        c.line([(0, -.02, .10), (0, -.30, .13), (.05, -.62, .14)], .020, IRON); c.rod((.05, -.60, .14), (.07, -.78, .14), .028, 0x2A2624)
    MOVERS['prop'] = 'NoColProp'
    @piece('prop', 1.0, 4200, (0, L / 2 + .05 + .315, .52 - .62, 0), vox=.0014)
    def _(c):   # three twisted, cupped blades on a hub: steep at the root, flatter at the tip, leaning back a little
        c.rod((0, -.045, 0), (0, .045, 0), .032, BRASS, .020)
        for k in range(3):
            t = k * tau / 3
            def blade(x, y, z, t=t):
                u, v = x * math.cos(t) + z * math.sin(t), -x * math.sin(t) + z * math.cos(t); w = np.clip((v - .02) / .125, 0, 1); ph = np.radians(62 - 36 * w)
                y2 = y - .10 * v; s_, n_ = u * np.cos(ph) + y2 * np.sin(ph), -u * np.sin(ph) + y2 * np.cos(ph)
                hw = .012 + .062 * np.sqrt(np.clip(1 - ((w - .60) / .62) ** 2, 0, 1)); q = np.clip(s_ - .014 * w, -hw, hw) / hw   # the blade's round ear, swept
                return smax(smax(np.abs(n_ - .011 * (1 - q * q)) - .0032 - .0035 * (1 - q * q) * (1 - w), np.abs(s_ - .014 * w) - hw, .003), np.maximum(.015 - v, v - .147), .004) * .7
            c.P(blade, lambda x, y, z: mix(paint(len(x), BRASS), 0xF0D8A0, .5 * ss(np.hypot(x, z), .09, .145)), (-.16, .16, -.09, .10, -.16, .16), .002)
    VIEWS = {'prop': ((.45, 3.25, .12), (0, 2.66, -.12)), 'front': ((3.4, -4.2, 2.6), (0, 0, .2)), 'back': ((-2.6, 4.2, 2.2), (0, .4, .2)), 'seat': ((0, 1.7, 1.35), (0, -2.4, .2)), 'top': ((0, .2, 6), (0, 0, 0))}
if KEY == 'trawler':
    L, B = 6.6, 1.16
    @piece('hull', 5, 9000, (0, 0, 0, 0), vox=.0026)
    def _(c):
        beam, edge, shell = hull(c, L, B, .82, .30, 0x34598C, 0xF0E8D8, 0xA5362A, .55, .07)
        c.P(lambda x, y, z: np.maximum(np.abs(z - .42) - .035 + .008 * (1 - ss(np.abs((x / .16) % 1 - .5), .5, .42)), shell(x, y, z, .03)), weathered(1), (-B, B, -L / 2, L / 2, .36, .48), .004)
        c.line([(0, -L / 2 + .02, -.2), (0, -L / 2 - .02, .6), (0, -L / 2 - .02, 1.44)], .055, 0xF0E8D8, n=4)
    @piece('names', 2, 1500, (0, L / 2 + .012, .50, 180))
    def _(c): c.box((0, 0, -.14), (1.30, .03, .30), 0xF0E8D8, .012); c.text('MARIT', (0, -.02, .01), .17, 0x2E4A6E, .012)
    CX, CY, CW, CDp = 0, -.55, 1.36, 1.55   # the wheelhouse
    WH = Walls(CW / 2, CDp, [(-.55, -.05, 1.62, 2.18), (.05, .55, 1.62, 2.18)], [(g, .22, .72, 1.62, 2.18) for g in (-1, 1)] + [(g, .86, 1.34, 1.62, 2.18) for g in (-1, 1)])
    @piece('house', 3.6, 5200, (CX, CY - CDp / 2, 0, 0), hide=lambda x, y, z, n: (WH.off(x, y) < -.045) & (z < 2.34))
    def _(c):
        WH.skin(c, lambda u, z: .010 + .008 * ((z / .16) % 1), lambda u, z: mix(mix(paint(len(u), 0xF2EBDC), 0xD8CDB6, .5 * ss(noise(u, z, z * 0, 7), 0, 1)), 0x34598C, (z < .92).astype(float)), .42, lambda x, y: 2.40 + 0 * x, 2.4)
        for z in (1.56, 2.18): c.P(lambda x, y, Z, z=z: np.maximum(np.maximum(WH.off(x, y) - .035, -WH.off(x, y) - .03), np.abs(Z - z) - .035), oak(), WH.box(z - .04, z + .04), .008)
        for x in (-.60, 0, .60): c.box((x, -.01, 1.56), (.07, .06, .64), oak(2), .015)
        c.box((0, CDp / 2, 2.38), (CW + .34, CDp + .40, .07), 0x34598C, .03); snowcap(c, -CW / 2 - .12, CW / 2 + .12, -.14, CDp + .14, 2.44, .13, .06, .03, 5); icicles(c, -.7, .75, -.18, 2.40, .22, .04, .15, .02, 3)
        for g in (-1, 1): c.torus((g * (CW / 2 + .06), .56, 1.22), .20, .055, lambda x, y, z: mix(paint(len(x), 0xD04A3A), 0xF4EFE4, (np.abs((np.arctan2(z - 1.22, y - .56) / (pi / 2) + .5) % 1 - .5) < .17).astype(float)), axis=0)
    ROOMS.append(((1.0, .62, (0, CY - CDp / 2, 1.58, 0)), dict(deep=.7, m=.10))); ROOMS += [((1.1, .62, (g * CW / 2, CY, 1.58, 90 * g)), dict(deep=.45, m=.05)) for g in (-1, 1)]
    @piece('mast', 4, 5200, (0, 0, 0, 0))
    def _(c):
        c.rod((0, .50, .4), (0, .50, 4.3), .062, oak(2), .042); c.rod((0, .58, 1.0), (0, 2.75, 2.65), .042, oak(1), .034); c.rod((-.52, .50, 3.45), (.52, .50, 3.45), .028, oak()); c.ball((0, .5, 4.33), .055, BRASS)
        for p, q in (((0, .5, 4.2), (0, -L / 2 + .05, 1.42)), ((0, .5, 4.2), (0, L / 2 - .05, .95)), ((0, .5, 3.6), (-1.02, .7, .9)), ((0, .5, 3.6), (1.02, .7, .9)), ((0, .5, 3.9), (0, 2.72, 2.65))): c.rod(p, q, .011, hemp)
        c.slab([(0, 0), (0, .30), (.0, .30), (.42, .26), (.40, .13), (.42, .02)], .02, stripes(0xB8433A, 0xF0E8D8, .16, 0, .5), (.03, .50, 3.88), .006)
        c.rod((0, 2.72, 2.6), (0, 2.72, 1.75), .011, hemp); c.torus((0, 2.72, 1.68), .06, .016, IRON, axis=0)
    @piece('deckgear', 2.8, 8200, (0, 1.75, .46, 0))
    def _(c):   # a net drum, fish crates, a coil, a heap of net
        [c.box((g * .55, .75, 0), (.07, .34, .62), IRON, .02) for g in (-1, 1)]; c.rod((-.55, .75, .46), (.55, .75, .46), .05, IRON)
        with c.at((0, .75, .46), ay=90): c.cyl((0, 0, -.46), .25, .92, lambda x, y, z: mix(paint(len(x), 0x3F7A6E), 0x28504A, ss(np.sin(z * 90 + 3 * np.arctan2(y, x)), -.2, .7)), .04)
        for g in (-1, 1): c.torus((g * .47, .75, .46), .27, .030, IRON, axis=0)
        crate(c, (-.50, -.10, 0), (.62, .44, .26), None, 8); [fish(c, (-.50, -.22 + k * .085, .26), .46, (0x7F98A2, 0x8A9A74, 0x9AA6B0)[k % 3], 0xE6E2D4, 180 * (k % 2) + 8) for k in range(4)]
        coil(c, (.42, -.12, 0), .20, 4); buoy(c, (.70, .22, .12), *FLOATS[0], .16, .10)
    @piece('foredeck', 2.4, 2600, (0, -2.35, .82, 0))
    def _(c): c.P(lambda x, y, z: np.maximum(np.abs(z - .02) - .03, np.abs(x) - .60 - (y) * .50) , weathered(1), (-1.1, 1.1, -.62, .62, -.02, .06), .004); c.cyl((0, .15, .04), .10, .24, IRON, .02); c.torus((0, .15, .15), .115, .024, hemp); c.ball((.25, .35, .06), (.32, .18, .05), snowy, .03)
    @piece('tyre', 1.8, 900, *[(g * (B + .10), y, .42, 90 * g) for g in (-1, 1) for y in (-.6, .9, 2.2)])
    def _(c): c.torus((0, 0, 0), .17, .070, 0x2E2C2C, axis=1); c.rod((0, .0, .17), (0, .08, .48), .012, hemp)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 120, (0, .42, 3.05, 0))
    def _(c): c.ball((0, 0, 0), (.06, .06, .08), 0)
    LAMPS.append((0, .3, 3.0))
    VIEWS = {'front': ((5, -6, 3), (0, 0, 1.2)), 'back': ((-5, 6, 3.4), (0, 0, 1.2)), 'side': ((8, 0, 2), (0, 0, 1.4))}


# ---------------------------------------------------------------- gear: each its own mesh with a hull, one map for all (NoCol<Name>)
if KEY == 'gear':
    SIZE = 4096; at = iter([(i * 6.0, 0, 0, 0) for i in range(40)])
    def gear(name, S, tris, vox=.003): MOVERS[name] = 'NoColGear_' + name; return piece(name, S, tris, next(at), vox=vox)
    @gear('rack', 4, 9500)
    def _(c):   # a drying rack: two A frames, three rails, stockfish in pairs, snow on the top pole
        q = weathered(2)
        for x in (-1.5, 1.5): [c.rod((x, g * .72, -.3), (x, -g * .10, 2.25), .055, q) for g in (-1, 1)]; c.rod((x, -.50, .75), (x, .50, .75), .035, q)
        R = [(0, 2.08), (-.24, 1.55), (.24, 1.55)]; [c.rod((-1.8, y, z), (1.8, y, z), .036, oak()) for y, z in R]; rng = np.random.default_rng(6)
        for y, z in R:
            for x in np.arange(-1.3, 1.35, .26): c.rod((x, y, z), (x, y, z - .07), .010, hemp); fish(c, (x + rng.uniform(-.02, .02), y, z - .27), .44 + rng.uniform(-.05, .05), (0xB9A88A, 0xC4B08C, 0xA8957A)[rng.integers(3)], 0xDDD0B4, rng.uniform(-25, 25), True)
        snowcap(c, -1.75, 1.75, -.05, .05, 2.11, .06, .03, .014, 8)
    @gear('pots', 3, 9000)
    def _(c): pots(c, -.95, 0, 3, 2); pots(c, 0, .06, 4, 5); pots(c, .95, -.03, 2, 7); coil(c, (.95, .0, .84), .17, 3); snowcap(c, -1.3, -.6, -.2, .2, 1.17, .07, .035, .02, 8); snowcap(c, -.35, .35, -.15, .22, 1.57, .07, .035, .02, 8)
    @gear('nets', 3, 7600)
    def _(c):   # a heap of net with its cork floats
        h = lambda x, y: .52 * np.exp(-(x / .75) ** 2 - (y / .55) ** 2) + .05 * np.sin(x * 9) * np.sin(y * 8)
        c.P(lambda x, y, z: (z - h(x, y)) * .7, lambda x, y, z: mix(mix(paint(len(x), 0x3A7A6E), 0x1E4640, ss(np.abs(np.sin((x + z) * 34)) * np.abs(np.sin((y - z + x * .4) * 34)), .12, .45)), 0x5FA090, .3 * ss(noise(x, y, z, 12), .2, 1)), (-1.35, 1.35, -1.0, 1.0, -.06, .66), .02)
        rng = np.random.default_rng(4); L = [(1.0 * math.cos(a) * (.55 + .2 * math.sin(a * 3)), .72 * math.sin(a) * (.6 + .2 * math.cos(a * 2))) for a in np.linspace(.3, 5.6, 15)]
        rope(c, [(x, y, float(h(x, y)) + .03) for x, y in L], .018); [c.ball((x, y, float(h(x, y)) + .05), (.085, .06, .055), (0xE0843C, 0xE8B45C, 0xE0843C)[i % 3]) for i, (x, y) in enumerate(L)]; c.ball((-.35, .1, .44), (.36, .26, .07), snowy, .04)
    @gear('dory', 4, 7800)
    def _(c):   # an upturned dory on two trestles
        with c.at((0, 0, .86), ay=180): hull(c, 3.8, .74, .44, .16, 0xB8433A, 0xF0E8D8, 0xE4DCC8)
        for y in (-1.0, 1.0): c.box((0, y, .36), (1.5, .11, .09), oak(), .02); [c.line([(g * .62, y + k * .20, -.2), (g * .50, y, .40)], .04, oak(2), n=1) for g in (-1, 1) for k in (-1, 1)]
        c.P(lambda x, y, z: ell(x, y, z, (0, .2, .98), (.42, 1.35, .13)) - .03 * noise(x, y, z * 0, 5), snowy, (-.6, .6, -1.3, 1.7, .88, 1.2), .03)
    @gear('barrels', 2.8, 5600)
    def _(c): barrel(c, (-.34, 0, 0)); barrel(c, (.30, .10, 0), .25, .70); c.lathe([(0, 0), (.20, 0), (.23, .30), (.20, .30), (.18, .04), (0, .04)], 0x7A8488, (.06, -.42, 0), .008); fish(c, (.06, -.42, .32), .36, 0x7F98A2, 0xE6E2D4, 30)
    @gear('bench', 2.6, 2600)
    def _(c): bench(c, 1.7, 0x94806A, 0x6A5744); snowcap(c, .15, .8, -.18, .16, .455, .07, .035, .016, 8)
    @gear('woodpile', 3, 7200)
    def _(c):
        rng = np.random.default_rng(9)
        for r in range(5):
            for k in range(9): c.rod((-.86 + k * .21 + .1 * (r % 2), -.24, .11 + r * .178), (-.86 + k * .21 + .1 * (r % 2), .24, .11 + r * .178), .090 + rng.uniform(-.014, .008), lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 1, 50, .6)(x, y, z), 0xD9B27C, (y < -.27).astype(float)))
        for x in (-1.08, 1.08): [c.box((x, y, -.3), (.09, .09, 1.55), oak(2), .015) for y in (-.2, .2)]
        with c.at((0, 0, 1.24), ax=-9): c.box((0, 0, 0), (2.5, .85, .06), tar(0), .015); snowcap(c, -1.22, 1.22, -.40, .40, .06, .14, .06, .025, 5)
    @gear('well', 3.4, 7600)
    def _(c):   # a stone ring, a shingled roof on two posts, a crank, a pail
        for r in range(3):
            for k in range(11): a = (k + .5 * (r % 2)) / 11 * tau; c.ball((.72 * math.cos(a), .72 * math.sin(a), .10 + r * .23), (.21, .21, .135), stony(STONES[(k + r * 2) % 4], tone(STONES[(k + r * 2) % 4], .8), 12, .5), .015, .012, 12)
        c.torus((0, 0, .74), .72, .085, stony(STONES[2], STONES[0], 9, .5), flat=.6); c.cyl((0, 0, -.2), .62, .60, 0x1C2A34, .02)
        for g in (-1, 1): c.box((g * .84, 0, -.2), (.12, .12, 2.15), oak(2), .02)
        c.rod((-.95, 0, 1.30), (.98, 0, 1.30), .055, oak()); c.torus((-.1, 0, 1.30), .06, .030, hemp, axis=0); c.torus((.0, 0, 1.30), .06, .030, hemp, axis=0); c.rod((0, 0, 1.28), (0, 0, .98), .012, hemp); c.line([(.98, 0, 1.30), (1.06, 0, 1.30), (1.06, -.22, 1.18), (1.20, -.22, 1.18)], .020, IRON, n=2)
        c.cup((0, 0, .76), .12, .20, oak(2), .02, .10); c.torus((0, 0, .90), .12, .010, IRON)
        for g in (-1, 1):
            with c.at((0, g * .36, 2.10), ax=-g * 40): (slope(c, 1.12, .98, .12, snow=.045) if g < 0 else None)
        with c.at((0, 0, 0), az=180):
            with c.at((0, -.36, 2.10), ax=40): slope(c, 1.12, .98, .12, snow=.045)
        with c.at((0, -.36, 2.10), ax=40): slope(c, 1.12, .98, .12, snow=.045)
        c.rod((-1.05, 0, 2.47), (1.05, 0, 2.47), .08, snowy, k=.08)
    @gear('buoys', 3, 6200)
    def _(c):   # a pole hung with floats
        c.rod((0, 0, -.3), (0, 0, 2.3), .075, weathered(2)); c.ball((0, 0, 2.32), (.10, .10, .06), snowy, .02); c.rod((-.45, 0, 2.02), (.45, 0, 2.02), .032, oak()); c.rod((0, -.42, 1.72), (0, .42, 1.72), .032, oak(1))
        for i, (x, y, z, l) in enumerate(((-.40, 0, 2.02, .15), (-.18, -.03, 2.02, .48), (.22, -.03, 2.02, .30), (.40, 0, 2.02, .10), (0, -.38, 1.72, .22), (0, .38, 1.72, .12), (.02, -.16, 1.72, .55))): c.rod((x, y, z), (x, y, z - l), .009, hemp); buoy(c, (x, y, z - l - .17), *FLOATS[i % 5], .17, .10)
    @gear('sign', 3.4, 6200)
    def _(c):   # the village's name where the lane comes in, between two posts, a fish on top
        for g in (-1, 1): c.box((g * 1.25, 0, -.4), (.17, .17, 2.6), tar(2), .03); c.ball((g * 1.25, 0, 2.22), (.13, .13, .07), snowy, .02); c.line([(g * 1.2, 0, 1.0), (g * 1.05, 0, 1.16)], .045, tar(2))
        c.box((0, 0, 1.12), (2.42, .10, .86), cream, .04); c.box((0, -.045, 1.17), (2.28, .07, .76), grain(0x2E4A6E, 0x20344E, 0, 40, .5), .035); c.text('LANTERN BAY', (0, -.09, 1.66), .22, 0xF2EAD8, .024); c.text('BAIT  FISH  TEA', (0, -.09, 1.36), .115, 0xE8C67A, .016)
        c.box((0, .045, 1.17), (2.28, .07, .76), grain(0x2E4A6E, 0x20344E, 0, 40, .5), .035); snowcap(c, -1.15, 1.15, -.06, .06, 1.97, .09, .04, .016, 6); fish(c, (0, 0, 2.28), .95, 0xD19A3C, 0xF0D8A0)
    @gear('snowman', 2.8, 3600)
    def _(c):   # a fisherman of snow: a sou'wester, a pipe, a rod of willow
        c.ball((0, 0, .36), (.44, .43, .40), snowy, .03, .015, 8); c.ball((0, 0, .92), (.32, .31, .29), snowy, .03, .012, 9); c.ball((0, -.01, 1.32), (.22, .22, .21), snowy, .02, .01, 10)
        Y = 0xE0A62C; c.lathe([(0, 1.44), (.34, 1.38), (.35, 1.41), (.21, 1.50), (.17, 1.64), (0, 1.68)], Y, r=.012); c.torus((0, 0, 1.47), .215, .016, 0xB07A1C)
        for g in (-1, 1): c.ball((g * .075, -.205, 1.37), .022, INKY); c.rod((g * .28, 0, 1.0), (g * .62, -.16, 1.12), .020, 0x5A3E2A, .012)
        c.rod((0, -.20, 1.31), (0, -.40, 1.28), .030, 0xE0762C, .008); c.torus((0, 0, 1.13), .215, .050, stripes(0xB8433A, 0xF0E8D8, .09), k=.01); c.box((.12, -.26, .80), (.10, .03, .32), 0xB8433A, .012)
        [c.ball((0, -.315 + .02 * k, .84 + .11 * k), .024, INKY) for k in range(2)]; c.rod((.62, -.16, .5), (.70, -.40, 2.2), .014, oak(2), .007); c.rod((.70, -.40, 2.2), (.72, -.75, 1.2), .004, hemp)
    @gear('sled', 2.8, 4600)
    def _(c):   # a pulk with a tarp and a crate roped down
        for g in (-1, 1): c.line([(g * .30, .75, .05), (g * .30, -.55, .05), (g * .30, -.80, .14), (g * .30, -.90, .34)], .030, oak(1)); [c.rod((g * .30, y, .05), (g * .28, y, .24), .022, oak(2)) for y in (-.45, .1, .6)]
        [c.box((x, .06, .24), (.115, 1.45, .035), oak(1), .012) for x in np.linspace(-.27, .27, 5)]; crate(c, (0, .25, .28), (.50, .62, .34)); [fish(c, (-.12 + .12 * k, .25, .63), .50, (0x7F98A2, 0x8A9A74, 0x9AA6B0)[k], 0xE6E2D4, 90) for k in range(3)]; rope(c, [(-.3, -.88, .32), (-.1, -1.35, .06), (.15, -1.5, .04), (.3, -.88, .32)], .016)
    @gear('lamp', 2.6, 2600)
    def _(c):
        q = tar(2); c.box((0, 0, -.3), (.15, .15, 2.95), q, .03); c.line([(0, 0, 2.45), (0, -.22, 2.60), (0, -.42, 2.55)], .035, q); c.ball((0, 0, 2.67), (.11, .11, .06), snowy, .02); c.rod((0, -.42, 2.55), (0, -.42, 2.44), .010, IRON); c.ball((0, 0, -.02), (.34, .32, .13), snowy, .04)
        with c.at((0, -.42, 2.18)): c.lathe([(0, .20), (.15, .20), (.05, .30), (0, .31)], IRON, r=.008); c.cyl((0, 0, -.06), .10, .035, IRON, .008); [c.rod((.082 * math.cos(a), .082 * math.sin(a), -.04), (.082 * math.cos(a), .082 * math.sin(a), .21), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]; c.ball((0, 0, .30), (.10, .10, .035), snowy, .012)
    @gear('laundry', 3.4, 8200)
    def _(c):   # the wash frozen stiff on the line: a gansey, a towel, long johns, mittens and socks, a basket below
        for x in (-1.6, 1.6): c.rod((x, 0, -.4), (x, 0, 1.92), .060, weathered(2)); c.box((x, 0, 1.76), (.08, .62, .08), weathered(1), .02); c.ball((x, 0, 1.94), (.09, .09, .05), snowy, .02)
        for y in (-.26, .26): c.line([(-1.6, y, 1.82), (0, y, 1.75), (1.6, y, 1.82)], .011, hemp, n=6)
        def cloth(P, y, col, t=.026): c.P(lambda x, Y, z: smax(poly2(x, z, P) - .012, np.abs(Y - y - .022 * np.sin(x * 17 + z * 5)) - t, .012), col, (min(q[0] for q in P) - .03, max(q[0] for q in P) + .03, y - .08, y + .08, min(q[1] for q in P) - .03, max(q[1] for q in P) + .03), .006)
        cloth([(-1.32, 1.40), (-1.12, 1.76), (-.98, 1.78), (-.84, 1.72), (-.70, 1.78), (-.56, 1.76), (-.36, 1.40), (-.48, 1.32), (-.62, 1.52), (-.62, 1.02), (-1.06, 1.02), (-1.06, 1.52), (-1.20, 1.32)], -.26, lambda x, y, z: mix(paint(len(x), 0x2E4A6E), 0xF0E8D8, .85 * ((np.abs(z - 1.56) < .055) & (np.sin(x * 70) * np.sin(z * 70) > -.1)).astype(float)))
        cloth([(-.12, 1.76), (.38, 1.76), (.38, 1.06), (-.12, 1.06)], -.26, stripes(0xF0E8D8, 0xB8433A, .20, 2, .72))
        cloth([(.62, 1.77), (1.10, 1.79), (1.14, .92), (.95, .92), (.87, 1.42), (.79, .92), (.60, .92)], -.26, lumpy(0xB8433A, 0x8E2E26, .4, 12))
        for i, (x, q) in enumerate(((-1.2, 0xE0A62C), (-1.0, 0xE0A62C), (-.55, 0x5F8C7C), (-.35, 0x5F8C7C))): cloth([(x - .06, 1.76), (x + .06, 1.76), (x + .065, 1.50), (x, 1.46), (x - .065, 1.50)], .26, q, .032); c.ball((x + .085, .26, 1.62), (.032, .03, .055), q, .015); c.torus((x, .26, 1.74), .06, .016, 0xF0E8D8, flat=1.4)
        for i, (x, q) in enumerate(((.1, 0xF0E8D8), (.28, 0xF0E8D8), (.75, 0xC98E4E), (.93, 0xC98E4E))): cloth([(x - .055, 1.76), (x + .055, 1.76), (x + .055, 1.46), (x + .15, 1.42), (x + .14, 1.34), (x - .02, 1.35), (x - .055, 1.42)], .26, lambda X, Y, Z, q=q: mix(paint(len(X), q), 0xB8433A, ((np.abs(Z - 1.69) < .022)).astype(float)), .03)
        for x, y in ((-1.1, -.26), (-.58, -.26), (-.08, -.26), (.34, -.26), (.66, -.26), (1.06, -.26), (-1.2, .26), (-1.0, .26), (-.55, .26), (-.35, .26), (.1, .26), (.28, .26), (.75, .26), (.93, .26)): c.box((x, y, 1.72), (.026, .05, .10), 0xD8B47A, .008)
        c.lathe([(0, 0), (.22, 0), (.29, .24), (.26, .24), (.20, .03), (0, .03)], lambda x, y, z: mix(paint(len(x), 0xC79A5A), 0x8E6434, .7 * ss(np.sin(z * 150) * np.sin(np.arctan2(y + .1, x - .1) * 24), 0, .6)), (.1, -.1, 0), .010); c.ball((.1, -.1, .22), (.2, .18, .09), 0xF0E8D8, .03, .02, 14)
    @gear('cat', 1.2, 2600, .0026)
    def _(c):   # the harbour cat, a grey tabby loaf waiting on somebody's catch
        g = lambda x, y, z: mix(mix(paint(len(x), 0x8E8A86), 0x5A5654, .8 * ss(np.sin(y * 62 + 3 * np.sin(z * 14)), .25, .8) * (z > .06)), 0xEDE6DA, ss(-y - .5 * z, .085, .125) * (np.abs(x) < .06))
        c.ball((0, .06, .11), (.105, .165, .115), g, .03); c.ball((0, -.09, .12), (.078, .08, .10), g, .03); c.ball((0, -.135, .245), (.078, .068, .066), g, .015)
        for q in (-1, 1): c.rod((q * .048, -.125, .29), (q * .058, -.12, .345), .026, 0x8E8A86, .008); c.ball((q * .030, -.198, .255), (.012, .007, .014), 0xD8B43A); c.ball((q * .030, -.204, .255), (.005, .005, .012), 0x1C1816); c.ball((q * .040, -.165, .022), (.030, .045, .022), 0xEDE6DA, .01); c.rod((q * .02, -.20, .228), (q * .085, -.195, .235), .0022, 0xF6F2EA)
        c.ball((0, -.195, .230), (.026, .018, .017), 0xEDE6DA, .008); c.ball((0, -.211, .239), (.009, .006, .006), 0xC97A72); c.line([(.06, .20, .03), (.13, .12, .03), (.14, 0, .032), (.10, -.10, .035)], .027, g, .020, k=.012)
    @gear('gull', 1.3, 2200, .0026)
    def _(c):   # a gull standing about on a pile, its feathers fluffed for the cold
        W, G_ = 0xF4F2EC, 0x9AA6B0; b = lambda x, y, z: mix(paint(len(x), W), G_, ss(z - .20 + .10 * np.abs(y - .02), 0, .02) * (y > -.05))
        c.P(lambda x, y, z: ell(x, y * .96 + (z - .20) * .26, z, (0, .02, .20), (.075, .145, .085)), b, (-.09, .09, -.16, .20, .09, .31), .02); c.ball((0, -.115, .315), (.050, .058, .050), W, .02); c.rod((0, -.09, .24), (0, -.11, .30), .046, W, k=.02)
        c.rod((0, -.165, .310), (0, -.215, .300), .014, 0xE0A62C, .007); c.ball((0, -.208, .294), .006, 0xC2453A)
        for q in (-1, 1): c.ball((q * .044, -.140, .325), .008, 0x201C1A); c.rod((q * .030, .01, .13), (q * .032, .0, .012), .008, 0xE0A08A); c.ball((q * .032, -.018, .008), (.020, .032, .007), 0xE0A08A); c.P(lambda x, y, z, q=q: ell(x, y, z + (y - .05) * .22, (q * .070, .06, .205), (.020, .135, .058)), lambda x, y, z: mix(paint(len(x), G_), 0x2A2826, (y > .135).astype(float)), (-.1, .1, -.1, .24, .1, .29), .006)
        c.slab([(-.02, 0), (.02, 0), (.03, -.02)], .05, W, (0, .19, .17), .006)
    @gear('mittens', 1.4, 1800, .0026)
    def _(c):   # somebody's lost mittens, stuck on two sticks to be found
        for i, x in enumerate((-.09, .09)): c.rod((x, 0, -.2), (x * 1.1, 0, .52), .012, oak(2)); c.ball((x * 1.1, 0, .60), (.055, .035, .085), stripes(0xB8433A, 0xF0E8D8, .05, 2, .6), .01); c.ball((x * 1.1 + (.06 if i else -.06), 0, .56), (.026, .024, .045), 0xB8433A, .015); c.torus((x * 1.1, 0, .52), .044, .016, 0xF0E8D8, flat=1.4)
    INKY = 0x2A2320
    # the leftovers build() joins into one mesh the game never shows (it needs at least one piece that isn't a mover)
    @piece('rest', 2, 100, (0, 8, 0, 0))
    def _(c): c.ball((0, 0, .1), .1, SNOW)
if KEY == 'fire':   # the fire ring: road_life.gd stands two people round it 1.25 m out, at .9 and 3.3 rad from its front
    @piece('ring', 3, 7600, (0, 0, 0, 0))
    def _(c):
        for k in range(11): a = k / 11 * tau; c.ball((.66 * math.cos(a), .66 * math.sin(a), .10), (.19, .19, .15), stony(STONES[k % 4], tone(STONES[k % 4], .75), 12, .5), .015, .012, 12)
        c.cyl((0, 0, -.1), .56, .15, lambda x, y, z: mix(paint(len(x), 0x2A2624), 0x6A625C, ss(noise(x, y, z, 26), 0, .7)), .02)
        for k in range(6): a = k / 6 * tau + .3; c.rod((.42 * math.cos(a), .42 * math.sin(a), .10), (.05 * math.cos(a), .05 * math.sin(a), .56), .062, grain(0x4A3528, 0x201814, 2, 40, .7), .045)
        for k in range(3): a = k / 3 * tau + .5; c.rod((.88 * math.cos(a), .88 * math.sin(a), -.1), (-.04 * math.cos(a), -.04 * math.sin(a), 1.62), .030, oak(2), .024)
        c.torus((0, 0, 1.50), .05, .022, hemp); c.rod((0, 0, 1.5), (0, 0, 1.12), .010, IRON); c.lathe([(0, .78), (.13, .78), (.19, .86), (.18, 1.0), (.20, 1.02), (0, 1.03)], IRON, r=.012, ribs=0); c.line([(-.19, 0, 1.0), (-.10, 0, 1.13), (.10, 0, 1.13), (.19, 0, 1.0)], .010, IRON); c.line([(.17, 0, .88), (.27, 0, .92), (.31, 0, 1.0)], .024, IRON)
    @piece('logbench', 2.8, 3200, *[(1.95 * math.cos(math.radians(a)), 1.95 * math.sin(math.radians(a)), 0, a + 90) for a in (18, 108, 198)])
    def _(c): c.rod((-.85, 0, .36), (.85, 0, .36), .17, lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 0, 40, .6)(x, y, z), 0xD9B27C, (np.abs(x) > .93).astype(float) * 0 + (np.abs(x) > .96).astype(float))); [c.rod((g * .55, 0, -.2), (g * .55, 0, .22), .14, oak(2)) for g in (-1, 1)]; c.P(lambda x, y, z: smax(np.abs(np.hypot(y, z - .36) - .175) - .03 - .012 * noise(x, y, z, 9), np.maximum(.44 - z, np.abs(x + .45) - .36), .03), snowy, (-.85, 0, -.22, .22, .4, .62), .02)
    @piece('mugs', 2, 1500, (1.2, -1.25, 0, 0))
    def _(c): c.cyl((0, 0, -.1), .20, .52, lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 2, 40, .6)(x, y, z), 0xD9B27C, (z > .39).astype(float)), .02); c.cup((-.07, 0, .42), .045, .095, 0xB8433A, .010, fill=0x5A3420); c.cup((.08, -.03, .42), .045, .095, 0x4F6F88, .010, fill=0x5A3420)
    @glows('VillageEmber', 0xFF7A2C, 3.0, 2.2, 500, (0, 0, 0, 0))
    def _(c): [c.ball((.30 * math.cos(a) * (k % 3) / 2, .30 * math.sin(a) * (k % 3) / 2, .10), (.09, .08, .05), 0) for k, a in enumerate(np.linspace(0, 11, 14))]
    EXTRA['Fire'] = [(0, 0, .18)]
    VIEWS = {'front': ((-1.6, -4.5, 2.2), (0, 0, .5))}

if __name__ == '__main__':
    S_.build('village_' + KEY, views=VIEWS, movers=MOVERS, size=SIZE, solids=lambda: [*rooms(), *marks()])
