# The pickup's bed: an open box behind the cab with a ribbed floor and pressed walls, humps over the rear wheels, and a
# tailgate that drops. exec'd by build_car.py inside its globals after the doors are out (body, skin, parts, boolean...).
# Front is +Y.
#
#   Gate          the tailgate's hinge along its foot; opens with +X rotation (Godot rotation.x > 0), a quarter turn.
#   TrunkSlot0..3 on the floor, where the game lays what you put in (long things lie across the bed, +X); CargoSlot: crates.
BEDX, BEDZ = .79, .690                 # the bed's inner half width and its floor
BED_F, BED_R = GAP_Y - .050, -2.362    # its front wall's face, and the tailgate's inner face
GATE_X, GATE_Z0 = LAMP_IN - .008, .655 # the tailgate's half width and its foot, just over the rub strip
gate_src = dup(body, 'GatePanel')
c = box('CabGap', (3, .012, 2), (0, GAP_Y, SILL + 1), UNDER); boolean(body, c); kill(c)                      # the cab and the bed stand apart
c = box('BedCut', (2 * BEDX, BED_F - BED_R + .05, 1), (0, (BED_F + BED_R - .05) / 2, BEDZ + .5), PAINT); boolean(body, c); kill(c)
c = box('GateCut', (2 * GATE_X + .012, 1, 1), (0, BED_R + .004 - .5, GATE_Z0 + .5), PAINT); boolean(body, c); kill(c)
c = box('GateKeep', (2 * GATE_X, 1, 1), (0, BED_R - .5, GATE_Z0 + .007 + .5), PAINT); boolean(gate_src, c, 'INTERSECT'); kill(c)

def ribbed(x0, x1, y0, y1, z, n, h, m):
    """The floor: a pressed sheet with n flat ribs running along the bed."""
    p = (x1 - x0) / n; xs = []
    for k in range(n):
        a = x0 + k * p; xs += [(a, 0), (a + p * .20, 0), (a + p * .28, h * .75), (a + p * .33, h), (a + p * .67, h), (a + p * .72, h * .75), (a + p * .80, 0)]
    xs.append((x1, 0)); q = len(xs); vs = [(x, y, z + dz) for y in (y0, y1) for (x, dz) in xs] + [(x, y, z - .01) for y in (y0, y1) for (x, _) in xs]
    fs = [(i, i + 1, q + i + 1, q + i) for i in range(q - 1)] + [(2 * q + i, 3 * q + i, 3 * q + i + 1, 2 * q + i + 1) for i in range(q - 1)]
    for a, b in ((0, 2 * q), (q, 3 * q)): fs += [(a + i, b + i, b + i + 1, a + i + 1) for i in range(q - 1)]
    fs += [(0, q, 3 * q, 2 * q), (q - 1, 3 * q - 1, 4 * q - 1, 2 * q - 1)]
    return mesh('BedFloor', vs, fs, m)
floor_ = ribbed(-BEDX, BEDX, BED_F + .002, BED_R - .002, BEDZ + .002, 12, .015, PAINT); parts.append(floor_)
for sx in (-1, 1): c = box('HumpHole', (.4, .80, .2), (sx * (.606 + .2), AY[-1], BEDZ), PAINT); boolean(floor_, c); kill(c)   # the wheels rise through here, under the humps

def pressing(c, n, w, h, t, m=None):
    """A soft-edged raised panel w wide and h high on a wall at c, facing n (one of the axes)."""
    n = Vector(n); up = Vector((0, 0, 1)); side = up.cross(n); rings = []
    for d, o_ in ((0, -.004), (0, .001), (-.004, t * .7), (-.010, t)):
        rings.append([Vector(c) + side * p.x + up * p.y + n * o_ for p in offset_loop(rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .022, 4), d)])
    k = len(rings[0]); vs = [tuple(v) for r in rings for v in r]
    fs = [(a * k + i, a * k + (i + 1) % k, (a + 1) * k + (i + 1) % k, (a + 1) * k + i) for a in range(3) for i in range(k)]
    return mesh('Pressing', vs, fs + [tuple(range(k)), tuple(range(3 * k, 4 * k))], m or PAINT)
WALL_Z = (BEDZ + .055, 1.135)
for sx in (-1, 1):
    n = 11; p = (BED_F - BED_R - .06) / n
    for k in range(n):
        y = BED_F - .03 - p * (k + .5); d = abs(y - AY[-1]); lo = WALL_Z[0]
        if d < .50: lo = max(lo, .475 + math.sqrt(max(0., .49 ** 2 - max(0., d - p * .3) ** 2)) + .01)       # over the hump they are short
        parts.append(pressing((sx * BEDX, y, (lo + WALL_Z[1]) / 2), (-sx, 0, 0), p * .60, WALL_Z[1] - lo, .009))
    parts.append(box('BedLip', (.022, BED_F - BED_R - .004, .030), (sx * (BEDX - .006), (BED_F + BED_R) / 2, 1.186), PAINT, bevel=.006))
n = 10; p = (2 * BEDX - .06) / n
for k in range(n): parts.append(pressing((-BEDX + .03 + p * (k + .5), BED_F, sum(WALL_Z) / 2), (0, -1, 0), p * .60, WALL_Z[1] - WALL_Z[0], .009))
parts.append(box('BedLip', (2 * BEDX - .02, .022, .030), (0, BED_F + .006, 1.186), PAINT, bevel=.006))

def hump(sx):
    """The wheel hump: a pressed half drum with a soft shoulder, open below so the wheel can rise into it."""
    R, zc, a0 = .455, .475, math.radians(23); A = [a0 + (math.pi - 2 * a0) * k / 28 for k in range(29)]; y = AY[-1]
    arc = lambda x, r: [(sx * x, y + math.cos(a) * r, zc + math.sin(a) * r) for a in A]
    skin_ = [(.80, R), (.655, R), (.632, R - .004), (.615, R - .014), (.604, R - .030), (.600, R - .052)]; loops = [arc(x, r) for x, r in skin_]; k = len(A)
    out = mesh('Hump', [p for l in loops for p in l] + [tuple(Vector(p) + Vector((sx * .012, 0, -.012))) for p in loops[-1]],
               [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(len(loops) - 1) for j in range(k - 1)] + [tuple((len(loops) - 1) * k + j for j in range(k))], PAINT)
    ins = [arc(x + .010, r - .012) for x, r in skin_]
    inn = mesh('HumpUnder', [p for l in ins for p in l], [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(len(ins) - 1) for j in range(k - 1)] + [tuple((len(ins) - 1) * k + j for j in range(k))], UNDER)
    hub = Vector((sx * .72, y, zc))
    for o, sg in ((out, 1), (inn, -1)):                               # open sheets: turn each to its own side
        bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
        bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(f.calc_center_median() - hub) * sg < 0])
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(o.data); bm.free()
    return [out, inn]
for sx in (-1, 1): parts += hump(sx)
for (x, y) in ((-.62, -1.02), (.62, -1.02), (-.62, -2.27), (.62, -2.27)):   # tie-down rings in the corners
    parts.append(lathe('TieBase', (x, y, BEDZ + .010), (0, 0, 1), [(0, 0), (0, .030), (.005, .028), (.007, .012), (.007, 0)], SATIN, seg=20))
    parts.append(torus('TieRing', .019, .0035, (x, y, BEDZ + .026), SATIN, rot=(math.pi / 2, 0, .6 * (1 if x * y > 0 else -1)), seg=20, ring=6))

# the tailgate: the body's own tail between the lamps, a pressed inner panel, and a satin paddle handle in its recess
HDL = (0, .885)                        # the handle's middle (x, z)
c = prism_xz('HandleCut', rect(HDL[0] - .085, HDL[0] + .085, HDL[1] - .031, HDL[1] + .031, .012), TAIL_Y[1] - .1, TAIL_Y[1] + .026, DARK); boolean(gate_src, c); kill(c)
gp = [gate_src]
gp.append(ring_loft('HandleRim', rect(HDL[0] - .085, HDL[0] + .085, HDL[1] - .031, HDL[1] + .031, .012), [(-.003, -.006), (-.002, .005), (.003, .009), (.013, .009), (.018, .005), (.019, -.004)], lambda p, h: (p.x, TAIL_Y[1] - h, p.y), SATIN))
gp.append(box('HandlePaddle', (.150, .012, .034), (HDL[0], TAIL_Y[1] + .010, HDL[1] + .009), SATIN, rot=(math.radians(-14), 0, 0), bevel=.004))
n = 9; p = (2 * GATE_X - .08) / n
for k in range(n): gp.append(pressing((-GATE_X + .04 + p * (k + .5), BED_R, (GATE_Z0 + .05 + 1.15) / 2), (0, 1, 0), p * .60, 1.10 - GATE_Z0, .008))
tf = lambda z, a, b: [(Vector((x, TAIL_Y[1], z)), Vector((0, 0, 1)), Vector((0, -1, 0))) for x in seq(a, b, .1)]
zc = sum(STRIPE) / 2; h = (STRIPE[1] - STRIPE[0]) / 2; e = GATE_X - .002
gp += [ribbon('Stripe', tf(zc, -e, e), flat_strip(h - .003, .005), GREYLINE), ribbon('StripeBead', tf(zc + h - .005, -e, e), bead(.0062, 0, .003), CHROME),
       ribbon('StripeBead', tf(zc - h + .005, -e, e), bead(.0045, 0, .003), CHROME), ribbon('StripeMid', tf(zc + .003, -e, e), bead(.0022, 0, .005), CHROME)]
# the rub strip crosses the fixed sill under it
zs = sum(STRIP) / 2; w = (STRIP[1] - STRIP[0]) / 2; e = LAMP_IN + .004
parts += [ribbon('Strip', tf(zs, -e, e), flat_strip(w - .007, .012), DARK), ribbon('StripBead', tf(STRIP[1] - .004, -e, e), bead(.0072, 0, .006), CHROME), ribbon('StripBead', tf(STRIP[0] + .004, -e, e), bead(.0072, 0, .006), CHROME)]
gate = empty('Gate', (0, BED_R - .030, GATE_Z0 + .014), root)
GM = join('GateMesh', gp); smooth_by_angle(GM, 35); parent_keep(GM, gate)
for sx in (-1, 1): parts.append(turned('GatePin', (sx * (GATE_X - .01), BED_R - .030, GATE_Z0 + .014), (sx * (GATE_X + .03), BED_R - .030, GATE_Z0 + .014), [(0, .010), (1, .010)], IRON, seg=12))

# where the game puts things: long ones across the floor behind the cab, supply crates between the humps
for i, (x, y) in enumerate(((0, -.98), (0, -1.22), (0, -2.00), (0, -2.24))): empty('TrunkSlot%d' % i, (x, y, BEDZ + .016), root)
empty('CargoSlot', (0, -1.62, BEDZ + .014), root)
