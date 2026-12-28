# The keeper's pickup's outer skin (an early-eighties American half-ton). exec'd by build_car.py inside its globals (AY, WZ,
# BELT, mats, mesh, world_bvh...). One lofted shell of cross-sections along the truck: slab sides with a crease at the
# shoulder, a rounded shoulder above it, a long flat hood with two raised creases, square nose and tail. The rows of the loft
# lie on the edges of the paint's bands, so cream and blue meet on a clean line; the moulding covers the join.
# `skin(s, y, z)` is the finished side surface (rays into the uncut shell), so the trim and the arch lips follow it.
# Front is +Y. The cabin (car_cabin.py) needs the sides outside x .80 and the deck at BELT for |x| < .80.
NOSE_Y, TAIL_Y = (1.79, 1.855), (-2.375, -2.42)    # where the ends start to round off, and their flat faces
VALLEY = .765                                      # the hood's shut line, |x|
SILL = .385
STRIP, STRIPE = (.575, .640), (.978, 1.026)        # the black rub strip; the grey pinstripe moulding: cream lies between them
CREASE = 1.026
# the front of the wheel openings and of the blue lips round them, from the axle: (along the truck, z), top middle to foot
OPENING = [(0, .815), (.12, .815), (.215, .806), (.300, .775), (.360, .715), (.398, .635), (.420, .53), (.432, .44), (.436, SILL - .02)]
LIP = [(0, .902), (.15, .902), (.265, .893), (.355, .862), (.420, .803), (.470, .722), (.505, .640), (.528, .575), (.540, .49), (.545, SILL)]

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

side_low = spline([(.385, .868), (.41, .888), (.45, .904), (.52, .918), (.60, .927), (.72, .934), (.85, .938), (.978, .940), (CREASE, .940)])
side_up = spline([(CREASE, .940), (1.05, .932), (1.09, .924), (1.135, .914), (1.21, .892)])
hood_z = spline([(.56, 1.238), (.80, 1.240), (1.10, 1.232), (1.40, 1.212), (1.62, 1.184), (1.75, 1.155), (1.82, 1.125), (1.855, 1.098)])
wing_z = spline([(.45, BELT), (.80, 1.212), (1.10, 1.200), (1.40, 1.180), (1.62, 1.155), (1.75, 1.130), (1.82, 1.106), (1.855, 1.085)])

def side_x(y, z): return side_low(z) if z <= CREASE else side_up(z)

def top_z(x, y):
    x = abs(x); k = sstep((y - .50) / .10)
    if k <= 0: return BELT
    h, w = hood_z(y), wing_z(y); f = sstep((1.84 - y) / .25)
    t = min(1., x / VALLEY); z = h + (w - h) * t ** 2.4                # crowned, falling to the wings
    z += f * (.017 * sstep((.462 - x) / .022) - .007 * (1 - sstep(abs(x - .482) / .030)))   # the raised middle, a crease along each side of it
    return BELT + (z - BELT) * k

TOPX = (.835, .81, .785, VALLEY, .74, .70, .64, .57, .52, .495, .475, .46, .445, .432, .42, .39, .32, .22, .11, 0)
LOWZ = (.41, .44, .48, .53, STRIP[0], STRIP[1], .70, .76, .82, .88, .93, STRIPE[0], 1.004, CREASE)
def section(y):
    """Half a cross-section at y, from the middle of the floor round the outside to the middle of the top."""
    front = sstep((y - .50) / .30); zt = top_z(TOPX[0], y)
    zs = max(CREASE + .012, zt - .075 - .035 * front); xs = side_x(y, zs); xt = .845 - .008 * front
    P = [(0, SILL), (.35, SILL), (.62, SILL), (.80, SILL), (side_low(SILL) - .012, SILL)]
    P += [(side_x(y, z), z) for z in LOWZ]
    P += [(side_x(y, CREASE + (zs - CREASE) * k / 4), CREASE + (zs - CREASE) * k / 4) for k in range(1, 5)]
    P += [((1 - t) ** 2 * xs + 2 * (1 - t) * t * (xs - .008) + t * t * xt, (1 - t) ** 2 * zs + 2 * (1 - t) * t * (zt - .002) + t * t * zt) for t in (k / 8 for k in range(1, 9))]
    P += [(x, top_z(x, y)) for x in TOPX]
    def end(a, c, dx):                                                # the ends draw in round the corner
        e = max(0., min(1., (y - a) / (c - a))); f = 1 - math.sqrt(max(0., 1 - e * e))
        return [(x - dx * f * min(1., x / .5), z) for (x, z) in P]
    if y > NOSE_Y[0]: P = end(*NOSE_Y, .050)
    elif y < TAIL_Y[0]: P = end(*TAIL_Y, .040)
    return P

def body_shell(name, m, band):
    """The whole shell in m, the band between the mouldings in `band`."""
    ends = (8, 18, 30, 42, 54, 66, 78, 90)
    ys = [TAIL_Y[0] + (TAIL_Y[1] - TAIL_Y[0]) * math.sin(math.radians(a)) for a in ends[::-1]]
    n = 34; ys += [TAIL_Y[0] + (.50 - TAIL_Y[0]) * k / n for k in range(n + 1)]
    ys += [.52, .54, .56, .58, .60, .64] + [.70 + (NOSE_Y[0] - .70) * k / 18 for k in range(19)]
    ys += [NOSE_Y[0] + (NOSE_Y[1] - NOSE_Y[0]) * math.sin(math.radians(a)) for a in ends]
    vs, fs = [], []
    for y in ys:
        P = section(y); vs += [(x, y, z) for (x, z) in P] + [(-x, y, z) for (x, z) in P[-2:0:-1]]
    N = len(vs) // len(ys); H = N // 2
    for a in range(len(ys) - 1):
        for k in range(N): fs.append((a * N + k, a * N + (k + 1) % N, (a + 1) * N + (k + 1) % N, (a + 1) * N + k))
    for b in (0, len(vs) - N):                                        # the flat ends in level strips, so the bands run across them
        for k in range(H): fs.append(tuple(dict.fromkeys((b + k, b + k + 1, b + (N - k - 1) % N, b + (N - k) % N))))
    o = mesh(name, vs, fs, m); o.data.materials.append(band)
    for p in o.data.polygons:
        if STRIP[1] < p.center.z < STRIPE[0] and p.center.y < 1.84: p.material_index = 1
    return o

def make_skin(o):
    bvh = world_bvh([o])
    def skin(s, y, z):
        p = bvh.ray_cast(Vector((s * 3, y, max(z, SILL + .004))), Vector((-s, 0, 0)))[0]
        return abs(p.x)
    return skin

def outline(half, sy, steps=5):
    """A wheel opening's or lip's whole outline from its front half: (y, z) from the rear foot over the top to the front foot."""
    P = [Vector(p) for p in half]; P = [Vector((-P[1].x, P[1].y))] + P + [P[-1] * 2 - P[-2]]; out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(steps):
            t = k / steps; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-2]); y = AY[sy]
    return [(y - p.x, p.y) for p in out[:0:-1]] + [(y + p.x, p.y) for p in out]

def opening_at(sy, z):
    """Half the wheel opening's width at height z."""
    P = OPENING
    if z >= P[0][1]: return 0.
    return next((a[0] + (b[0] - a[0]) * (a[1] - z) / (a[1] - b[1]) for a, b in zip(P, P[1:]) if b[1] <= z < a[1]), P[-1][0])

def ribbon(name, frames, prof, m, closed=False):
    """Sweep a closed profile [(across, out)] along frames [(point, across, out)]: mouldings that lie on the body."""
    vs, fs, n, q = [], [], len(frames), len(prof)
    for c, a, o in frames: vs += [tuple(Vector(c) + Vector(a) * u + Vector(o) * h) for (u, h) in prof]
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for k in range(q): fs.append((i * q + k, i * q + (k + 1) % q, j * q + (k + 1) % q, j * q + k))
    if not closed: fs += [tuple(range(q)), tuple(range((n - 1) * q, n * q))]
    return mesh(name, vs, fs, m)

def bead(r, u=0., h=0., seg=8):
    """A half-round moulding's section, r half wide, sunk a little into the panel."""
    return [(u + r, h - .008)] + [(u + r * math.cos(a), h + r * .85 * math.sin(a)) for a in (math.pi * k / seg for k in range(seg + 1))] + [(u - r, h - .008)]
def flat_strip(w, t, e=.003): return [(w, -.008), (w, t - e), (w - e, t), (-w + e, t), (-w, t - e), (-w, -.008)]

def level_frames(s, ys, z):
    """Frames along the side s at height z, across = up."""
    out = []
    for y in ys:
        x = skin(s, y, z); d = (skin(s, y, z + .008) - skin(s, y, z - .008)) / .016; up = Vector((s * d, 0, 1)).normalized()
        e = .004; g = 0. if not TAIL_Y[1] + .02 < y < NOSE_Y[1] - .02 else (skin(s, y + e, z) - skin(s, y - e, z)) / (2 * e)
        o_ = Vector((s, -g, 0)).normalized(); out.append((Vector((s * x, y, z)), up, (o_ - up * o_.dot(up)).normalized()))
    return out

def tail_wrap(s, z, x_in):
    """Frames from the side round the tail's corner to |x| = x_in on the tail's face."""
    x0 = side_x(0, z); out = []
    for a in (12, 26, 40, 54, 66, 76, 84):
        t = math.radians(a); y = TAIL_Y[0] + (TAIL_Y[1] - TAIL_Y[0]) * math.sin(t); x = x0 - .040 * (1 - math.cos(t))
        n = Vector((s * math.cos(t) * .045, -math.sin(t) * .040, 0)).normalized(); out.append((Vector((s * x, y, z)), Vector((0, 0, 1)), n))
    out.append((Vector((s * (x0 - .045), TAIL_Y[1], z)), Vector((0, 0, 1)), Vector((0, -1, 0))))
    return out + [(Vector((s * x_in, TAIL_Y[1], z)), Vector((0, 0, 1)), Vector((0, -1, 0)))]

def seq(a, b, step=.08):
    n = max(1, math.ceil(abs(b - a) / step)); return [a + (b - a) * k / n for k in range(n + 1)]

GREYLINE = mat('CarPinstripe', 0x5E676E, .5)
LAMP_IN = .775                                     # the tail lamps' inner edge, |x|: the tailgate's shut line runs there
def mouldings(s):
    """One side's trim: [(what it is, frames, profile, material)] for the pinstripe moulding, the rub strip and its two beads."""
    zc, zs = sum(STRIPE) / 2, sum(STRIP) / 2; h = (STRIPE[1] - STRIPE[0]) / 2; w = (STRIP[1] - STRIP[0]) / 2
    lip = LIP_AT
    runs = [seq(AY[1] - lip(zs) + .004, GAP_Y + .010), seq(GAP_Y - .010, AY[-1] + lip(zs) - .004), seq(AY[-1] - lip(zs) + .004, TAIL_Y[0] + .001)]
    out = []
    for i, ys in enumerate(runs):
        tail = i == 2
        fr = lambda z: level_frames(s, ys, z) + (tail_wrap(s, z, LAMP_IN + .004) if tail else [])
        out += [ribbon('Strip', fr(zs), flat_strip(w - .007, .012), DARK), ribbon('StripBead', fr(STRIP[1] - .004), bead(.0072, 0, .006), CHROME), ribbon('StripBead', fr(STRIP[0] + .004), bead(.0072, 0, .006), CHROME)]
    for i, ys in enumerate((seq(NOSE_Y[1] - .012, GAP_Y + .010), seq(GAP_Y - .010, TAIL_Y[0] + .001))):
        fr = lambda z: level_frames(s, ys, z) + (tail_wrap(s, z, LAMP_IN + .004) if i else [])
        out += [ribbon('Stripe', fr(zc), flat_strip(h - .003, .005), GREYLINE), ribbon('StripeBead', fr(zc + h - .005), bead(.0062, 0, .003), CHROME), ribbon('StripeBead', fr(zc - h + .005), bead(.0045, 0, .003), CHROME)]
        out.append(ribbon('StripeMid', fr(zc + .003), bead(.0022, 0, .005), CHROME))
    # ahead of the front wheel there is no rub strip: a single bead closes the cream band
    out.append(ribbon('NoseBead', level_frames(s, seq(NOSE_Y[1] - .012, AY[1] + lip(STRIP[1])), STRIP[1]), bead(.0055, 0, .002), CHROME))
    return out

def LIP_AT(z):
    return next((a[0] + (b[0] - a[0]) * (a[1] - z) / (a[1] - b[1]) for a, b in zip(LIP, LIP[1:]) if b[1] <= z <= a[1]), LIP[-1][0])

def arch_lip(sx, sy, m):
    """The pressed lip round a wheel opening: flush with the wing at its outer line, swelling toward the wheel and rolled into the
    well, and the chrome moulding along its outer line."""
    A, B = outline(OPENING, sy), outline(LIP, sy); n = len(A); vs, fs = [], []
    T = [(-.05, -.120, 0), (-.05, -.010, 0), (-.03, .008, 0), (.03, .017, 0), (.08, .019, 0), (.18, .022, 0), (.34, .018, 0), (.55, .010, 0), (.78, .005, 0), (1., .0035, 0), (1.0, -.010, 0)]
    q = len(T)
    for (a, b) in zip(A, B):
        for (t, out, _) in T:
            y, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            z = max(z, SILL - .004); vs.append((sx * (skin(sx, y, z) + out), y, z))
    for i in range(n - 1):
        for k in range(q): fs.append((i * q + k, i * q + (k + 1) % q, (i + 1) * q + (k + 1) % q, (i + 1) * q + k))
    lip_ = mesh('ArchLip', vs, fs + [tuple(range(q)), tuple(range((n - 1) * q, n * q))], m)
    ends = (STRIP[1] if sy > 0 else STRIP[0], STRIP[0])              # (toward the nose, toward the tail)
    P = [p for p in B if p[1] >= (ends[0] if p[0] > AY[sy] else ends[1]) - .001]; fr = []
    for i, (y, z) in enumerate(P):
        a, b = P[max(0, i - 1)], P[min(len(P) - 1, i + 1)]; t = Vector((0, b[0] - a[0], b[1] - a[1])).normalized()
        o_ = Vector((sx, 0, 0)); fr.append((Vector((sx * skin(sx, y, z), y, z)), t.cross(o_).normalized(), o_))
    return lip_, ribbon('ArchBead', fr, bead(.0075, 0, .003), CHROME)

def well_cut(sx, sy):
    """The hollow a wheel stands in: the opening's own outline, only as deep as the tyre needs."""
    P = outline(OPENING, sy); return prism('Well', P, *sorted((sx * WELL, sx * 1.3)), UNDER)

def ring_loft(name, pts, prof, place, m):
    """A moulding round a closed 2D outline: prof is [(offset outward, height)], place(p2, height) -> 3D. Closed on itself."""
    rings = [[place(p, h) for p in offset_loop(pts, d)] for (d, h) in prof]; n = len(pts); q = len(prof)
    return mesh(name, [tuple(v) for r in rings for v in r],
                [(r * n + k, r * n + (k + 1) % n, (r + 1) % q * n + (k + 1) % n, (r + 1) % q * n + k) for r in range(q) for k in range(n)], m)

def roof_cap():
    """The roof panel: one pressed, crowned sheet with soft corners that oversails the pillars and windscreen a little."""
    z0 = TOP - .05; f, r, h = g_front(z0) + .014, g_rear(z0) - .010, g_side(z0) + .009
    cy, hy = (f + r) / 2, (f - r) / 2
    out = rounded([(-h, -hy), (h, -hy), (h, hy), (-h, hy)], .12, 9); vs = []
    prof = [(.030, -.046), (.004, -.046), (0, -.042), (0, -.036), (.003, -.024), (.010, -.009), (.021, .004), (.038, .015), (.062, .024), (.095, .031), (.14, .036), (.20, .040), (.30, .043), (.38, .044)]
    for (i, z) in prof: vs += [(x * (1 - i / h), cy + y * (1 - i / hy), TOP + z) for (x, y) in out]
    n = len(out); fs = [(a * n + k, a * n + (k + 1) % n, (a + 1) * n + (k + 1) % n, (a + 1) * n + k) for a in range(len(prof) - 1) for k in range(n)]
    return mesh('RoofCap', vs, fs + [tuple(range(len(vs) - n, len(vs)))], PAINT)

def bumper_bar(d):
    """A pressed satin bar across the truck, wrapped round its corners; d 1 front, -1 rear. Two rolls with a step between them."""
    y0, wrap, zc, k_ = (1.945, .215, .490, 1.) if d > 0 else (2.485, .085, .478, .84); R = .085; X = .955
    half = [(X, y0 - wrap)] + ([(X, y0 - R - .05)] if wrap > .15 else []) + [(X - R + R * math.cos(a), y0 - R + R * math.sin(a)) for a in (math.radians(k * 11.25) for k in range(9))]
    half += [(x, y0 + .016 * (1 - (x / .87) ** 2)) for x in (.8, .7, .6, .5, .4, .3, .2, .1, 0)]
    path = [Vector((-x, y)) for (x, y) in half] + [Vector(p) for p in half[-2::-1]]
    sec = [(-.045, -.112), (-.020, -.120), (.004, -.117), (.019, -.105), (.026, -.088), (.027, -.050), (.024, -.036), (.014, -.026), (.012, -.012), (.018, .000), (.030, .010), (.036, .024), (.036, .070), (.031, .090),
           (.018, .108), (-.002, .118), (-.020, .120), (-.045, .114)]
    vs, fs, n, q = [], [], len(path), len(sec)
    for i, p in enumerate(path):
        t = (path[min(n - 1, i + 1)] - path[max(0, i - 1)]).normalized(); nn = Vector((-t.y, t.x)); e = i in (0, n - 1)
        for (o, z) in sec: c = p + nn * (o * (.6 if e else 1)); vs.append((c.x, d * c.y, zc + z * k_ * (.95 if e else 1)))
    for i in range(n - 1):
        for k in range(q): fs.append((i * q + k, i * q + (k + 1) % q, (i + 1) * q + (k + 1) % q, (i + 1) * q + k))
    return mesh('Bumper', vs, fs + [tuple(range(q)), tuple(range((n - 1) * q, n * q))], SATIN)

def prism_xz(name, pts, y0, y1, m):
    n = len(pts)
    return mesh(name, [(x, y0, z) for (x, z) in pts] + [(x, y1, z) for (x, z) in pts],
                [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m)
def rect(x0, x1, z0, z1, r=.012, steps=4): return rounded([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], r, steps)
