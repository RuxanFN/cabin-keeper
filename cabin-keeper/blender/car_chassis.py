# What is under the keeper's car: a ladder frame, the engine's sump, gearbox, transfer case, propshafts, live axles with
# their differentials, brakes, steering, leaf springs, coil-over dampers, exhaust and fuel tank. exec'd by build_car.py
# inside its globals after car_cabin.py (body, root, UNDER, INT, pipe, loft, hang, mats, WY, WZ...). Front is +Y.
#
# Node contract (car_chassis.gd moves them all from where the wheels really are):
#   AxleF / AxleR         pivots at (0, +-WY, HZ), the middle of each axle; rise and roll with their two wheels.
#   KnuckleFL / KnuckleFR on AxleF: turn with the steering (local Z, Godot Y). TieRod, on AxleF: slides with them.
#   SpringFL..SpringBR    leaf packs fixed to the frame; shape key 'flex' is the axle FLEX higher at the spring (x SPF, SPR).
#   Link parts are built standing along local +Z (Godot +Y) from their pivot; the game points them at their other end:
#   ShockXX (upper tube, on the frame), ShockXXLow (lower tube, on the axle), ShockXXCoil (coil and rod, on the axle,
#   stretched), ShaftF / ShaftR (at the transfer case, stretched and spun). ShockXXEnd / ShaftXEnd: the ends on the axles.
FLEX = .10
SPF, SPR, RAILX = .405, .512, .440   # the front and rear leaf springs' and the frame rails' |x| (the front ones clear the tyres on full lock)
SHX = .668                        # the coil-overs' |x|: they stand in the wheel wells, between the inner wall and the tyre
KING = .73                        # the kingpins' |x|: the front wheels turn about these
FCUT, RCUT = .530, .565           # how high the hollows over the front and rear axles go
E_COIL, E_SHOCK, E_FRAME = mat('CarCoil', 0xC23A2C, .4), mat('CarShock', 0x3F4349, .4), mat('CarFrame', 0x34353A, .6)
E_LEAF, E_PIPE, E_ROD = mat('CarLeaf', 0x55585E, .5), mat('CarPipe', 0x8E8A84, .45), mat('CarRodChrome', 0xC9CCD0, .2)
for m_, v_ in ((E_LEAF, .5), (E_PIPE, .6), (E_FRAME, .2), (E_ROD, .8)): m_.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = v_

# ---------------------------------------------------------------- hollows in the body's underside
def belly(x, y0, y1, z):
    c = box('Belly', (2 * x, y1 - y0, z), (0, (y0 + y1) / 2, z / 2), None); boolean(body, c); kill(c)
belly(.60, -2.2, .60, .395)                                 # under the floor, open at the tail
belly(.60, .57, 1.665, FCUT); belly(.60, 1.60, 2.2, .455)   # under the engine, open below the nose
belly(.60, -1.37, -1.02, RCUT)                              # over the rear axle, up under the rear bench
belly(.10, -.40, .545, .475)                                # the gearbox tunnel, inside the cabin's own
for sy in (1, -1): belly(.72, sy * WY - .10, sy * WY + .10, .505)   # the axle tubes' way out to the wheels
hump = box('RearHump', (1.232, .40, .166), (0, -1.195, .503), UNDER); parts.append(hump)   # the cabin side of the rear hollow, inside the bench
tcap = box('TunnelCap', (.206, .952, .062), (0, .072, .449), UNDER); parts.append(tcap)       # and of the gearbox tunnel, under its carpet
for x, y0, y1 in ((.098, -.40, .54), (.595, -1.365, -1.025)):   # the carpets' and mats' undersides hang in both hollows: black sheets under them
    parts.append(box('FloorUnder', (2 * x, y1 - y0, .002), (0, (y0 + y1) / 2, .418), UNDER))
def belly_paint():
    def hollow(c, n):
        if abs(c.x) > WELL - .005 and abs(n.x) < .7 and abs(math.hypot(abs(c.y) - WY, c.z - WZ) - ARCH) < .006 or abs(abs(c.x) - WELL) < .004 and math.hypot(abs(c.y) - WY, c.z - WZ) < ARCH: return True   # the wheel wells
        if abs(c.x) > .725 or n.z > .5: return False
        if n.y > .5 and c.y > 1.8 or n.y < -.5 and c.y < -1.8: return False      # the nose's and the tail's own faces
        top = FCUT if c.y > .565 else RCUT if -1.375 < c.y < -1.015 and abs(c.x) < .605 else .476 if abs(c.x) < .101 and c.y > -.405 else .396
        return c.z < top + .002
    paint(body, [(UNDER, hollow)])

ch = []                                    # everything that never moves, joined as Chassis
def put(o): ch.append(o); return o
def rail(sx, pts, w, h):
    """A box-section frame rail along (y, z) points."""
    vs, fs = [], []; x = sx * RAILX
    for (y, z) in pts: vs += [(x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2)]
    for i in range(len(pts) - 1):
        for k in range(4): fs.append((i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k))
    n = len(vs); return bevel(mesh('FrameRail', vs, fs + [(0, 1, 2, 3), (n - 4, n - 3, n - 2, n - 1)], E_FRAME), .005, seg=2, angle=50)
RAIL = [(1.80, .415), (1.62, .415), (1.45, .485), (.98, .492), (.76, .40), (.58, .357), (-.86, .357), (-1.03, .505), (-1.10, .528), (-1.30, .528), (-1.37, .505), (-1.52, .357), (-1.76, .357)]
for sx in (-1, 1): put(rail(sx, RAIL, .045, .062))
for y, z in ((1.70, .415), (.60, .365), (-.62, .357), (-1.74, .357)): put(box('CrossMember', (2 * RAILX, .055, .045), (0, y, z), E_FRAME, bevel=.008))
put(box('CaseMount', (2 * RAILX, .06, .02), (0, -.02, .262), E_FRAME, bevel=.006))       # the transfer case's cradle, dropped below it
for sx in (-1, 1):
    put(box('CaseHanger', (.02, .06, .10), (sx * (RAILX - .03), -.02, .305), E_FRAME, bevel=.004))
    for y in (.42, .1, -.3, -.7): put(box('BodyMount', (.05, .04, .012), (sx * RAILX, y, .391), DARK))

# ---------------------------------------------------------------- engine and gearbox
SUMPX = .02
def tray(x0, x1, y0, y1, r=.03): return rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], r, 4)
put(loft('Sump', [[(SUMPX + x * k, .885 + (y - .885) * k, z) for (x, y) in tray(-.125, .125, .74, 1.03)] for (z, k) in ((.560, 1.06), (.545, 1.06), (.544, 1), (.40, .93), (.378, .84))], E_ALU))
for k in range(6): put(box('SumpFin', (.19, .006, .012), (SUMPX, .79 + k * .037, .374), E_ALU))
put(lathe('SumpPlug', (SUMPX + .05, .86, .38), (0, 0, -1), [(0, 0), (0, .014), (.012, .014), (.013, .009), (.022, .009), (.023, 0)], E_BRASS, seg=6))
put(loft('SumpFront', [[(SUMPX + x, y, z) for (x, y) in tray(-.12, .12, 1.02, 1.34)] for z in (.56, .512)], E_ALU))
put(turned('OilFilter', (.155, .92, .46), (.235, .92, .435), [(0, .034), (.08, .038), (.9, .038), (1, .030)], E_RED, seg=20))
put(turned('Bell', (0, .735, .430), (0, .55, .420), [(0, .096), (.12, .096), (.16, .090), (.8, .068), (1, .066)], E_ALU, seg=28))
for k in range(8):
    a = k / 8 * math.tau; put(lathe('BellBolt', (math.cos(a) * .088, .728, .430 + math.sin(a) * .088), (0, -1, 0), [(0, 0), (0, .007), (.012, .007), (.013, 0)], IRON, seg=6))
put(loft('Gearbox', [[(x * k, y, .395 + z * k) for (x, z) in rounded([(-.075, -.085), (.075, -.085), (.085, .05), (.05, .072), (-.05, .072), (-.085, .05)], .02, 3)] for (y, k) in ((.56, .92), (.54, 1), (.36, 1), (.34, .88), (.13, .80), (.11, .9), (.095, .9))], E_ALU))
for y in (.50, .45, .40, .28, .22): put(box('BoxRib', (.158 if y > .35 else .13, .008, .11), (0, y, .364), E_ALU, bevel=.002))
# the transfer case hangs left of the gearbox's tail: the front propshaft leaves it on the left, the rear one in the middle
FX = -.17
put(loft('TransferCase', [[(x, y, z) for (x, z) in rounded([(FX - .07, .285), (.085, .275), (.09, .385), (FX - .055, .385)], .03, 4)] for y in (.10, .085, -.10, -.115)], E_ALU))
for x in (FX, -.07, .03): put(box('CaseRib', (.008, .215, .02), (x, -.008, .278), E_ALU, bevel=.002))
CASE_F, CASE_R = Vector((FX, .135, .335)), Vector((0, -.155, .335))
put(turned('OutF', (FX, .09, .335), tuple(CASE_F), [(0, .045), (.5, .038), (.55, .046), (1, .046)], E_BLOCK, seg=20))
put(turned('OutR', (0, -.105, .335), tuple(CASE_R), [(0, .045), (.5, .038), (.55, .046), (1, .046)], E_BLOCK, seg=20))
put(turned('SpeedoDrive', (.05, -.10, .36), (.05, -.13, .36), [(0, .012), (1, .010)], E_BRASS, seg=10))
put(pipe('SpeedoCable', [(.05, -.13, .36), (.10, -.17, .372), (.16, -.05, .378), (.14, .3, .378), (.11, .56, .45)], .005, E_HOSE, seg=6))
put(box('SteerBox', (.07, .10, .075), (-RAILX + .055, 1.52, .435), E_BLOCK, bevel=.014))
put(turned('SteerBoxCap', (-RAILX + .055, 1.52, .47), (-RAILX + .055, 1.52, .487), [(0, .026), (1, .022)], E_ALU, seg=12))

# ---------------------------------------------------------------- exhaust (right) and fuel (in the tail, its line down the left)
EXX, EXZ = .285, .312
put(pipe('Downpipe', [(.235, .92, .56), (.265, .82, .46), (.29, .66, .345), (.29, .45, .315), (EXX, .12, EXZ)], .024, E_RUST, seg=14, steps=8))
def oval(y, w, h): return [(EXX + math.cos(k / 24 * math.tau) * w, y, EXZ + math.sin(k / 24 * math.tau) * h) for k in range(24)]
put(loft('Resonator', [oval(y, w, w) for (y, w) in ((.14, .024), (.11, .042), (-.05, .042), (-.08, .024))], E_PIPE))
put(pipe('MidPipe', [(EXX, -.06, EXZ), (EXX, -.22, EXZ), (EXX, -.36, EXZ)], .022, E_RUST, seg=14))
put(loft('Muffler', [oval(y, w, h) for (y, w, h) in ((-.34, .03, .03), (-.355, .088, .054), (-.365, .094, .058), (-.375, .090, .055), (-.77, .090, .055), (-.78, .094, .058), (-.79, .088, .054), (-.805, .03, .03))], E_PIPE))
for y in (-.47, -.57, -.67): put(loft('MufflerRib', [oval(y + d, .0925, .0575) for d in (-.006, .006)], E_PIPE))
put(pipe('OverAxle', [(EXX, -.79, EXZ), (EXX, -.90, .335), (.30, -1.03, .500), (.31, -1.10, .535), (.32, -1.28, .535), (.345, -1.37, .46), (.375, -1.46, .345), (.44, -1.55, .29), (TP[0], -1.64, TP[2]), (TP[0], -1.70, TP[2])], .022, E_RUST, seg=14, steps=8))
for (y, z) in ((.30, .357), (-.30, .357), (-.84, .367)): put(box('PipeHanger', (.018, .018, .07), (EXX, y, z), DARK, bevel=.003))
for y in (.13, -.33): put(torus('PipeClamp', .026, .004, (EXX, y, EXZ), IRON, rot=(math.pi / 2, 0, 0), seg=16, ring=6))
put(box('FuelTank', (.62, .25, .115), (-.07, -1.565, .325), E_FRAME, bevel=.022))
for x in (-.25, .10): put(box('TankStrap', (.03, .258, .122), (x, -1.565, .3245), E_LEAF, bevel=.012))
put(pipe('FuelLine', [(-.33, -1.46, .37), (-.39, -1.36, .47), (-.395, -1.05, .47), (-.395, -.85, .384), (-.395, .55, .384), (-.36, .72, .45), (-.25, .80, .525)], .005, E_ROD, seg=6))
put(pipe('BrakeLine', [(-.38, .75, .525), (-.41, .62, .386), (-.41, -.85, .386), (-.405, -1.02, .50), (-.2, -1.05, .53)], .004, E_BRASS, seg=6))

# ---------------------------------------------------------------- axles, brakes, steering
def drum(sx, x0, w=.160):
    """A finned brake drum and its backing plate, inside the wheel."""
    return [lathe('BackPlate', (0, 0, 0), (sx, 0, 0), [(x0, 0), (x0, .150), (x0 + .006, .158), (x0 + .012, .158), (x0 + .012, 0)], E_FRAME, seg=32),
            lathe('Drum', (0, 0, 0), (sx, 0, 0), [(x0 + .013, 0), (x0 + .013, .172), (x0 + .024, .172), (x0 + .026, .165), (x0 + .034, .165), (x0 + .036, .172), (x0 + .046, .172), (x0 + .048, .165),
                                                  (x0 + .056, .165), (x0 + .058, .170), (x0 + w - .01, .160), (x0 + w, .140), (x0 + w, 0)], E_BLOCK, seg=40)]
def settle(name, obs, piv, deg=40):
    """Join parts built round a pivot's own origin and hang them on it."""
    o = join(name + 'Mesh', obs); smooth_by_angle(o, deg); hang(o, piv); return o
def link(name, obs, a, b, parent):
    """Parts built along local +Z, on a new pivot at a that points at b."""
    M = Matrix.Translation(a) @ (Vector(b) - Vector(a)).to_track_quat('Z', 'X').to_matrix().to_4x4()
    settle(name, obs, pivot(name, M, parent))

for nm, sy, dx in (('AxleF', 1, FX), ('AxleR', -1, 0.)):
    piv = empty(nm, (0, sy * WY, HZ), root); y0 = -sy; ps = []          # y0: toward the middle of the car
    end = KING - .01 if sy > 0 else .725; SPX = SPF if sy > 0 else SPR
    ps.append(turned('Tube', (-end, 0, 0), (end, 0, 0), [(0, .040), (.04, .034), (.96, .034), (1, .040)], E_FRAME, seg=20))
    ps.append(lathe('DiffHousing', (dx, 0, 0), (0, y0, 0), [(-.088, 0), (-.086, .045), (-.070, .078), (-.040, .094), (-.020, .098), (.020, .098), (.045, .085), (.075, .058), (.13, .040), (.135, .046), (.155, .046), (.155, 0)], E_BLOCK, seg=32))
    ps.append(torus('DiffSeam', .098, .005, (dx, y0 * -.020, 0), E_BLOCK, rot=(math.pi / 2, 0, 0), seg=32, ring=6))
    for k in range(10):
        a = (k + .5) / 10 * math.tau; ps.append(lathe('DiffBolt', (dx + math.cos(a) * .088, y0 * -.046, math.sin(a) * .088), (0, -y0, 0), [(0, 0), (0, .007), (.010, .007), (.011, 0)], IRON, seg=6))
    ps.append(lathe('DiffPlug', (dx, y0 * -.084, -.03), (0, -y0, 0), [(0, 0), (0, .012), (.008, .012), (.009, 0)], E_BRASS, seg=6))
    for sx in (-1, 1):   # the spring's saddle: a pad under the tube, a plate under the leaves, two U-bolts
        X = sx * SPX
        ps.append(box('SpringPad', (.062, .085, .018), (X, 0, -.041), E_FRAME, bevel=.003)); ps.append(box('SpringPlate', (.075, .10, .010), (X, 0, -.092), E_FRAME, bevel=.003))
        for dy in (-.032, .032):
            ps.append(pipe('UBolt', [(X - .031, dy, -.106), (X - .031, dy, .01), (X - .022, dy, .034), (X, dy, .042), (X + .022, dy, .034), (X + .031, dy, .01), (X + .031, dy, -.106)], .0045, E_ROD, seg=6, steps=4))
            for bx in (-.031, .031): ps.append(turned('UNut', (X + bx, dy, -.106), (X + bx, dy, -.096), [(0, .009), (1, .009)], IRON, seg=6))
        ps.append(turned('ShockPerch', (sx * SHX, 0, .015), (sx * SHX, 0, .048), [(0, .034), (.7, .030), (1, .024)], E_FRAME, seg=20))
    if sy < 0:
        for sx in (-1, 1): ps += drum(sx, .725, .115)
        ps.append(pipe('BrakePipe', [(-.71, .045, .02), (-.3, .042, .025), (-.1, .06, .085), (.1, .06, .085), (.3, .042, .025), (.71, .045, .02)], .004, E_BRASS, seg=6))
    else:
        for sx in (-1, 1): ps.append(ico('AxleBall', .052, (sx * KING, 0, 0), E_ALU, sub=3))
    settle(nm, ps, piv)
    if sy > 0:
        for sx, kn in ((-1, 'KnuckleFL'), (1, 'KnuckleFR')):
            k = empty(kn, (sx * KING, WY, HZ), piv); d = .022            # turns on the kingpin; the drum sits d further out
            ks = drum(sx, d, .09) + [lathe('KnuckleHub', (0, 0, 0), (sx, 0, 0), [(-.012, .054), (-.012, .066), (.004, .070), (d, .070), (d, .054), (-.012, .054)], E_BLOCK, seg=24)]
            for z in (-.062, .062):
                ks.append(box('KingpinArm', (.046, .05, .016), (sx * .002, 0, z), E_BLOCK, bevel=.004))
                ks.append(lathe('Kingpin', (0, 0, z), (0, 0, math.copysign(1, z)), [(0, 0), (0, .017), (.014, .015), (.016, 0)], IRON, seg=12))
            ks.append(pipe('SteerArm', [(sx * .008, 0, -.066), (0, -.07, -.095), (-sx * .03, -.15, -.100)], .011, E_BLOCK, seg=8))
            settle(kn, ks, k)
        ts = [turned('Rod', (-(KING - .04), 0, 0), (KING - .04, 0, 0), [(0, .009), (.06, .009), (.07, .013), (.93, .013), (.94, .009), (1, .009)], E_ROD, seg=12)]
        for sx in (-1, 1): ts.append(lathe('RodEnd', (sx * (KING - .03), 0, -.012), (0, 0, 1), [(0, 0), (0, .014), (.004, .018), (.020, .018), (.024, .012), (.024, 0)], DARK, seg=14))
        settle('TieRod', ts, empty('TieRod', (0, WY - .15, HZ - .100), piv))

# ---------------------------------------------------------------- leaf springs, dampers, propshafts
bpy.context.view_layer.update()
EYE_L, EYE_Z = .41, .352          # half the main leaf, and its eyes' height
def leaf_z(y, dz=0.):
    """The top of the main leaf at y from the axle: flat under the saddle, up to its eyes; dz lifts the saddle."""
    t = min(1., max(0., abs(y) - .045) / (EYE_L - .045)); return EYE_Z + (HZ - .050 - EYE_Z + dz) * (1 - t * t * (1.5 - .5 * t))
for nm, sx, sy in (('FL', -1, 1), ('FR', 1, 1), ('BL', -1, -1), ('BR', 1, -1)):
    SPX = SPF if sy > 0 else SPR; X, Y = sx * SPX, sy * WY; vs, fs, along = [], [], []
    for i, L in enumerate((EYE_L, .335, .25, .165)):
        b = len(vs)
        for k in range(29):
            y = -L + 2 * L * k / 28; w = .0235 * (.75 if k in (0, 28) and i else 1)
            for (x, z) in ((-w, -.0070), (w, -.0070), (w, 0), (-w, 0)): vs.append((X + x, Y + y, leaf_z(y) - i * .0082 + z)); along.append(y)
        fs += [(b + k * 4 + j, b + k * 4 + (j + 1) % 4, b + k * 4 + 4 + (j + 1) % 4, b + k * 4 + 4 + j) for k in range(28) for j in range(4)]
        fs += [(b, b + 1, b + 2, b + 3), (b + 112, b + 113, b + 114, b + 115)]
    o = mesh('Spring' + nm, vs, fs, E_LEAF); smooth_by_angle(o, 30)
    o.shape_key_add(name='Basis', from_mix=False); key = o.shape_key_add(name='flex', from_mix=False); key.value = 0
    for i, y in enumerate(along): key.data[i].co.z += leaf_z(y, FLEX) - leaf_z(y)
    parent_keep(o, root)
    for e in (-1, 1):   # the eyes: a rolled bush on a pin through a shackle off the rail
        c = Vector((X, Y + e * EYE_L, EYE_Z - .004))
        put(turned('SpringBush', (X - .027, c.y, c.z), (X + .027, c.y, c.z), [(0, .016), (1, .016)], E_LEAF, seg=16))
        put(turned('SpringPin', (sx * (min(RAILX - .03, SPX - .04)), c.y, c.z), (sx * (SPX + .040), c.y, c.z), [(0, .008), (1, .008)], IRON, seg=8))
        for x in (SPX - .034, SPX + .034): put(box('Shackle', (.006, .034, .062), (sx * x, c.y, c.z + .012), E_FRAME, bevel=.002))
        put(box('ShackleTop', (.105, .05, .016), (sx * (SPX - .015 if sy < 0 else SPX + .005), c.y, .386), E_FRAME, bevel=.003))
    # a coil-over stands on each end of the axle in the open wheel well, up to a cup under the arch's roof
    ax = bpy.data.objects['AxleF' if sy > 0 else 'AxleR']
    lo, hi, TL, CR, turns = Vector((sx * SHX, Y, HZ + .045)), Vector((sx * SHX, Y, WZ + ARCH - .014)), .15, .030, 7.5
    L = (hi - lo).length                    # TL: how long its two tubes are; the rod between them stretches with the coil
    empty('Shock%sEnd' % nm, tuple(lo), ax)
    seat = [(0, 0), (0, CR - .002), (.006, CR), (.008, 0)]
    link('Shock' + nm, [turned('Tube', (0, 0, 0), (0, 0, TL), [(0, .020), (.1, .024), (.95, .024), (1, .021)], E_SHOCK, seg=18), lathe('Seat', (0, 0, .004), (0, 0, 1), seat, E_FRAME, seg=20)], hi, lo, root)
    link('Shock%sLow' % nm, [turned('Barrel', (0, 0, 0), (0, 0, TL * .9), [(0, .016), (.1, .019), (.95, .019), (1, .016)], E_SHOCK, seg=18),
                             lathe('Seat', (0, 0, .018), (0, 0, 1), seat, E_FRAME, seg=20), turned('Bush', (-.018, 0, 0), (.018, 0, 0), [(0, .015), (1, .015)], DARK, seg=14)], lo, hi, ax)
    n, z0, z1 = int(turns * 16), .028, L - .014
    link('Shock%sCoil' % nm, [pipe('Coil', [(math.cos(k / n * math.tau * turns) * CR * .87, math.sin(k / n * math.tau * turns) * CR * .87, z0 + (z1 - z0) * k / n) for k in range(n + 1)], .0070, E_COIL, seg=8, steps=1),
                              turned('Rod', (0, 0, .05), (0, 0, L - .02), [(0, .008), (1, .008)], E_ROD, seg=12)], lo, hi, ax)
    put(lathe('ShockCup', (hi.x, hi.y, hi.z - .014), (0, 0, 1), [(0, 0), (0, .034), (.004, .037), (.034, .037), (.034, 0)], E_FRAME, seg=24))
for nm, a, sy, dx in (('ShaftF', CASE_F, 1, FX), ('ShaftR', CASE_R, -1, 0.)):
    b = Vector((dx, sy * (WY - .155), HZ)); L = (b - a).length
    empty(nm + 'End', tuple(b), bpy.data.objects['AxleF' if sy > 0 else 'AxleR'])
    ps = [turned('Shaft', (0, 0, .05), (0, 0, L - .05), [(0, .022), (.04, .030), (.5, .030), (.52, .034), (.60, .034), (.62, .030), (.96, .030), (1, .022)], E_FRAME, seg=18)]
    for z, s in ((0, 1), (L, -1)):   # a flange with four bolts, two yokes, and the cross of the universal joint
        ps.append(lathe('Flange', (0, 0, z), (0, 0, s), [(0, 0), (0, .046), (.010, .046), (.012, 0)], E_ALU, seg=20))
        for k in range(4):
            t = (k + .5) * math.pi / 2; ps.append(lathe('FlangeBolt', (math.cos(t) * .036, math.sin(t) * .036, z + s * .010), (0, 0, s), [(0, 0), (0, .006), (.008, .006), (.009, 0)], E_ROD, seg=6))
        for q in (-1, 1): ps += [box('Yoke', (.012, .030, .034), (q * .026, 0, z + s * .024), E_ALU, bevel=.003), box('Yoke', (.030, .012, .034), (0, q * .026, z + s * .044), E_ALU, bevel=.003)]
        c = z + s * .034
        ps += [turned('Cross', (-.034, 0, c), (.034, 0, c), [(0, .010), (1, .010)], IRON, seg=10), turned('Cross', (0, -.034, c), (0, .034, c), [(0, .010), (1, .010)], IRON, seg=10)]
    link(nm, ps, a, b, root)
CHASSIS = join('Chassis', ch); smooth_by_angle(CHASSIS, 38); parent_keep(CHASSIS, root)
belly_paint()
