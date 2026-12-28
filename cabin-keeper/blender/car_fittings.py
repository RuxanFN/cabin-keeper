# What is bolted to the pickup's body: the nose's satin surround with its egg-crate grille and square lamps, the bumpers and
# their guards, the tail lamps, the tow mirrors, door handles, bed rails, fuel flaps and side markers. exec'd by build_car.py
# inside its globals after the cabin (soft, plate, tube, flow come from there). Front is +Y.
NOSE, TAIL_F = NOSE_Y[1], TAIL_Y[1]
FACE_Y = NOSE + .030                   # the surround's face
SUR = (-.905, .905, .655, 1.088)
GRL = (-.545, .545, .692, 1.052)
LAMP = (.592, .872, .812, 1.052)       # one headlight's window (x0, x1, z0, z1), and the indicator's under it
IND = (.592, .872, .692, .780)
LX, LZ = (LAMP[0] + LAMP[1]) / 2, (LAMP[2] + LAMP[3]) / 2          # the headlights' middles
LHW, LHH = .092, .092                  # half a headlight's lens
TX, TZ = (LAMP_IN + .945) / 2 - .004, (.742, .962)                 # the tail lamps

# ---------------------------------------------------------------- the nose
c = prism_xz('NosePocket', rect(SUR[0] + .025, SUR[1] - .025, SUR[2] + .02, SUR[3] - .02, .02), NOSE - .085, NOSE + .1, UNDER); boolean(body, c); kill(c)
sur = prism_xz('Surround', rect(*SUR, .028, 6), NOSE - .024, FACE_Y, SATIN)
bevel(sur, .010, seg=3, angle=50)
holes = [GRL] + [w_ if s > 0 else (-w_[1], -w_[0], w_[2], w_[3]) for s in (-1, 1) for w_ in (LAMP, IND)]
for hole in holes:
    c = prism_xz('Hole', rect(*hole, .014), NOSE - .2, NOSE + .2, SATIN); boolean(sur, c); kill(c)
    parts.append(ring_loft('HoleLip', rect(*hole, .014), [(.002, -.012), (.001, .001), (.005, .005), (.010, .004), (.012, -.002)], lambda p, h: (p.x, FACE_Y + h, p.y), SATIN))   # a rolled edge
parts.append(sur)
for sx in (-1, 1):   # the lamps' dark pockets: a sloped frame from each window back to the lens
    for w_, (hw, hh), back in ((LAMP, (LHW + .006, LHH + .006), .052), (IND, (.122, .036), .034)):
        x0, x1 = sorted((sx * w_[0], sx * w_[1])); cx_, cz_ = (x0 + x1) / 2, (w_[2] + w_[3]) / 2
        A = rect(x0 - .002, x1 + .002, w_[2] - .002, w_[3] + .002, .014); B = rect(cx_ - hw, cx_ + hw, cz_ - hh, cz_ + hh, .014); k = len(A)
        parts.append(mesh('LampPocket', [(x, FACE_Y - .008, z) for x, z in A] + [(x, FACE_Y - back, z) for x, z in B] + [(x, FACE_Y - back - .03, z) for x, z in B] + [(x, FACE_Y - back - .03, z) for x, z in A],
                          [(r * k + i, r * k + (i + 1) % k, (r + 1) % 4 * k + (i + 1) % k, (r + 1) % 4 * k + i) for r in range(4) for i in range(k)], RECESS))

def lens(name, c, hw, hh, t, m, flutes=0, d=1, r=.012, crown=.010):
    """A square lens standing t proud of c, softly domed, its edges rolled, with n upright flutes; d which way it faces."""
    n = 40 if flutes else 14; q = 10; vs, fs = [], []
    xs = [-1 + 2 * i / n for i in range(n + 1)]; zs = [-1 + 2 * j / q for j in range(q + 1)]
    for u in xs:
        for v in zs:
            e = min((1 - abs(u)) * hw, (1 - abs(v)) * hh) / .012; edge = math.sqrt(max(0., 1 - (1 - min(1., e)) ** 2))
            f = .0030 * math.cos(u * math.pi * flutes) * min(1., e) if flutes else 0.
            cu = max(0., abs(u) * hw - (hw - r)); cv = max(0., abs(v) * hh - (hh - r)); L = math.hypot(cu, cv); k = r / L if L > r else 1.
            x = math.copysign(min(abs(u) * hw, hw - r + cu * k), u) if u else 0.; z = math.copysign(min(abs(v) * hh, hh - r + cv * k), v) if v else 0.
            vs.append((c[0] + x, c[1] + d * (t * edge + crown * (1 - u * u) * (1 - v * v) + f), c[2] + z))
    a = lambda i, j: i * (q + 1) + j
    fs = [(a(i, j), a(i + 1, j), a(i + 1, j + 1), a(i, j + 1)) for i in range(n) for j in range(q)]
    rim = [a(i, 0) for i in range(n + 1)] + [a(n, j) for j in range(1, q + 1)] + [a(i, q) for i in range(n - 1, -1, -1)] + [a(0, j) for j in range(q - 1, 0, -1)]
    b = len(vs); vs += [(vs[i][0], c[1] - d * .012, vs[i][2]) for i in rim]; R_ = len(rim)
    fs += [(rim[i], rim[(i + 1) % R_], b + (i + 1) % R_, b + i) for i in range(R_)] + [tuple(range(b, b + R_))]
    return mesh(name, vs, fs, m)
HEAD_Y = FACE_Y - .048                 # where a headlight's lens sits
for sx, S in ((-1, 'L'), (1, 'R')):
    lx = sx * LX
    lens_ = lens('HeadLens' + S, (lx, HEAD_Y, LZ), LHW, LHH, .020, HEAD, flutes=11); smooth_by_angle(lens_, 50); parent_keep(lens_, root)   # its own mesh: a smashed lamp hides it
    parts.append(ring_loft('LampRing', rect(lx - LHW, lx + LHW, LZ - LHH, LZ + LHH, .014), [(-.004, .002), (-.003, .014), (.001, .018), (.007, .018), (.010, .012), (.010, -.006)], lambda p, h: (p.x, HEAD_Y + h, p.y), CHROME))
    parts.append(prism_xz('LampPod', rect(lx - LHW - .02, lx + LHW + .02, LZ - LHH - .02, LZ + LHH + .02, .012), HEAD_Y - .030, HEAD_Y - .012, RECESS))
    empty('Head' + S, (lx, HEAD_Y + .05, LZ), root)
    iz = (IND[2] + IND[3]) / 2
    parts.append(lens('Indicator', (lx, FACE_Y - .030, iz), .120, .034, .014, AMBER_LR[sx], flutes=0, crown=.004))
    for k in range(1, 6): parts.append(box('IndicatorRib', (.0018, .003, .060), (lx - .120 + .04 * k, FACE_Y - .0115, iz), AMBER_LR[sx]))

# the grille: egg-crate, four across and five down, the level bars proud of the upright ones
GRILLE, UPRIGHTS, LEVELS = [], [], []   # its own mesh: a crash swaps in the broken ones (dent zones)
GY, GD = FACE_Y - .008, .058           # the bars' front edges, and how deep they go
gw, gh = GRL[1] - GRL[0], GRL[3] - GRL[2]
parts.append(prism_xz('GrilleBack', rect(GRL[0] - .02, GRL[1] + .02, GRL[2] - .02, GRL[3] + .02, .01), NOSE - .080, NOSE - .070, UNDER))
def blade(name, a, b, w, d, m):
    """A flat bar from a to b, w across and d deep, its front edge eased."""
    a, b = Vector(a), Vector(b); X = (b - a).normalized(); Y = Vector((0, 1, 0)); Z = X.cross(Y).normalized()
    sec = [(-w / 2 * .7, -d), (w / 2 * .7, -d), (w / 2, -.006), (w / 2 - .003, 0), (-w / 2 + .003, 0), (-w / 2, -.006)]
    vs = [tuple(p + Z * u + Y * v) for p in (a, b) for (u, v) in sec]; k = len(sec)
    return mesh(name, vs, [tuple(range(k)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)], m)
for k in range(1, 4):
    x = GRL[0] + gw * k / 4; UPRIGHTS.append(x); GRILLE.append(blade('Upright', (x, GY - .006, GRL[2]), (x, GY - .006, GRL[3]), .020, GD, SATIN))
for k in range(1, 5):
    z = GRL[2] + gh * k / 5; LEVELS.append(z); GRILLE.append(blade('Level', (GRL[0], GY, z), (GRL[1], GY, z), .021, GD, SATIN))
gz = (GRL[2] + GRL[3]) / 2

# ---------------------------------------------------------------- bumpers, guards and plates
FB, RB = (1.945, .490), (-2.485, .478)  # each bar's face at its ends (y), and its middle's height
def guard(name, x, y, d, z0, z1):
    """An upright guard: a satin block with a rounded crown leaning back a little, faced with rubber."""
    zm, h_ = (z0 + z1) / 2, z1 - z0
    def shape(p):
        v = (p.z + h_ / 2) / h_; q = p.copy(); q.x *= 1 - .16 * ease((v - .72) / .28); q.y -= d * (.030 * ease((v - .66) / .34) + .010 * ease((.16 - v) / .16)); return q
    a = soft(name, (.078, .075, h_), (x, y, zm), SATIN, r=.017, res=.03, fn=shape, arc=4)
    b = soft(name + 'Pad', (.036, .020, h_ - .055), (x, y + d * .036, zm), DARK, r=.009, res=.03, arc=3,
             fn=lambda p: Vector((p.x, p.y - d * (.030 * ease(((p.z + h_ / 2) / h_ - .66) / .34) + .010 * ease((.16 - (p.z + h_ / 2) / h_) / .16)), p.z)))
    return [a, b]
for d, (y, z) in ((1, FB), (-1, RB)):
    parts.append(bumper_bar(d))
    for sx in (-1, 1):
        parts += guard('Overrider', sx * (.335 if d > 0 else .43), y + d * .052, d, *((.350, .712) if d > 0 else (.366, .612)))
        parts.append(box('BumperBracket', (.07, .14, .07), (sx * .50, y - d * .09, z - .01), DARK))
PLF, PLR = (FB[0] + .0535, .478), (RB[0] - .0530, .470)             # the number plates' faces (y, z)
parts.append(plate('PlateF', (.38, .010, .110), (0, PLF[0] - .005, PLF[1]), PLATE, r=.012, rot=(0, 0, math.pi), bev=.002))
parts.append(plate('PlateR', (.38, .010, .110), (0, PLR[0] + .005, PLR[1]), PLATE, r=.012, bev=.002))
parts.append(box('PlateBracketF', (.30, .030, .070), (0, PLF[0] - .020, PLF[1]), DARK))
parts.append(box('PlateBracketR', (.30, .030, .070), (0, PLR[0] + .020, PLR[1]), DARK))
empty('PlateTextF', (0, PLF[0] + .001, PLF[1]), root)   # the game writes the car's name on the plates here
empty('PlateTextR', (0, PLR[0] - .001, PLR[1]), root)

# ---------------------------------------------------------------- tail lamps: tall lenses let into the corners
def corner_block(name, sx, z0, z1, out, m, xin=LAMP_IN, yf=TAIL_Y[0] + .012, r=.030, e=.004):
    """A block that wraps the tail's corner, `out` proud of it: from x = xin on the tail round to y = yf on the side."""
    X, Y = side_x(0, (z0 + z1) / 2) + out, TAIL_F - out
    P = [(xin, Y + .03), (xin, Y)] + [(X - r + r * math.sin(a), Y + r - r * math.cos(a)) for a in (math.radians(k * 15) for k in range(7))] + [(X, yf), (X - .03, yf)]
    inner = offset_loop(P, -e); vs = []; n = len(P)
    for (pts, z) in ((inner, z0), (P, z0 + e), (P, z1 - e), (inner, z1)): vs += [(sx * x, y, z) for x, y in pts]
    return mesh(name, vs, [tuple(range(n)), tuple(range(3 * n, 4 * n))] + [(a * n + i, a * n + (i + 1) % n, (a + 1) * n + (i + 1) % n, (a + 1) * n + i) for a in range(3) for i in range(n)], m)
CLEAR = mat('TailClear', 0xE7C9BE, .25)
h_ = TZ[1] - TZ[0]
for sx, S in ((-1, 'L'), (1, 'R')):
    parts.append(corner_block('TailBezel', sx, TZ[0] - .008, TZ[1] + .008, .004, DARK, xin=LAMP_IN + .001, yf=TAIL_Y[0] + .018))
    zz = [TZ[0], TZ[0] + h_ * .22, TZ[0] + h_ * .34, TZ[0] + h_ * .67, TZ[1]]
    for k, (nm, m) in enumerate((('TailReverse', CLEAR), ('TailInd', AMBER_LR[sx]), ('TailLens', TAIL), ('TailLens', TAIL))):
        parts.append(corner_block(nm, sx, zz[k] + .0012, zz[k + 1] - .0012, .016, m, xin=LAMP_IN + .008))
    empty('Tail' + S, (sx * TX, TAIL_F - .05, (zz[2] + zz[4]) / 2), root)

# ---------------------------------------------------------------- along the sides
for sx, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    s = sx; hp = []
    # a pull handle: two feet and a flat satin bar, its thumb button, and the lock under it in the cream
    y0, y1, z = -.585, -.425, 1.112; X = skin(s, (y0 + y1) / 2, z)
    hp.append(soft('HandleBar', (.016, y1 - y0, .022), (s * (X + .034), (y0 + y1) / 2, z), SATIN, r=.0075, res=.05, arc=3))
    for y in (y0 + .012, y1 - .012): hp.append(soft('HandleFoot', (.042, .030, .026), (s * (X + .016), y, z), SATIN, r=.008, res=.05, arc=3))
    hp.append(lathe('HandleButton', (s * (X + .040), y0 + .012, z), (s, 0, 0), [(0, 0), (0, .0085), (.005, .008), (.007, 0)], CHROME, seg=16))
    XL = skin(s, -.565, .935); hp.append(lathe('DoorLock', (s * XL, -.565, .935), (s, 0, 0), [(-.004, 0), (-.004, .0155), (.003, .015), (.006, .012), (.006, .009), (.004, .008), (.004, 0)], CHROME, seg=20))
    # the tow mirror: a big satin box on a bent tube, one foot at the belt and one below the moulding
    MC = Vector((s * 1.095, .020, 1.270)); HX, HY, HZ_ = .200, .145, .155
    hp.append(soft('MirrorHead', (HX, HY, HZ_), MC, SATIN, r=.034, res=.03, arc=5, fn=lambda p: Vector((p.x * (1 - .10 * ease(p.y / HY + .5)), p.y, p.z * (1 - .16 * ease(p.y / HY + .5))))))
    hp.append(plate('MirrorGlass', (HX - .030, .006, HZ_ - .030), MC + Vector((0, -HY / 2 - .001, 0)), MIRROR, r=.020, bev=.0015))
    f1, f2 = Vector((s * skin(s, .100, 1.168), .100, 1.168)), Vector((s * skin(s, .100, .948), .100, .948))
    under = MC + Vector((0, 0, -HZ_ / 2 - .004))
    hp.append(tube('MirrorArm', flow([f1 + Vector((s * .012, 0, 0)), f1 + Vector((s * .05, -.004, .004)), Vector((s * 1.02, .045, 1.176)), Vector((s * 1.120, -.005, 1.178)), Vector((s * 1.150, -.018, 1.158)), Vector((s * 1.120, .002, 1.105)), f2 + Vector((s * .055, 0, .022)), f2 + Vector((s * .012, 0, 0))], 8), .0105, SATIN, seg=12))
    hp.append(tube('MirrorPost', [Vector((s * 1.095, .012, 1.176)), under + Vector((0, 0, .02))], .012, SATIN, seg=12))
    for f in (f1, f2): hp += [soft('MirrorFoot', (.018, .085, .032), f + Vector((s * .004, 0, 0)), SATIN, r=.008, res=.05, arc=3)] + [lathe('MirrorBolt', f + Vector((s * .012, dy, 0)), (s, 0, 0), [(0, 0), (0, .006), (.003, .005), (.004, 0)], CHROME, seg=8) for dy in (-.031, .031)]
    hd = join('Handle', hp); smooth_by_angle(hd, 40); parent_keep(hd, doors[nm])
    # an amber marker on the wing over the moulding
    ymk, zmk = 1.655, 1.058; X = skin(s, ymk, zmk)
    parts.append(soft('MarkerRim', (.012, .216, .046), (s * (X + .001), ymk, zmk), CHROME, r=.0055, res=.06, arc=2, rot=(0, s * math.radians(-14), 0)))
    parts.append(soft('Marker', (.016, .200, .032), (s * (X + .004), ymk, zmk), AMBER, r=.0065, res=.05, arc=3, rot=(0, s * math.radians(-14), 0)))
    # the fuel flap ahead of the rear wheel: a soft square shut line and a finger dip
    yf, zf = -1.050, .815; sq = rounded([(yf - .066, zf - .072), (yf + .066, zf - .072), (yf + .066, zf + .072), (yf - .066, zf + .072)], .026, 6)
    parts.append(ring_loft('FuelSeam', sq, [(-.0022, -.004), (-.0022, .0012), (.0022, .0012), (.0022, -.004)], lambda p, h, s=s: (s * (skin(s, p.x, p.y) + h), p.x, p.y), SEAMC))
    # a tube rail along the top of the bed side
    xr, zr = .838, BELT; P = [Vector((s * xr, y, z)) for (y, z) in ((-1.215, zr), (-1.232, zr + .038), (-1.275, zr + .078), (-1.335, zr + .092), (-1.60, zr + .092), (-1.95, zr + .092), (-2.215, zr + .092), (-2.275, zr + .078), (-2.318, zr + .038), (-2.335, zr))]
    parts.append(tube('BedRail', flow(P, 6), .0185, SATIN, seg=16))
    for y in (-1.213, -2.337): parts.append(soft('BedRailFoot', (.062, .092, .014), (s * xr, y, zr + .004), SATIN, r=.0065, res=.06, arc=3))
