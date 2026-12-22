# The keeper's car's outer skin: a sculpted body instead of an extruded box. exec'd by build_car.py inside its globals
# (WY, WZ, ARCH, BELT, TOP, mats, mesh, world_bvh...). One lofted shell of cross-sections along the car: barrelled sides,
# swollen wings over all four wheels, front wings lower than a crowned hood with a valley between, rounded nose and tail.
# `skin(s, y, z)` is the finished side surface (rays into the uncut shell), so the wood, chrome and arches follow it.
# Front is +Y. The cabin (car_cabin.py) needs the sides outside x .80 from z .42 up and the deck at BELT for |x| < .78.
NOSE_Y, TAIL_Y = (1.70, 1.89), (-1.74, -1.88)      # where the ends start to round off, and their flat faces
VALLEY = .665                                      # the line between hood and front wing (the hood's shut line runs here)
SILL = .32

def sstep(t): t = max(0., min(1., t)); return t * t * (3 - 2 * t)

def spline(keys):
    """A smooth line through (t, value) keys that never overshoots them (Fritsch-Carlson)."""
    T, V = [k[0] for k in keys], [k[1] for k in keys]; n = len(T)
    D = [(V[i + 1] - V[i]) / (T[i + 1] - T[i]) for i in range(n - 1)]
    M = [D[0]] + [0. if D[i - 1] * D[i] <= 0 else 2 * D[i - 1] * D[i] / (D[i - 1] + D[i]) for i in range(1, n - 1)] + [D[-1]]
    def f(t):
        if t <= T[0]: return V[0]
        if t >= T[-1]: return V[-1]
        i = max(k for k in range(n - 1) if T[k] <= t); h = T[i + 1] - T[i]; u = (t - T[i]) / h
        return ((2 * u ** 3 - 3 * u * u + 1) * V[i] + (u ** 3 - 2 * u * u + u) * h * M[i] + (3 * u * u - 2 * u ** 3) * V[i + 1] + (u ** 3 - u * u) * h * M[i + 1])
    return f

side_base = spline([(.32, .812), (.42, .838), (.55, .858), (.70, .868), (.82, .868), (.90, .862), (1.0, .855)])
hood_z = spline([(.55, 1.0), (.85, 1.004), (1.15, .996), (1.45, .976), (1.70, .948), (1.89, .925)])
wing_z = spline([(.45, 1.0), (.70, .985), (.95, .966), (1.2, .955), (1.5, .938), (1.70, .918), (1.89, .895)])

def bulge(y):
    """How far the wing over the nearer wheel swells, 0..1. Nothing of it reaches the front door."""
    return max(sstep((.76 - abs(y - sy * WY)) / .40) for sy in (1, -1))

def side_x(y, z): return side_base(z) + .072 * bulge(y) * (1 - .35 * sstep((.55 - z) / .25))

def top_z(x, y):
    x = abs(x); k = sstep((y - .54) / .3)
    if k <= 0: return BELT
    h, w = hood_z(y), wing_z(y)
    low = min(h - .052, w - .012)                                     # the valley's floor
    if x <= VALLEY: z = low + (h - low) * (1 - (x / VALLEY) ** 2.6) + .007 * max(0., 1 - x / .07)   # crowned, a ridge down the middle
    else: z = low + (w - low) * sstep((x - VALLEY) / .085)
    return BELT + (z - BELT) * k

def section(y):
    """Half a cross-section at y, from the middle of the floor round the outside to the middle of the top."""
    b = bulge(y); front = sstep((y - .54) / .3)
    zs = .87 - .06 * b * front - .03 * b * (1 - front)                # the shoulder starts lower on the wings
    xt = .785 - .01 * front                                          # where it meets the top
    xs, zt = side_x(y, zs), top_z(xt, y)
    x0, z1 = side_x(y, SILL + .05), SILL + .05
    P = [(0, SILL), (.35, SILL), (.62, SILL), (x0 - .05, SILL)]
    P += [((1 - t) ** 2 * (x0 - .05) + 2 * (1 - t) * t * (x0 - .004) + t * t * x0, (1 - t) ** 2 * SILL + 2 * (1 - t) * t * SILL + t * t * z1) for t in (.33, .66, 1.)]
    P += [(side_x(y, z1 + (zs - z1) * k / 13), z1 + (zs - z1) * k / 13) for k in range(1, 14)]
    P += [((1 - t) ** 2 * xs + 2 * (1 - t) * t * (xs - .002) + t * t * xt, (1 - t) ** 2 * zs + 2 * (1 - t) * t * zt + t * t * zt) for t in (k / 9 for k in range(1, 10))]
    P += [(x, top_z(x, y)) for x in (.755, .735, .715, .695, .68, VALLEY, .65, .625, .59, .54, .47, .39, .30, .21, .13, .07, .035, 0)]
    def end(yy, a, c, dx, dt, db):                                    # the ends draw in along a quarter ellipse
        e = max(0., min(1., (yy - a) / (c - a))); f = 1 - math.sqrt(max(0., 1 - e * e))
        return [(x * (1 - dx * f / .87), z - dt * f * max(0., (z - .6) / .35) + db * f * max(0., (.6 - z) / .28)) for (x, z) in P]
    if y > NOSE_Y[0]: P = end(y, *NOSE_Y, .115, .062, .10)
    elif y < TAIL_Y[0]: P = end(y, *TAIL_Y, .085, .045, .08)
    return P

def body_shell(name, m):
    ys = [TAIL_Y[0] + (TAIL_Y[1] - TAIL_Y[0]) * math.sin(math.radians(a)) for a in (90, 78, 66, 54, 42, 30, 18, 8)]
    n = 60; ys += [TAIL_Y[0] + (NOSE_Y[0] - TAIL_Y[0]) * k / n for k in range(n + 1)]
    ys += [NOSE_Y[0] + (NOSE_Y[1] - NOSE_Y[0]) * math.sin(math.radians(a)) for a in (8, 18, 30, 42, 54, 66, 78, 90)]
    vs, fs = [], []
    for y in ys:
        P = section(y); vs += [(x, y, z) for (x, z) in P] + [(-x, y, z) for (x, z) in P[-2:0:-1]]
    N = len(vs) // len(ys)
    for a in range(len(ys) - 1):
        for k in range(N): fs.append((a * N + k, a * N + (k + 1) % N, (a + 1) * N + (k + 1) % N, (a + 1) * N + k))
    fs += [tuple(range(N)), tuple(range(len(vs) - N, len(vs)))]
    return mesh(name, vs, fs, m)

def make_skin(o):
    bvh = world_bvh([o])
    def skin(s, y, z):
        p = bvh.ray_cast(Vector((s * 3, y, max(z, SILL + .03))), Vector((-s, 0, 0)))[0]
        return abs(p.x)
    return skin

def clad(name, s, left, right, z0, z1, t, m, ease=.005, res=.035):
    """A strip of trim lying on the body's side s between y left(z) and right(z), z0 to z1: t proud, its edges eased. Closed,
    so the door's cut can go through it."""
    def cuts(a, b, r):
        L = b - a; e = min(ease, L * .3); k = max(1, math.ceil((L - 2 * e) / r))
        return [0.] + [(e + (L - 2 * e) * i / k) / L for i in range(k + 1)] + [1.]
    vv = cuts(z0, z1, res); uu = cuts(0, max(right(z) - left(z) for z in (z0, z1)), res); nu, nv = len(uu), len(vv)
    vs = []
    for back in (False, True):
        for j, v in enumerate(vv):
            z = z0 + (z1 - z0) * v
            for i, u in enumerate(uu):
                y = left(z) + (right(z) - left(z)) * u; edge = i in (0, nu - 1) or j in (0, nv - 1)
                vs.append((s * (skin(s, y, z) + (-.012 if back else t - ease * .8 if edge else t)), y, z))
    F, B = (lambda i, j: j * nu + i), (lambda i, j: nu * nv + j * nu + i); fs = []
    for j in range(nv - 1):
        for i in range(nu - 1):
            fs += [(F(i, j), F(i + 1, j), F(i + 1, j + 1), F(i, j + 1)), (B(i, j + 1), B(i + 1, j + 1), B(i + 1, j), B(i, j))]
    for i in range(nu - 1): fs += [(F(i, 0), B(i, 0), B(i + 1, 0), F(i + 1, 0)), (F(i + 1, nv - 1), B(i + 1, nv - 1), B(i, nv - 1), F(i, nv - 1))]
    for j in range(nv - 1): fs += [(F(0, j + 1), B(0, j + 1), B(0, j), F(0, j)), (F(nu - 1, j), B(nu - 1, j), B(nu - 1, j + 1), F(nu - 1, j + 1))]
    return mesh(name, vs, fs, m)

def woodwork(s):
    """The wood on one side: an ash frame round walnut panels between the wheel arches, its ends curved with them, and a
    chrome bead along the top."""
    def arc(R): return lambda z: WY - math.sqrt(R * R - (z - WZ) ** 2)
    e0, e1 = arc(.575), arc(.635)
    neg = lambda f: (lambda z: -f(z))
    at = lambda y: (lambda z: y)
    P = [clad('Panel', s, neg(e1), e1, .495, .825, .005, WALNUT_OUT),
         clad('RailTop', s, neg(e0), e0, .815, .863, .020, ASH), clad('RailLow', s, neg(e0), e0, .455, .505, .020, ASH),
         clad('PostR', s, neg(e0), neg(e1), .503, .817, .018, ASH), clad('PostF', s, e1, e0, .503, .817, .018, ASH),
         clad('Bead', s, neg(e0), e0, .867, .879, .011, CHROME, ease=.004)]
    for y in (.400, .02, -.360): P.append(clad('Batten', s, at(y - .026), at(y + .026), .503, .817, .017, ASH))
    return P

def flare(sx, sy):
    """A rubber arch lip: it follows the wing's own surface round the wheel, standing a little proud and rolled into the well."""
    vs, fs = [], []; n = 40; a0, a1 = math.radians(-9), math.radians(189)
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n; t = min(1., min(i, n - i) / 3)
        def at(r, out, deep=None):
            y, z = sy * WY + math.cos(a) * r, WZ + math.sin(a) * r
            return (sx * (skin(sx, y, z) + out if deep is None else deep), y, z)
        w = .034 + .014 * t
        x_in = skin(sx, sy * WY + math.cos(a) * (ARCH + .012), WZ + math.sin(a) * (ARCH + .012))
        vs += [at(ARCH - .006, 0, x_in - .07), at(ARCH - .008, 0, x_in + .012), at(ARCH + .002, 0, x_in + .021), at(ARCH + .016, .023), at(ARCH + w - .010, .018), at(ARCH + w, .008), at(ARCH + w + .001, -.012)]
    for i in range(n):
        for k in range(6): fs.append((i * 7 + k, i * 7 + k + 1, (i + 1) * 7 + k + 1, (i + 1) * 7 + k))
        fs.append((i * 7 + 6, i * 7, (i + 1) * 7, (i + 1) * 7 + 6))
    fs += [tuple(range(7)), tuple(n * 7 + k for k in range(6, -1, -1))]
    return mesh('Flare', vs, fs, DARK)

def ring_loft(name, pts, prof, place, m):
    """A moulding round a closed 2D outline: prof is [(offset outward, height)], place(p2, height) -> 3D. Closed on itself."""
    rings = [[place(p, h) for p in offset_loop(pts, d)] for (d, h) in prof]; n = len(pts); q = len(prof)
    return mesh(name, [tuple(v) for r in rings for v in r],
                [(r * n + k, r * n + (k + 1) % n, (r + 1) % q * n + (k + 1) % n, (r + 1) % q * n + k) for r in range(q) for k in range(n)], m)

def roof_cap():
    """The roof panel: one pressed, crowned sheet with soft corners that oversails the pillars and windscreen a little."""
    f, r, h = g_front(1.45) + .030, g_rear(1.45) - .030, g_side(1.45) + .024
    cy, hy = (f + r) / 2, (f - r) / 2
    out = rounded([(-h, -hy), (h, -hy), (h, hy), (-h, hy)], .13, 9); vs = []
    prof = [(.045, -.050), (.010, -.050), (.001, -.045), (0, -.036), (.001, -.024), (.007, -.010), (.018, .001), (.036, .008), (.07, .014), (.12, .019), (.20, .024), (.30, .028), (.42, .030)]
    for (i, z) in prof: vs += [(x * (1 - i / h), cy + y * (1 - i / hy), TOP + z) for (x, y) in out]
    n = len(out); fs = [(a * n + k, a * n + (k + 1) % n, (a + 1) * n + (k + 1) % n, (a + 1) * n + k) for a in range(len(prof) - 1) for k in range(n)]
    return mesh('RoofCap', vs, fs + [tuple(range(len(vs) - n, len(vs)))], CREAM)

def bumper_bar(d):
    """A pressed chrome bar bowed across the car and wrapped round its corners; d 1 front, -1 rear."""
    y0 = 1.94 if d > 0 else 1.93; half = [(.945, y0 - .195)] + [(.80 + .145 * math.cos(a), y0 - .15 + .15 * math.sin(a)) for a in (math.radians(k * 11.25) for k in range(9))]
    half += [(x, y0 + .035 * (1 - (x / .8) ** 2)) for x in (.7, .6, .5, .4, .3, .2, .1, 0)]
    path = [Vector((-x, y)) for (x, y) in half] + [Vector(p) for p in half[-2::-1]]
    sec = [(-.012, -.046), (.006, -.052), (.018, -.046), (.023, -.032), (.023, -.014), (.017, -.008), (.017, .008), (.023, .014), (.023, .032), (.018, .046), (.006, .052), (-.012, .046)]
    vs, fs, n, q = [], [], len(path), len(sec)
    for i, p in enumerate(path):
        t = (path[min(n - 1, i + 1)] - path[max(0, i - 1)]).normalized(); nn = Vector((-t.y, t.x)); k = .72 if i in (0, n - 1) else 1
        for (o, z) in sec: c = p + nn * o * k; vs.append((c.x, d * c.y, .40 + z * k))
    for i in range(n - 1):
        for k in range(q): fs.append((i * q + k, i * q + (k + 1) % q, (i + 1) * q + (k + 1) % q, (i + 1) * q + k))
    return mesh('Bumper', vs, fs + [tuple(range(q)), tuple(range((n - 1) * q, n * q))], CHROME)

def prism_xz(name, pts, y0, y1, m):
    n = len(pts)
    return mesh(name, [(x, y0, z) for (x, z) in pts] + [(x, y1, z) for (x, z) in pts],
                [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m)

def clad_bar(name, w, y, z, m):
    """The grille's cross bar: a slim half-round rail from side to side."""
    return turned(name, (-w, y, z), (w, y, z), [(0, .010), (1, .010)], m, seg=10)
