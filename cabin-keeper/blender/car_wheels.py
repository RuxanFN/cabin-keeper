# The keeper's pickup's wheels: all-terrain tyres with a cut tread, on cream steel wheels with satin dog-dish caps.
# exec'd by build_car.py inside its globals (WW, WR, mats, mesh, lathe, boolean, join...). Built at the origin, outer face +X.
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

def tyre_parts(nm):
    ps = tyre_wide(nm)
    for o in ps: narrow(o)
    return ps

def narrow(o):
    """The shapes here are drawn for a .28 tyre: squeeze them to the car's."""
    o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.data.transform(Matrix.Diagonal((WW / .28, 1, 1, 1)))

def tyre_wide(nm):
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
    return ps

def rim_parts(nm):
    """A pressed steel wheel: a rolled lip and an open barrel, a stepped cream dish, and a big satin cap with eight slots round
    a domed centre. The brake drum behind belongs to the axle (car_chassis.py)."""
    ps = [lathe(nm + 'Barrel', (0, 0, 0), (1, 0, 0), [(.108, .236), (.122, .240), (.130, .236), (.131, .229), (.122, .222), (.104, .216), (.086, .213), (.0, .207), (-.085, .214), (-.108, .226), (-.118, .234),
                                                      (-.114, .241), (-.106, .238), (-.09, .224), (0, .216), (.09, .226), (.108, .236)], STEEL, seg=64),
          lathe(nm + 'Dish', (0, 0, 0), (1, 0, 0), [(.050, 0), (.050, .10), (.050, .213), (.088, .213), (.094, .206), (.092, .196), (.084, .186), (.082, .176), (.088, .166), (.090, .156), (.088, .148), (.084, 0)], STEEL, seg=64)]
    cap = lathe(nm + 'Cap', (0, 0, 0), (1, 0, 0), [(.080, 0), (.080, .150), (.090, .152), (.096, .149), (.098, .143), (.100, .136), (.110, .124), (.116, .108), (.1165, .082), (.112, .070), (.108, .064), (.110, .060),
                                                   (.124, .056), (.134, .049), (.139, .036), (.141, .018), (.1415, 0)], SATIN, seg=64)
    cutters = []
    for k in range(8):
        a = (k + .5) / 8 * math.tau; pts = rounded([(math.cos(a + d) * r, math.sin(a + d) * r) for (d, r) in ((-.165, .108), (.165, .108), (.165, .133), (-.165, .133))], .006, 3); n = len(pts)
        cutters.append(mesh('Slot', [(.0965, y, z) for (y, z) in pts] + [(.16, y, z) for (y, z) in pts], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], RECESS))
    cut = join('Slots', cutters); boolean(cap, cut); kill(cut); ps.append(cap)
    ps.append(turned('Valve', (.090, .205, 0), (.118, .200, 0), [(0, .0035), (.7, .0035), (1, .0025)], DARK, seg=6))
    for o in ps: narrow(o)
    return ps
