# The keeper's car's wheels: all-terrain tyres with a cut tread and lettered sidewalls, on dished eight-window steel wheels.
# exec'd by build_car.py inside its globals (WW, WR, mats, mesh, lathe, boolean, join...). Built at the origin, outer face +X.
LETTER = mat('TyreLetter', 0xD9D2BE, .85)
# the carcass from the bead out to the middle of the crown: (x, r). The tread blocks stand on it; it is the grooves' floor
TYRE_SEC = [(.108, .232), (.119, .238), (.126, .250), (.134, .272), (.1385, .296), (.1375, .318), (.131, .338), (.119, .354), (.100, .3625), (.06, .3665), (0, .368)]

def crown(x):
    """Radius of the tread's face at x across the tyre: nearly flat, rounding off over the shoulders."""
    a = abs(x); return WR - .0012 - .10 * a * a - 1.9 * max(0., a - .092) ** 1.45

def carcass(x):
    """Radius of the carcass under the tread at x."""
    P = TYRE_SEC[5:][::-1]; a = abs(x)
    for (x0, r0), (x1, r1) in zip(P, P[1:]):
        if a <= x1: return r0 + (r1 - r0) * (a - x0) / (x1 - x0)
    return P[-1][1]

def tread_block(poly, ang, ease=.0022):
    """One block: poly is its outline (x across, s along the tread, metres), set at angle ang, its top edges eased."""
    n = len(poly); inner = offset_loop(poly, -ease); vs = []
    for pts, r in ((poly, lambda x: carcass(x) - .004), (poly, lambda x: crown(x) - ease), (inner, crown)):
        for p in pts:
            a = ang + p[1] / WR; vs.append((p[0], math.cos(a) * r(p[0]), math.sin(a) * r(p[0])))
    fs = [tuple(range(2 * n, 3 * n))] + [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(2) for i in range(n)]
    return vs, fs

def tyre_parts(nm, letters=True):
    ps = tyre_wide(nm, letters)
    for o in ps: narrow(o)
    return ps

def narrow(o):
    """The shapes here are drawn for a .28 tyre: squeeze them to the car's."""
    o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.data.transform(Matrix.Diagonal((WW / .28, 1, 1, 1)))

def tyre_wide(nm, letters):
    ps = []; seg = 72
    sec = TYRE_SEC + [(-x, r) for (x, r) in TYRE_SEC[-2::-1]] + [(-.100, .226), (.100, .226)]
    q = len(sec); vs = [(x, math.cos(k / seg * math.tau) * r, math.sin(k / seg * math.tau) * r) for k in range(seg) for (x, r) in sec]
    ps.append(mesh(nm + 'Tyre', vs, [(k * q + i, k * q + (i + 1) % q, (k + 1) % seg * q + (i + 1) % q, (k + 1) % seg * q + i) for k in range(seg) for i in range(q)], TIRE))
    # five rows: a zigzag centre rib, notched blocks either side, lugs that reach over the shoulders, every other one further
    N = 30; pitch = math.tau * WR / N; g = .0065; h = (pitch - g) / 2; vs, fs = [], []
    def lay(poly, ang):
        v, f = tread_block(poly, ang); b = len(vs); vs.extend(v); fs.extend(tuple(b + i for i in t) for t in f)
    for k in range(N):
        a = k / N * math.tau; x1 = .134 if k % 2 == 0 else .124
        lay([(-.019, -h + .008), (-.004, -h), (.019, -h + .012), (.019, h + .004), (.004, h - .004), (-.019, h)], a)
        notched = [(.026, -h), (.050, -h + .010), (.064, -h + .006), (.064, -.004), (.056, 0), (.056, .008), (.064, .012), (.064, h + .002), (.048, h + .004), (.026, h - .008)]
        lug = [(.071, -h + .004), (.100, -h + .008), (x1, -h + .010), (x1, h - .006), (.100, h - .004), (.090, h), (.071, h - .004)]
        for s in (-1, 1):
            b = a + (.35 if s > 0 else .65) * pitch / WR
            lay([(s * x, y) for (x, y) in notched], b); lay([(s * x, y) for (x, y) in lug], b + .45 * pitch / WR)
    ps.append(mesh(nm + 'Tread', vs, fs, TIRE))
    for s in (-1, 1):
        for x, r, w in ((.1265, .249, .0022), (.1385, .312, .0020)):          # a rim guard and a mould line
            ps.append(torus(nm + 'Rib', r, w, (s * x, 0, 0), TIRE, rot=(0, math.pi / 2, 0), seg=72, ring=6))
    if letters:
        # the garage's own brand (Hollis Oil & Gas, godot/scripts/garage.gd): the family name over the model's
        for txt, at, size in (('HOLLIS', math.pi / 2, .050), ('FROSTBITER', -math.pi / 2, .034)): ps.append(side_text(nm + 'Letters', txt, at, size))
    return ps

def side_text(name, txt, at, size):
    """Raised letters round the outer sidewall, centred at angle `at` (0 is +Y, a quarter turn is up), tops outward."""
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = txt; cu.size = size; cu.align_x = 'CENTER'; cu.space_character = 1.12
    cu.resolution_u = 2; cu.extrude = .0012; cu.offset = .0007
    t = bpy.data.objects.new(name, cu); coll().objects.link(t); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t, do_unlink=True)
    P = TYRE_SEC[:7]
    for v in me.vertices:   # seen from outside (+X) with up up, +Y is to the right, so reading order runs with falling angle
        r = .281 - .33 * size + v.co.y; a = at - v.co.x / .281
        x = next(x0 + (x1 - x0) * (r - r0) / (r1 - r0) for (x0, r0), (x1, r1) in zip(P, P[1:]) if r <= r1)
        v.co = (x + v.co.z + .0004, math.cos(a) * r, math.sin(a) * r)
    me.materials.clear(); me.materials.append(LETTER)
    o = bpy.data.objects.new(name, me); coll().objects.link(o); return o

def rim_parts(nm):
    """A pressed steel wheel: a rolled lip and an open barrel, a dished centre with eight windows cut through it, five lug
    nuts and a small domed chrome cap. The brake drum seen through the windows belongs to the axle (car_chassis.py)."""
    bar = lathe(nm + 'Barrel', (0, 0, 0), (1, 0, 0), [(.110, .238), (.122, .243), (.129, .240), (.128, .233), (.112, .224), (.070, .211), (.0, .207), (-.085, .214), (-.108, .226), (-.118, .234),
                                                      (-.114, .241), (-.106, .238), (-.09, .224), (0, .216), (.09, .224), (.110, .238)], STEEL, seg=56)
    c = (-.018, 0, 0)                   # the centre sits this far in from the lip
    disc = lathe(nm + 'Disc', c, (1, 0, 0), [(.052, 0), (.052, .06), (.046, .10), (.064, .145), (.062, .175), (.040, .2095), (.056, .2115), (.076, .180), (.078, .145), (.060, .108),
                                                     (.064, .096), (.074, .088), (.076, .0)], STEEL, seg=56)
    cutters = []
    for k in range(8):
        a = (k + .5) / 8 * math.tau
        pts = rounded([(math.cos(a + d) * r, math.sin(a + d) * r) for (d, r) in ((-.25, .131), (.25, .131), (.275, .187), (-.275, .187))], .014, 4); n = len(pts)
        cutters.append(mesh('Window', [(-.02, y, z) for (y, z) in pts] + [(.12, y, z) for (y, z) in pts],
                            [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], STEEL))
    cut = join('Windows', cutters); boolean(disc, cut); kill(cut)
    ps = [bar, disc, lathe(nm + 'Cap', c, (1, 0, 0), [(.07, 0), (.07, .047), (.082, .047), (.088, .044), (.092, .038), (.104, .032), (.112, .020), (.115, .008), (.1155, 0)], CHROME, seg=32),
          lathe(nm + 'Stripe', (0, 0, 0), (1, 0, 0), [(.121, .2325), (.1300, .2335), (.1302, .2365), (.125, .2385), (.121, .2325)], PAINT, seg=56)]
    for k in range(5):
        a = k / 5 * math.tau + .3
        ps.append(lathe('Nut', (c[0] + .073, math.cos(a) * .068, math.sin(a) * .068), (1, 0, 0), [(0, 0), (0, .0115), (.004, .0115), (.0045, .0088), (.016, .0085), (.020, .005), (.0205, 0)], CHROME, seg=6))
    ps.append(turned('Valve', (.108, .214, 0), (.134, .205, 0), [(0, .0035), (.7, .0035), (1, .0025)], DARK, seg=6))
    for o in ps: narrow(o)
    return ps
