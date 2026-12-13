# The keeper's car's cabin, built to be sat in (the first-person drive, drive_car.gd / car_cockpit.gd): the lower body
# is hollowed into a footwell tub with a floor, so the seats sit low and the eye lands at a real driver's height behind
# a painted steel dash (the body's mustard, like old wagons), a dark padded top, a binnacle with a speedometer and a fuel
# gauge, a cream bakelite steering wheel on its own pivot, a radio, vents, switches, a glovebox, pedals, a gear lever,
# door cards, sun visors and a rear-view mirror. The details: bucket seats with pleated wool channels, wings and cream
# stitching, belts, a centre console (handbrake, cup holders (the game sets the thermos in them), a stitched lid), ribbed pedals close
# enough for the seated keeper's legs (car_cockpit.gd), padded and pleated door cards with speakers and lock buttons, the
# wheel's horn ring and badge, grab handles, headliner seams and a pine air freshener. exec'd by build_car.py inside its globals (body, doors, root, cabin, mats,
# BELT, TOP, HW, DRV, g_front, helpers). Front is +Y.
#
# Node contract (car_cockpit.gd):
#   SteerWheel            pivot at the wheel's centre; its local Z (Godot Y) is the column axis, toward the driver.
#                         Local +Y (Godot -Z) is twelve o'clock on the rim, +X the driver's right. RIM_R below.
#   NeedleSpeed/NeedleFuel  needle pivots: local Z (Godot Y) out of the dial; at rest on the dial's zero (Speed) and E (Fuel).
#                         The speedometer sweeps SPEED_SWEEP clockwise as seen by the driver, the fuel gauge FUEL_SWEEP.
#   DialSpeed/DialFuel    the dial faces' frames (local Z, Godot Y, out of the face; +Y, Godot -Z, up the dial):
#                         car_cockpit.gd writes the numerals there.
#   DriverEye             where the driver's eyes are.
#   Freshener             the air freshener's pivot at the top of its string (the game swings it).
#   CupSpotL/CupSpotR     the bottoms of the two cup wells (car_thermos.gd). CatSeat: on the passenger cushion (car_cat.gd).
#   TrinketSpot           on the dash top, passenger side of the middle (car_trinkets.gd).
#   Cassette              the tape in the under-dash deck (car_tapes.gd); material TapeLamp is its PLAY lamp.
#   Materials GaugeFace (the dials), RadioDial (the tuning window) and DomeLens get their glow in the game.
from mathutils import Matrix, Euler

FLOOR = .42                      # top of the cabin floor
FACE0, FACE1 = (.25, .74), (.30, .985)   # the dash face, bottom and top (y, z): it leans back toward the driver's eyes
EYE = Vector((DRV, -.36, 1.27))
RIM_R, RIM_T = .175, .016        # steering wheel rim radius and tube radius
TILT = math.radians(30)          # the wheel leans back this far from upright
WC = Vector((DRV, .02, 1.0))     # the wheel's centre

CARPET = mat('CarFloor', 0x2A2421, .95)
DASH_PAD = mat('CarDashPad', 0x5A4232, .5)   # brown leather
BAKELITE = mat('CarBakelite', 0xEDD9B0, .32)
FACE = mat('GaugeFace', 0xF1E4C0, .5)
NEEDLE = mat('GaugeNeedle', 0xD2482A, .4)
TICK = mat('GaugeTick', 0x2A2220, .6)
DIAL = mat('RadioDial', 0xE8C27A, .4)
VINYL = mat('CarDoorCard', 0x6E4030, .7)
VISOR = mat('CarVisor', 0xBDB094, .9)
DOME = mat('DomeLens', 0xF4EBD2, .3)
BRASS = mat('CarKeyBrass', 0xC09A48, .35)
BRASS.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .7


def frame_at(c, look):
    """A frame at c whose local +Z points at `look` and +Y stays as near up as it can."""
    d = (Vector(look) - Vector(c)).normalized()
    return Matrix.Translation(c) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()

def placed(objs, M):
    for o in objs: o.matrix_world = M @ o.matrix_world
    return objs

def face_y(z):
    return FACE0[0] + (z - FACE0[1]) / (FACE1[1] - FACE0[1]) * (FACE1[0] - FACE0[0])

STITCH = mat('CarStitch', 0xEADBB8, .8)        # cream thread on the leather
INSERT = mat('CarSeatWool', 0x9C4A36, .95)     # the seats' pleated wool inserts, a shade off the plaid bench
RUBBER = mat('CarPedalRubber', 0x1A1817, .95)

def stitch(name, pts, normal, m=None, step=.011, w=.0016, lift=.0012):
    """A dashed seam along the polyline pts: one quad per stitch, facing `normal` (a vector, or fn(point) -> vector)."""
    vs, fs = [], []
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b); L = (b - a).length
        if L < 1e-6: continue
        t = (b - a) / L
        for k in range(max(1, int(L / step))):
            c = a + t * (k + .5) * (L / max(1, int(L / step)))
            n = Vector(normal(c) if callable(normal) else normal).normalized()
            bb = n.cross(t).normalized() * w / 2; tt = t * step * .3; c = c + n * lift
            i = len(vs); vs += [tuple(c - tt - bb), tuple(c + tt - bb), tuple(c + tt + bb), tuple(c - tt + bb)]
            fs.append((i, i + 1, i + 2, i + 3))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m or STITCH)
    return o

def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1), (x0, z0)]

def pivot(name, M, parent):
    e = empty(name, (0, 0, 0)); e.matrix_world = M; parent_keep(e, parent); return e

def hang(o, piv):
    """o was built in piv's own frame: put it there and keep it under the pivot."""
    bpy.context.view_layer.update()
    o.matrix_world = piv.matrix_world @ o.matrix_world
    parent_keep(o, piv)
    return o

# ---------------------------------------------------------------- the tub: a footwell and floor inside the lower body
# Narrower behind the doors, so the rear wheel wells (inner face x .66) stay closed.
for (x, y0, y1) in ((.78, -.70, .56), (.62, -1.70, -.70)):
    c = box('TubCut', (2 * x, y1 - y0, BELT + .2 - FLOOR), (0, (y0 + y1) / 2, (FLOOR + BELT + .2) / 2), None)
    boolean(body, c); kill(c)
# the cargo bay behind the rear bench, back to the tail door's frame (BAY_Y), under a 5 cm deck that carries the rear glass
BAY_Y = -1.765
c = box('BayCut', (1.24, -1.69 - BAY_Y, BELT - .05 - FLOOR), (0, (BAY_Y - 1.69) / 2, (FLOOR + BELT - .05) / 2), None)
boolean(body, c); kill(c)
def in_tub(c, n): return abs(c.x) < .785 and BAY_Y - .005 < c.y < .565 and FLOOR - .01 < c.z < BELT + .01
paint(body, [(CARPET, lambda c, n: n.z > .9 and abs(c.z - FLOOR) < .01 and in_tub(c, n)), (INT, in_tub)])
cabin.append(box('Tunnel', (.26, 1.05, .1), (0, .0, FLOOR + .05), CARPET, bevel=.03))
for x in (DRV, -DRV):
    cabin.append(plump('FloorMat', (.42, .5, .012), (x, .22, FLOOR + .006), mat('CarMat', 0x1D1A19, .9), crown=.002, bevel=.004, cuts=1))

# ---------------------------------------------------------------- dash
dash = prism('Dash', rounded([(FACE0[0], FACE0[1]), (.56, .74), (.56, FACE1[1]), (FACE1[0], FACE1[1])], .02, 2), -.75, .75, PAINT)
bevel(dash, .01, seg=2, angle=40)
cabin.append(dash)
pad = prism('DashPad', rounded([(.265, .975), (.53, .975), (.53, 1.02), (.40, 1.035), (.30, 1.035), (.255, 1.0)], .015, 2), -.75, .75, DASH_PAD)
bevel(pad, .012, seg=2, angle=40)
cabin.append(pad)
# under the dash: a dark lip and the parcel shelf's shadow
cabin.append(box('DashLip', (1.5, .30, .02), (0, .41, .735), INT))

FACE_TILT = math.atan2(FACE1[0] - FACE0[0], FACE1[1] - FACE0[1])   # rotate about X so a box's +Y lies along the face
def on_face(x, z, out=0.0):
    return (x, face_y(z) - out, z)

# a walnut fascia across the dash between two chrome strips (the same wood as the side rails); the dials, the radio,
# the vents and the glovebox are set into it
FAS = (.83, .975)
fascia = box('Fascia', (1.48, .008, FAS[1] - FAS[0]), on_face(0, sum(FAS) / 2, .003), WOOD, rot=(FACE_TILT, 0, 0), bevel=.003)
cabin.append(fascia)
for z in FAS:
    cabin.append(turned('FasciaTrim', on_face(-.74, z, .006), on_face(.74, z, .006), [(0, .0045), (1, .0045)], CHROME, seg=6))

SPEED_A0, SPEED_A1 = math.radians(225), math.radians(-45)   # 0 at the lower left, round clockwise to the lower right
FUEL_A0, FUEL_A1 = math.radians(150), math.radians(30)
def gauge(name, c, r, a0, a1, majors, minors, red):
    M = frame_at(c, EYE)
    ps = [turned(name + 'Cup', (0, 0, -.04), (0, 0, -.0085), [(0, r * 1.0), (1, r * 1.04)], TICK, seg=32),
          turned(name + 'Face', (0, 0, -.012), (0, 0, -.008), [(0, r * .98), (1, r * .98)], FACE, seg=32),
          turned(name + 'Bezel', (0, 0, -.004), (0, 0, .012), [(0, r * 1.16), (.35, r * 1.17), (.8, r * 1.1), (1, r * 1.0)], CHROME, seg=32),
          torus(name + 'Ring', r * .62, .0012, (0, 0, -.0075), TICK, seg=32, ring=4)]
    turned_in = ps[2]   # the bezel is a tube: hollow it so the dial shows through, sunk 1 cm in its chrome cup
    cut = turned('BezelCut', (0, 0, -.006), (0, 0, .02), [(0, r * .97), (1, r * .99)], None, seg=32)
    boolean(turned_in, cut); kill(cut)
    for p_ in turned_in.data.polygons: p_.use_smooth = True
    n = (majors - 1) * (minors + 1) + 1
    for i in range(n):
        a = a0 + (a1 - a0) * i / (n - 1)
        big = i % (minors + 1) == 0
        L = r * (.2 if big else .1)
        rr = r * .9 - L / 2
        m = NEEDLE if red and i >= n - red else TICK
        ps.append(box(name + 'Tick', (r * (.055 if big else .03), L, .002), (math.cos(a) * rr, math.sin(a) * rr, -.0075), m, rot=(0, 0, a - math.pi / 2)))
    ps.append(ico(name + 'Cap', r * .11, (0, 0, -.004), CHROME, scale=(1, 1, .5), sub=1))
    cabin.extend(placed(ps, M))
    hole = placed([turned('Hole', (0, 0, -.05), (0, 0, .04), [(0, r * 1.0), (1, r * 1.0)], None, seg=32)], M)[0]
    for o in (fascia, dash):   # a round pocket through the wood and the steel: the dial faces the eye more steeply than the dash leans,
        boolean(o, hole)       # so without it the dash's face cut across the top of the dial
    kill(hole)
    pivot('Dial' + name, M @ Matrix.Translation((0, 0, -.0072)), root)   # car_cockpit.gd writes the numerals here
    piv = pivot('Needle' + name, M @ Matrix.Translation((0, 0, -.005)) @ Matrix.Rotation(a0 - math.pi / 2, 4, 'Z'), root)
    nd = box(name + 'NeedleMesh', (r * .05, r * .92, .0015), (0, r * .36, 0), NEEDLE)
    tail = box(name + 'NeedleTail', (r * .08, r * .2, .0015), (0, -r * .08, 0), NEEDLE)
    hang(join(name + 'Needle', [nd, tail]), piv)
# low enough that the dash pad's front edge never hides the top of the bezel from the driver's eye (it cut across it at .905)
SPEED_C = (DRV - .072, face_y(.885) - .010, .885)
FUEL_C = (DRV + .084, face_y(.892) - .010, .892)
gauge('Speed', SPEED_C, .056, SPEED_A0, SPEED_A1, 9, 1, 0)
gauge('Fuel', FUEL_C, .042, FUEL_A0, FUEL_A1, 3, 1, 0)
# the low-fuel band on the fuel dial: three red ticks by E
M = frame_at(FUEL_C, EYE)
for k in range(3):
    a = FUEL_A0 - k * math.radians(6)
    cabin.extend(placed([box('FuelRed', (.003, .008, .002), (math.cos(a) * .034, math.sin(a) * .034, -.0072), NEEDLE, rot=(0, 0, a - math.pi / 2))], M))

# radio in the middle: chrome bezel, an amber tuning window, two cream knobs
cabin.append(box('Radio', (.24, .03, .075), on_face(0, .875, .008), CHROME, rot=(FACE_TILT, 0, 0), bevel=.006))
cabin.append(box('RadioFace', (.21, .012, .055), on_face(0, .875, .023), TICK, rot=(FACE_TILT, 0, 0)))
cabin.append(box('RadioDial', (.13, .006, .022), on_face(0, .882, .03), DIAL, rot=(FACE_TILT, 0, 0)))
for k in range(7):
    cabin.append(box('DialMark', (.002, .004, .008), on_face(-.054 + k * .018, .888, .034), TICK, rot=(FACE_TILT, 0, 0)))
for x in (-.105, .105):
    cabin.append(turned('RadioKnob', on_face(x, .865, .023), on_face(x, .865, .048), [(0, .016), (.7, .015), (1, .012)], BAKELITE, seg=10))
# centre vent over the radio: a dark slot with four chrome louvres
cabin.append(box('VentC', (.22, .012, .045), on_face(0, .945, .005), TICK, rot=(FACE_TILT, 0, 0), bevel=.004))
for k in range(4):
    cabin.append(box('Louvre', (.21, .016, .004), on_face(0, .929 + k * .011, .01), CHROME, rot=(FACE_TILT - .4, 0, 0)))
# round eyeball vents at the dash's ends
for x in (-.64, .64):
    c = on_face(x, .91, .006)
    cabin.append(torus('VentRing', .042, .007, c, CHROME, rot=(FACE_TILT + math.pi / 2, 0, 0), seg=18, ring=5))
    cabin.append(turned('VentCup', c, on_face(x, .91, -.03), [(0, .037), (1, .03)], TICK, seg=14))
    cabin.append(ico('VentBall', .03, on_face(x, .91, .01), INT, scale=(1, .5, 1), sub=2))
    for k in (-1, 0, 1):
        cabin.append(box('VentVane', (.05, .006, .004), on_face(x, .91 + k * .012, .018), CHROME, rot=(FACE_TILT, 0, 0)))
# a row of toggle switches under the radio, cream pull knobs either side, the ignition right of the column
for k in range(4):
    x = -.075 + k * .05
    cabin.append(turned('SwitchBase', on_face(x, .79, 0), on_face(x, .79, .008), [(0, .011), (1, .01)], CHROME, seg=8))
    cabin.append(turned('Toggle', on_face(x, .79, .006), (x, face_y(.79) - .03, .79 + (.008 if k % 2 else -.008)), [(0, .004), (1, .003)], CHROME, seg=6))
for x in (-.17, .17):
    cabin.append(turned('PullStem', on_face(x, .80, 0), on_face(x, .80, .02), [(0, .004), (1, .004)], CHROME, seg=6))
    cabin.append(turned('PullKnob', on_face(x, .80, .018), on_face(x, .80, .034), [(0, .012), (.5, .014), (1, .011)], BAKELITE, seg=10))
IG = (DRV + .16, .80)
cabin.append(turned('Ignition', on_face(IG[0], IG[1], 0), on_face(IG[0], IG[1], .012), [(0, .017), (1, .014)], CHROME, seg=12))
cabin.append(box('KeyBlade', (.006, .03, .012), on_face(IG[0], IG[1], .025), BRASS, rot=(FACE_TILT - math.pi / 2, 0, 0)))
cabin.append(box('KeyHead', (.026, .004, .022), on_face(IG[0], IG[1] - .002, .043), BRASS, rot=(FACE_TILT, 0, 0), bevel=.004))
# glovebox on the passenger side: a door with a seam and a chrome push latch
GB_X, GB_Z = (.25, .62), (.845, .96)
cx, cz = (GB_X[0] + GB_X[1]) / 2, (GB_Z[0] + GB_Z[1]) / 2
cabin.append(box('GloveSeam', (GB_X[1] - GB_X[0] + .008, .004, GB_Z[1] - GB_Z[0] + .008), on_face(cx, cz, .004), TICK, rot=(FACE_TILT, 0, 0)))
cabin.append(box('Glovebox', (GB_X[1] - GB_X[0], .01, GB_Z[1] - GB_Z[0]), on_face(cx, cz, .009), WOODL, rot=(FACE_TILT, 0, 0), bevel=.004))
cabin.append(box('GloveLatch', (.06, .012, .016), on_face(cx, GB_Z[1] - .03, .014), CHROME, rot=(FACE_TILT, 0, 0), bevel=.004))
cabin.append(turned('GloveButton', on_face(cx, GB_Z[1] - .03, .018), on_face(cx, GB_Z[1] - .03, .024), [(0, .006), (1, .005)], CHROME, seg=8))
cabin.append(box('ChromeStrip', (1.48, .006, .008), on_face(0, .755, .004), CHROME, rot=(FACE_TILT, 0, 0)))

# ---------------------------------------------------------------- steering wheel, column, stalk
N = Vector((0, -math.cos(TILT), math.sin(TILT)))       # the column axis, toward the driver
SW = pivot('SteerWheel', frame_at(WC, WC + N), root)
wp = [torus('Rim', RIM_R, RIM_T, (0, 0, 0), BAKELITE, seg=48, ring=10),
      turned('Hub', (0, 0, -.06), (0, 0, .012), [(0, .028), (.6, .042), (1, .046)], CHROME, seg=16),
      turned('Horn', (0, 0, .01), (0, 0, .03), [(0, .04), (.6, .036), (1, .018)], BAKELITE, seg=16),
      torus('HornRing', .036, .004, (0, 0, .022), PAINT, seg=16, ring=4)]
for a in (0, math.pi, -math.pi / 2):   # three twin-wire spokes, at nine, three and six o'clock, dished toward the hub
    u = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-u.y, u.x, 0))
    for o in (-.011, .011):
        wp.append(turned('Spoke', tuple(u * .036 + s * o * .7 + Vector((0, 0, -.008))), tuple(u * (RIM_R - RIM_T * .5) + s * o), [(0, .0045), (1, .0045)], CHROME, seg=6))
for p_ in wp[0].data.polygons: p_.use_smooth = True   # the bakelite rim is smooth, not faceted
hang(join('SteerWheelMesh', wp), SW)
cabin.append(turned('Column', tuple(WC - N * .05), tuple(WC - N * .44), [(0, .026), (.7, .03), (1, .034)], INT, seg=12))
cabin.append(turned('Shroud', tuple(WC - N * .09), tuple(WC - N * .2), [(0, .046), (.3, .05), (1, .044)], DASH_PAD, seg=14))
st0 = WC - N * .13 + Vector((-.04, 0, 0))
# the indicator stalk, on its own pivot at the column (TurnStalk): the game flicks it up for right, down for left
TS = pivot('TurnStalk', Matrix.Translation(st0), root)
hang(join('TurnStalkMesh', [turned('Stalk', tuple(st0), tuple(st0 + Vector((-.13, .02, -.01))), [(0, .006), (1, .005)], CHROME, seg=6),
                            ico('StalkKnob', .011, tuple(st0 + Vector((-.135, .02, -.01))), BAKELITE, sub=1),
                            turned('StalkBoot', tuple(st0 + Vector((.006, 0, 0))), tuple(st0 + Vector((-.018, .003, -.001))), [(0, .012), (1, .008)], DASH_PAD, seg=8)]), TS)

# ---------------------------------------------------------------- seats, gear lever, pedals
def euler_m(c, rot):
    return Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()

def dome_z(u, w, top, crown):
    """Height of a plump() cushion's top at (u, w), each -1..1 across it: where to lay a seam so it sits on the dome."""
    return top + crown * max(0.0, 1 - u * u) * max(0.0, 1 - w * w)

def strap(name, a, b, w, t, m, n):
    """A flat band (seat belt webbing) from a to b, `w` wide, `t` thick, its flat face toward n."""
    a, b = Vector(a), Vector(b); Z = (b - a).normalized(); X = Vector(n).cross(Z).normalized(); Y = Z.cross(X)
    o = box(name, (w, t, (b - a).length), (0, 0, 0), m)
    o.matrix_world = Matrix.Translation((a + b) / 2) @ Matrix((X, Y, Z)).transposed().to_4x4()
    return o

# Bucket seats: leather bolsters with four pleated wool channels on the cushion and the back, side wings, cream
# stitching round the pleats, a piped headrest, chrome runners and a recline lever on the door side.
BASE_ROT, BACK_ROT = (math.radians(4), 0, 0), (math.radians(-14), 0, 0)
for x in (DRV, -DRV):
    out = -1 if x < 0 else 1                     # toward the door
    cabin.append(box('SeatFrame', (.40, .40, .08), (x, -.30, FLOOR + .04), DARK, bevel=.01))
    for rx in (-.16, .16):
        cabin.append(box('SeatRunner', (.03, .56, .018), (x + rx, -.27, FLOOR + .009), CHROME, bevel=.004))
    MB = euler_m((x, -.30, FLOOR + .13), BASE_ROT)
    cabin.append(plump('SeatBase', (.48, .48, .10), (x, -.30, FLOOR + .13), SEAT, crown=.025, bevel=.03, rot=BASE_ROT, cuts=2))
    ps = [box('SeatPleat', (.08, .40, .045), (cx, -.01, .062), INSERT, bevel=.014) for cx in (-.126, -.042, .042, .126)]
    ring = [(xx, yy, dome_z(xx / .24, yy / .24, .05, .025) + .002) for (xx, yy) in
            [(-.182, -.22), (.182, -.22), (.182, .2), (-.182, .2), (-.182, -.22)]]
    seam = []
    for p0, p1 in zip(ring, ring[1:]):           # follow the dome between the corners
        for k in range(8):
            t = k / 8; xx = p0[0] + (p1[0] - p0[0]) * t; yy = p0[1] + (p1[1] - p0[1]) * t
            seam.append((xx, yy, dome_z(xx / .24, yy / .24, .05, .025) + .002))
    seam.append(ring[-1])
    ps.append(stitch('SeatStitch', seam, (0, 0, 1)))
    cabin.extend(placed(ps, MB))
    MK = euler_m((x, -.59, FLOOR + .45), BACK_ROT)
    cabin.append(plump('SeatBack', (.48, .12, .56), (x, -.59, FLOOR + .45), SEAT, crown=.025, bevel=.035, rot=BACK_ROT, cuts=2))
    ps = [box('BackPleat', (.08, .03, .40), (cx, .066, -.02), INSERT, bevel=.012) for cx in (-.126, -.042, .042, .126)]
    ps += [box('BackWing', (.055, .07, .44), (sx * .215, .075, -.04), SEAT, bevel=.024) for sx in (-1, 1)]
    ps.append(stitch('BackStitch', [(-.172, .066, -.23), (.172, .066, -.23), (.172, .066, .19), (-.172, .066, .19), (-.172, .066, -.23)], (0, 1, 0), lift=.003))
    ps.append(stitch('BackStitchTop', [(-.2, .066, .235), (.2, .066, .235)], (0, 1, 0), lift=.003))
    cabin.extend(placed(ps, MK))
    cabin.append(plump('Headrest', (.28, .09, .14), (x, -.71, 1.27), SEAT, crown=.015, bevel=.025, cuts=2))
    cabin.append(stitch('HeadrestStitch', [(x - .11, -.664, 1.215), (x + .11, -.664, 1.215), (x + .11, -.664, 1.325), (x - .11, -.664, 1.325), (x - .11, -.664, 1.215)], (0, 1, 0), lift=.002))
    for sx in (-1, 1):
        cabin.append(turned('HeadrestPost', (x + sx * .07, -.70, 1.19), (x + sx * .07, -.69, 1.09), [(0, .006), (1, .006)], CHROME, seg=6))
    lv0 = (x + out * .25, -.16, FLOOR + .11)
    cabin.append(turned('ReclineLever', lv0, (x + out * .262, -.02, FLOOR + .09), [(0, .006), (1, .005)], CHROME, seg=6))
    cabin.append(ico('ReclineKnob', .014, (x + out * .262, -.015, FLOOR + .09), BAKELITE, scale=(1, 1.4, 1), sub=1))
    # the belt: webbing down the door pillar from a chrome D-ring, its buckle on a stalk by the console
    top, low = (out * .70, -.50, 1.30), (out * .71, -.60, FLOOR + .14)
    cabin.append(strap('Belt', top, low, .045, .004, DARK, (-out, 0, 0)))
    cabin.append(torus('BeltRing', .022, .004, top, CHROME, rot=(0, math.pi / 2, 0), seg=10, ring=4))
    cabin.append(box('BeltTongue', (.008, .035, .05), (out * .705, -.585, .74), CHROME, bevel=.003))
    bk = (x - out * .265, -.47, FLOOR + .2)
    cabin.append(turned('BuckleStalk', (bk[0], bk[1] - .03, FLOOR + .06), bk, [(0, .012), (1, .01)], DARK, seg=6))
    cabin.append(box('Buckle', (.022, .03, .065), (bk[0], bk[1], bk[2] + .03), DARK, bevel=.006))
    cabin.append(box('BuckleButton', (.024, .012, .016), (bk[0], bk[1] + .01, bk[2] + .05), STRAP, bevel=.003))
cabin.append(box('RearSeatFrame', (1.18, .42, .08), (0, -1.14, FLOOR + .04), DARK, bevel=.01))
cabin.append(plump('RearBase', (1.22, .46, .10), (0, -1.14, FLOOR + .13), SEAT2, crown=.025, bevel=.03, cuts=2))
cabin.append(plump('RearBench', (1.22, .12, .52), (0, -1.45, FLOOR + .43), SEAT2, crown=.025, bevel=.03, rot=(math.radians(-10), 0, 0), cuts=2))
# the bench's pleated wool channels, two seats with a flat middle, cream stitching round each seat and a piped top edge
REAR_BACK_ROT = (math.radians(-10), 0, 0)
MB = euler_m((0, -1.14, FLOOR + .13), (0, 0, 0))
MK = euler_m((0, -1.45, FLOOR + .43), REAR_BACK_ROT)
ps, pk = [], []
for sc in (-.3, .3):
    for k in range(5):
        cx = sc + (k - 2) * .084
        ps.append(box('RearPleat', (.075, .36, .042), (cx, .02, dome_z(cx / .61, 0, .05, .025) + .004), INSERT, bevel=.013))
        pk.append(box('RearBackPleat', (.075, .03, .38), (cx, .066, -.03), INSERT, bevel=.012))
    ring = [(sc - .22, -.18), (sc + .22, -.18), (sc + .22, .21), (sc - .22, .21), (sc - .22, -.18)]
    seam = []
    for p0, p1 in zip(ring, ring[1:]):
        for k in range(8):
            t = k / 8; xx = p0[0] + (p1[0] - p0[0]) * t; yy = p0[1] + (p1[1] - p0[1]) * t
            seam.append((xx, yy, dome_z(xx / .61, yy / .23, .05, .025) + .004))
    seam.append(seam[0])
    ps.append(stitch('RearStitch', seam, (0, 0, 1)))
    pk.append(stitch('RearBackStitch', [(sc - .22, .068, -.235), (sc + .22, .068, -.235), (sc + .22, .068, .175), (sc - .22, .068, .175), (sc - .22, .068, -.235)], (0, 1, 0), lift=.003))
pk.append(turned('RearPiping', (-.6, .0, .262), (.6, .0, .262), [(0, .012), (.02, .014), (.98, .014), (1, .012)], SEAT, seg=8))
pk.append(stitch('RearBackStitchTop', [(-.58, .066, .225), (.58, .066, .225)], (0, 1, 0), lift=.003))
cabin.extend(placed(ps, MB)); cabin.extend(placed(pk, MK))
# two belt buckles poking up between the cushion and the back
for bx in (-.06, .06):
    cabin.append(strap('RearBeltStub', (bx, -1.36, FLOOR + .16), (bx, -1.33, FLOOR + .245), .03, .004, DARK, (0, 1, 0)))
    cabin.append(box('RearBuckle', (.026, .016, .05), (bx, -1.33, FLOOR + .27), CHROME, bevel=.005))
cabin.append(plump('Blanket', (.5, .36, .05), (.28, -1.12, FLOOR + .2), mat('CarBlanket', 0x3E6B55, .9), crown=.03, bevel=.02, rot=(0, 0, .25), cuts=2))

# ---------------------------------------------------------------- centre console: gear lever, handbrake, cups, armrest box
GL0 = (0, .14, FLOOR + .1)
cabin.append(box('GearBezel', (.13, .13, .012), (0, .14, FLOOR + .104), CHROME, bevel=.004))
cabin.append(turned('GearBoot', GL0, (.004, .13, FLOOR + .2), [(0, .056), (.18, .046), (.32, .05), (.48, .036), (.62, .04), (.8, .024), (1, .011)], DASH_PAD, seg=10))
cabin.append(turned('GearLever', GL0, (.015, .02, .86), [(0, .009), (1, .007)], CHROME, seg=8))
cabin.append(ico('GearKnob', .028, (.016, .015, .875), WOODL, sub=2))
for k, (dx, dy) in enumerate(((-.012, .012), (0, .012), (.012, .012), (-.012, -.012), (0, -.012), (.012, -.012))):
    cabin.append(box('ShiftMark', (.002 if k % 3 == 1 else .0025, .002, .001), (.016 + dx * .9, .015 + dy * .7, .9025), TICK))
cabin.append(box('ShiftGate', (.026, .002, .001), (.016, .015, .9025), TICK))
# the handbrake is an umbrella pull under the dash, right of the column, as on cars of her age: a floor lever between the
# seats came up through the seated keeper's coat and ran into the console
HBX, HBZ = -.13, .705
cabin.append(box('HandbrakeMount', (.06, .04, .036), (HBX, .278, .717), INT, bevel=.006))   # hung from the dash lip's underside
cabin.append(turned('HandbrakeBezel', (HBX, .26, HBZ), (HBX, .248, HBZ), [(0, .022), (.5, .02), (1, .012)], CHROME, seg=12))
cabin.append(turned('Handbrake', (HBX, .255, HBZ), (HBX, .19, HBZ), [(0, .007), (1, .007)], CHROME, seg=8))
cabin.append(turned('HandbrakeGrip', (HBX - .05, .182, HBZ), (HBX + .05, .182, HBZ), [(0, .011), (.12, .014), (.5, .016), (.88, .014), (1, .011)], DASH_PAD, seg=10))
cabin.append(turned('HandbrakeCap', (HBX, .19, HBZ), (HBX, .176, HBZ), [(0, .012), (1, .009)], CHROME, seg=10))
cabin.append(box('Console', (.2, .44, .16), (0, -.44, FLOOR + .18), INT, bevel=.012))
cabin.append(box('ConsoleTop', (.205, .445, .01), (0, -.44, FLOOR + .26), TICK, bevel=.003))
cabin.append(box('ConsoleTrim', (.21, .45, .006), (0, -.44, FLOOR + .25), CHROME, bevel=.002))
for cy in (-.27,):
    for cx in (-.048, .048):
        cabin.append(turned('CupWell', (cx, cy, FLOOR + .27), (cx, cy, FLOOR + .2), [(0, .037), (.1, .034), (1, .033)], TICK, seg=12))
        cabin.append(torus('CupRing', .037, .004, (cx, cy, FLOOR + .268), CHROME, seg=12, ring=4))
# the cup wells stay empty in the model: the game sets the thermos cup (left) and its flask (right) in them (car_thermos.gd)
empty('CupSpotL', (-.048, -.27, FLOOR + .2), root)
empty('CupSpotR', (.048, -.27, FLOOR + .2), root)
lid = plump('ConsoleLid', (.21, .28, .045), (0, -.5, FLOOR + .285), DASH_PAD, crown=.01, bevel=.015, cuts=2)
cabin.append(lid)
cabin.append(stitch('LidStitch', [(xx, yy, dome_z(xx / .105, (yy + .5) / .14, FLOOR + .3075, .01) + .001) for (xx, yy) in
                                  [(-.085, -.62)] + [(-.085 + .17 * k / 6, -.62) for k in range(1, 7)] + [(.085, -.62 + .24 * k / 8) for k in range(1, 9)]
                                  + [(.085 - .17 * k / 6, -.38) for k in range(1, 7)] + [(-.085, -.38 - .24 * k / 8) for k in range(1, 9)]], (0, 0, 1)))
cabin.append(box('LidHinge', (.12, .012, .012), (0, -.643, FLOOR + .275), CHROME, bevel=.004))

# ---------------------------------------------------------------- pedals: rubber pads with ribs on chrome arms, a dead pedal
# Close enough under the dash that the keeper's legs (car_cockpit.gd) reach them with a bend at the knee.
PED_Y = .24
for k, x in enumerate((DRV - .12, DRV + .01, DRV + .15)):
    gas = k == 2
    w, h = (.05, .15) if gas else (.075, .075)
    c = (x, PED_Y + (.04 if gas else 0), FLOOR + (.1 if gas else .14))
    M = euler_m(c, (math.radians(-62 if gas else -22), 0, 0))
    ps = [box('Pedal', (w, .018, h), (0, 0, 0), DARK, bevel=.005)]
    for r in range(4 if not gas else 7):
        ps.append(box('PedalRib', (w * .8, .006, .005), (0, -.011, -h / 2 + h * (r + .5) / (4 if not gas else 7)), RUBBER))
    cabin.extend(placed(ps, M))
    if gas:
        cabin.append(turned('GasHinge', (x - .02, PED_Y + .1, FLOOR + .03), (x + .02, PED_Y + .1, FLOOR + .03), [(0, .008), (1, .008)], CHROME, seg=6))
        cabin.append(turned('PedalArm', (x, PED_Y + .07, FLOOR + .16), (x, PED_Y + .12, .72), [(0, .006), (1, .006)], DARK, seg=6))
    else:
        cabin.append(turned('PedalArm', (x, PED_Y + .02, FLOOR + .17), (x, PED_Y + .09, .72), [(0, .007), (1, .007)], CHROME, seg=6))
M = euler_m((DRV - .27, PED_Y - .02, FLOOR + .07), (math.radians(-50), 0, 0))
cabin.extend(placed([box('DeadPedal', (.07, .015, .16), (0, 0, 0), DARK, bevel=.004)] +
                    [box('PedalRib', (.056, .006, .005), (0, -.01, -.07 + .02 * r), RUBBER) for r in range(8)], M))

# ---------------------------------------------------------------- doors: vinyl cards, armrest, pull, window crank
DOORIN = mat('CarDoorInsert', 0x8C5A40, .8)
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    x0 = side * .755
    xi = lambda d: x0 - side * d                     # d metres in from the card's face
    n_in = (-side, 0, 0)
    dp = [box('DoorCard', (.01, .74, .34), (x0 - side * .005, .02, .69), VINYL, bevel=.003),
          # a padded roll under the window, a pleated insert, an armrest with a pull cup, a speaker, the window crank
          turned('DoorRoll', (xi(.012), -.34, .895), (xi(.012), .38, .895), [(0, .022), (.04, .03), (.96, .03), (1, .022)], DASH_PAD, seg=10),
          plump('Armrest', (.05, .28, .045), (xi(.03), -.12, .80), DASH_PAD, crown=.006, bevel=.012, cuts=1),
          box('PullCup', (.02, .1, .03), (xi(.012), -.02, .835), TICK, bevel=.005),
          box('DoorPull', (.012, .085, .012), (xi(.026), -.02, .845), CHROME, bevel=.004),
          turned('CrankHub', (xi(.01), .05, .74), (xi(.03), .05, .74), [(0, .016), (1, .012)], CHROME, seg=10),
          box('CrankArm', (.008, .07, .012), (xi(.03), .05, .715), CHROME, rot=(math.radians(-70), 0, 0)),
          turned('CrankKnob', (xi(.03), .05, .69), (xi(.06), .05, .69), [(0, .009), (1, .008)], BAKELITE, seg=8),
          # the inside handle in a dark recess at the front, and the lock button on the sill
          box('HandleCup', (.012, .12, .04), (xi(.006), .3, .86), TICK, bevel=.006),
          box('HandleLever', (.014, .1, .014), (xi(.016), .29, .86), CHROME, bevel=.005),
          turned('LockKnob', (side * .80, -.33, .985), (side * .80, -.33, 1.03), [(0, .007), (.8, .007), (1, .004)], CHROME, seg=8),
          turned('Speaker', (xi(.004), .27, .6), (xi(.012), .27, .6), [(0, .058), (1, .055)], TICK, seg=16),
          torus('SpeakerRing', .056, .005, (xi(.013), .27, .6), CHROME, rot=(0, math.pi / 2, 0), seg=16, ring=4)]
    for r_ in (.018, .034):
        dp.append(torus('SpeakerRib', r_, .002, (xi(.012), .27, .6), CHROME, rot=(0, math.pi / 2, 0), seg=12, ring=3))
    for k in range(6):                                 # the pleats, vertical, in a lighter vinyl
        dp.append(box('DoorPleat', (.014, .06, .17), (xi(.012), -.31 + .066 * k + .033, .64), DOORIN, bevel=.006))
    dp.append(stitch('DoorStitch', [(xi(.019), y, z) for (y, z) in rect(-.322, .088, .548, .732)], n_in))
    dp.append(stitch('DoorRollStitch', [(xi(.012), -.33, .865), (xi(.012), .37, .865)], n_in))
    dp.append(box('KickPanel', (.012, .2, .09), (xi(.006), .3, .5), DARK, bevel=.004))
    parent_keep(join(nm + 'Card', dp), doors[nm])

# the steering wheel's horn ring and the badge on its cap (on the wheel's own pivot), a wiper stalk right of the column
wx = [torus('HornRing2', .115, .0035, (0, 0, .006), CHROME, seg=32, ring=5),
      turned('Badge', (0, 0, .029), (0, 0, .033), [(0, .016), (1, .015)], STRAP, seg=16),
      torus('BadgeRing', .016, .002, (0, 0, .032), CHROME, seg=16, ring=4)]
for a in (0, math.pi, -math.pi / 2):
    u = Vector((math.cos(a), math.sin(a), 0))
    wx.append(turned('HornStay', tuple(u * .046 + Vector((0, 0, .004))), tuple(u * .115 + Vector((0, 0, .006))), [(0, .003), (1, .003)], CHROME, seg=5))
hang(join('SteerWheelTrim', wx), SW)
st1 = WC - N * .13 + Vector((.04, 0, 0))
cabin.append(turned('WiperStalk', tuple(st1), tuple(st1 + Vector((.12, .02, -.01))), [(0, .006), (1, .005)], CHROME, seg=6))
cabin.append(ico('WiperStalkKnob', .011, tuple(st1 + Vector((.125, .02, -.01))), BAKELITE, sub=1))
cabin.append(stitch('PadStitch', [(xx, .262, .99) for xx in (-.74, .74)], (0, -1, .35), step=.013))

# ---------------------------------------------------------------- roof: rear-view mirror, sun visors, dome light
ROOF_IN = TOP - .045                   # the lining's underside
cabin.append(box('MirrorFoot', (.04, .03, .012), (0, -.05, ROOF_IN - .006), DASH_PAD, bevel=.004))
cabin.append(turned('MirrorStem', (0, -.05, ROOF_IN - .01), (0, -.06, ROOF_IN - .035), [(0, .006), (1, .006)], CHROME, seg=6))
mr = plump('RearMirror', (.23, .035, .065), (0, -.068, ROOF_IN - .055), DASH_PAD, crown=.006, bevel=.012, rot=(math.radians(-6), 0, -.28), cuts=1)
cabin.append(mr)
cabin.append(box('RearMirrorGlass', (.205, .004, .048), (-.0055, -.087, ROOF_IN - .055), CHROME, rot=(math.radians(-6), 0, -.28)))
mv = empty('MirrorView', (-.0055, -.0895, ROOF_IN - .055), root)   # the game's live mirror picture sits here, facing the driver (local -Y)
mv.rotation_euler = (math.radians(-6), 0, -.28)
for x in (DRV, -DRV):
    out = -1 if x < 0 else 1
    # padded visors: a crowned pad with a stitched welt round the edge, on a chrome rod that turns down into a bracket at
    # the door end and clips into a little hook by the mirror
    vz = ROOF_IN - .02
    cabin.append(plump('Visor', (.40, .16, .026), (x, -.095, vz), VISOR, crown=.006, bevel=.011, cuts=2))
    cabin.append(stitch('VisorStitch', [(x - .185, -.165, vz - .0135), (x + .185, -.165, vz - .0135), (x + .185, -.025, vz - .0135), (x - .185, -.025, vz - .0135), (x - .185, -.165, vz - .0135)],
                        (0, 0, -1), m=mat('CarVisorStitch', 0x9C8E72, .9), step=.012, lift=.001))
    cabin.append(turned('VisorRod', (x - .205, -.012, vz), (x + .205, -.012, vz), [(0, .005), (1, .005)], CHROME, seg=6))
    cabin.append(turned('VisorRodUp', (x + out * .205, -.012, vz), (x + out * .212, -.012, ROOF_IN - .004), [(0, .005), (1, .006)], CHROME, seg=6))
    cabin.append(box('VisorBracket', (.03, .026, .008), (x + out * .212, -.012, ROOF_IN - .004), CHROME, bevel=.003))
    cabin.append(box('VisorClip', (.016, .02, .014), (x - out * .215, -.012, ROOF_IN - .007), DASH_PAD, bevel=.003))
# a road map tucked under the driver's visor strap
cabin.append(box('VisorStrap', (.022, .17, .003), (DRV + .1, -.095, ROOF_IN - .035), mat('CarVisorStrap', 0x6E5A44, .8), bevel=.001))
cabin.append(box('VisorMap', (.15, .1, .006), (DRV + .07, -.1, ROOF_IN - .036), mat('CarMap', 0xE9DDBE, .9), bevel=.001, rot=(0, 0, .08)))
cabin.append(box('VisorMapRoad', (.004, .1, .001), (DRV + .05, -.1, ROOF_IN - .0395), mat('CarMapRoad', 0xB0452E, .8), rot=(0, 0, .3)))
cabin.append(ico('DomeLight', .05, (0, -.62, ROOF_IN), DOME, scale=(1.2, 1, .35), sub=2))
cabin.append(box('DomeRim', (.13, .11, .008), (0, -.62, ROOF_IN - .002), CHROME, bevel=.004))
# headliner seams across the lining, leather grab handles over the doors
for y in (.12, -.34, -.86, -1.3):
    cabin.append(stitch('LiningSeam', [(-.6, y, ROOF_IN - .001), (.6, y, ROOF_IN - .001)], (0, 0, -1), m=mat('CarLiningSeam', 0xA89A80, .9), step=.016, w=.0025))
for sx in (-1, 1):
    gx = sx * .6
    cabin.append(turned('GrabHandle', (gx, -.3, ROOF_IN - .05), (gx, -.12, ROOF_IN - .05), [(0, .011), (.1, .013), (.9, .013), (1, .011)], DASH_PAD, seg=8))
    for gy in (-.31, -.11):
        cabin.append(turned('GrabPost', (gx, gy, ROOF_IN - .05), (gx, gy, ROOF_IN), [(0, .009), (1, .012)], CHROME, seg=8))
# a little pine-tree air freshener on a string from the mirror's stem; the game swings it on its pivot (Freshener)
FR = pivot('Freshener', Matrix.Translation((.012, -.045, ROOF_IN - .055)), root)
tree = [(0, 0), (.016, -.018), (.007, -.018), (.022, -.036), (.009, -.036), (.027, -.054), (.004, -.054), (.004, -.062),
        (-.004, -.062), (-.004, -.054), (-.027, -.054), (-.009, -.036), (-.022, -.036), (-.007, -.018), (-.016, -.018)]
fr = [prism('FreshTree', [(y, z - .07) for (y, z) in tree], -.001, .001, mat('CarFreshener', 0x3E7A4A, .8)),
      turned('FreshString', (0, 0, 0), (0, 0, -.07), [(0, .0008), (1, .0008)], mat('CarString', 0xE0D2B0, .9), seg=4)]
fr[0].matrix_world = Matrix.Rotation(math.pi / 2, 4, 'Z') @ fr[0].matrix_world   # the tree faces the driver
hang(join('FreshenerMesh', fr), FR)

# ---------------------------------------------------------------- tell-tales: turn arrows either side of the dials, the beam light between
# Jewel lenses in chrome cups facing the driver's eye; the game lights TurnTellL / TurnTellR (green) and BeamTell (blue).
def tell(name, c, m, arrow=0):
    M = frame_at(c, EYE)
    ps = [torus(name + 'Bezel', .0105, .0022, (0, 0, .001), CHROME, seg=14, ring=4),
          turned(name + 'Cup', (0, 0, -.006), (0, 0, .001), [(0, .0105), (1, .0105)], TICK, seg=14)]
    if arrow:   # an arrow-shaped lens: head toward local -X for the left one (car_cockpit flips nothing; the shape does)
        a = [(-.0075, 0), (-.001, .0062), (-.001, .0026), (.0072, .0026), (.0072, -.0026), (-.001, -.0026), (-.001, -.0062)]
        a = [(x * arrow, y) for (x, y) in a]
        if arrow < 0: a = list(reversed(a))
        vs = [(x, y, .0012) for (x, y) in a] + [(x, y, .0034) for (x, y) in a]
        n_ = len(a)
        fs = [tuple(range(n_ - 1, -1, -1)), tuple(range(n_, 2 * n_))] + [(i, (i + 1) % n_, n_ + (i + 1) % n_, n_ + i) for i in range(n_)]
        ps.append(mesh(name + 'Lens', vs, fs, m))
    else:
        ps.append(lathe(name + 'Lens', (0, 0, .001), (0, 0, 1), [(-.001, 0), (-.001, .0078), (.002, .007), (.0035, .004), (.004, 0)], m, seg=12))
    cabin.extend(placed(ps, M))
TURN_TELL = {-1: mat('TurnTellL', 0x2E5A34, .35), 1: mat('TurnTellR', 0x2E5A34, .35)}
BEAM_TELL = mat('BeamTell', 0x2D4060, .35)
tell('TellL', (SPEED_C[0] - .056 - .022, face_y(.885) - .012, .885), TURN_TELL[-1], arrow=1)
tell('TellR', (FUEL_C[0] + .042 + .022, face_y(.892) - .012, .892), TURN_TELL[1], arrow=-1)
tell('TellBeam', ((SPEED_C[0] + FUEL_C[0]) / 2 + .006, face_y(.94) - .012, .94), BEAM_TELL)

# ---------------------------------------------------------------- the cargo bay behind the rear bench (the trunk)
# Carpeted floor and side trims, a chrome scuff plate on the sill, four tie-down rings, and the keeper's snow brush lying
# along the back. TrunkSlot0..3 are where the game lays what you put in (long things lie across the car, +X).
BAYC = mat('CarBayCarpet', 0x3A302A, .95)
cabin.append(plump('BayFloor', (1.2, .25, .018), (0, BAY_Y + .005 + .125, FLOOR + .009), BAYC, crown=.002, bevel=.006, cuts=1))
for sx in (-1, 1):
    cabin.append(plump('BayTrim', (.025, .25, BELT - .06 - FLOOR - .02), (sx * .604, BAY_Y + .13, (FLOOR + BELT - .06) / 2 + .01), BAYC, crown=.004, bevel=.008, cuts=1))
    cabin.append(box('BayLight', (.012, .05, .025), (sx * .59, BAY_Y + .2, BELT - .1), DOME, bevel=.004))
    for ry in (BAY_Y + .05, BAY_Y + .21):
        cabin.append(box('TieBase', (.03, .022, .006), (sx * .5, ry, FLOOR + .02), CHROME, bevel=.002))
        cabin.append(torus('TieRing', .014, .0028, (sx * .5, ry, FLOOR + .03), CHROME, rot=(0, math.pi / 2, 0), seg=10, ring=4))
cabin.append(box('BayDeckLip', (1.22, .05, .02), (0, BAY_Y + .02, BELT - .06), INT, bevel=.005))
for k in range(4):
    empty('TrunkSlot%d' % k, ((-.02 if k % 2 == 0 else .02), BAY_Y + (.19 if k < 2 else .115), FLOOR + .02 + (0 if k % 2 == 0 else .07)), root)   # front row (.19), back row (.115, clear of the brush on the door), each with one on top

# the snow brush: a turned beech handle with a ribbed foam grip, a red head with rows of black bristle tufts, and an
# amber ice scraper on the other end. Its own node (SnowBrush) with named parts, so the game can hide it and hold a copy
# (BrushGrip is where the mitten closes, toward BrushHead). Built along +X from the scraper end.
BWOOD = mat('BrushWood', 0xC89A62, .6)
BFOAM = mat('BrushFoam', 0x2B2624, .9)
BRED = mat('BrushRed', 0xB8382C, .45)
BBRI = mat('BrushBristle', 0x1E1B1A, .95)
BSCR = mat('BrushScraper', 0xE0A040, .25)
brush = empty('SnowBrush', (0, 0, 0), root)
bp = []
bp.append(turned('BrushHandle', (.02, 0, 0), (.47, 0, 0), [(0, .013), (.5, .0125), (1, .012)], BWOOD, seg=10))
bp.append(turned('BrushGrip', (.06, 0, 0), (.22, 0, 0), [(0, .017), (.05, .019), (.15, .018), (.25, .019), (.35, .018), (.45, .019), (.55, .018), (.65, .019), (.75, .018), (.85, .019), (.95, .019), (1, .017)], BFOAM, seg=10))
bp.append(box('BrushHead', (.045, .19, .03), (.485, 0, 0), BRED, bevel=.008))
for row in range(3):
    for k in range(9):
        bp.append(box('BrushTuft', (.009, .013, .042), (.474 + row * .011, (k - 4) * .02, -.033), BBRI, bevel=.002))
bp.append(turned('BrushFerrule', (.44, 0, 0), (.468, 0, 0), [(0, .014), (1, .016)], BRED, seg=10))
sc_ = [(0, -.012), (0, .012), (-.035, .05), (-.05, .05), (-.05, -.05), (-.035, -.05)]   # (x, y): a wedge widening to the blade
vs = [(x, y, -.006 + (.0 if x > -.04 else .004)) for (x, y) in sc_] + [(x, y, .006 - (.0 if x > -.04 else .004)) for (x, y) in sc_]
n_ = len(sc_)
bp.append(mesh('BrushScraper', vs, [tuple(range(n_ - 1, -1, -1)), tuple(range(n_, 2 * n_))] + [(i, (i + 1) % n_, n_ + (i + 1) % n_, n_ + i) for i in range(n_)], BSCR))
bp.append(turned('BrushCollar', (-.002, 0, 0), (.03, 0, 0), [(0, .016), (1, .014)], BSCR, seg=10))
for o in bp: parent_keep(o, brush)
# build_car.py clips it to the inside of the tail door (Gate), so it swings out with the door

empty('DriverEye', tuple(EYE), root)
# ---------------------------------------------------------------- an under-dash tape deck (car_tapes.gd)
# A hang-on cassette player of her age, bolted under the dash lip right of the gear lever: a black steel case on two chrome
# straps, a brushed face with the cassette door, two piano keys (play, eject), a ribbed volume wheel and an amber PLAY lamp
# (material TapeLamp, lit by the game). Cassette is the tape in the door, shown once the keeper owns tapes.
TD = Vector((.12, .215, .685))             # the case's centre; its face looks back at the driver (-Y)
TCASE, TFACE = mat('TapeCase', 0x1E1C1B, .55), mat('TapeFace', 0xB9B6AE, .3)
TLAMP = mat('TapeLamp', 0xC9873A, .35)
td = [box('TapeCase', (.17, .11, .045), TD, TCASE, bevel=.006),
      box('TapeFace', (.165, .006, .04), (TD.x, TD.y - .056, TD.z), TFACE, bevel=.003),
      box('TapeDoor', (.105, .004, .022), (TD.x - .02, TD.y - .06, TD.z + .004), TICK, bevel=.002),
      box('TapeDoorLip', (.105, .006, .003), (TD.x - .02, TD.y - .062, TD.z + .016), CHROME),
      box('TapeLampBezel', (.012, .004, .008), (TD.x + .05, TD.y - .06, TD.z + .011), CHROME, bevel=.001),
      box('TapeLamp', (.008, .004, .005), (TD.x + .05, TD.y - .0615, TD.z + .011), TLAMP)]
for k, kx in enumerate((-.055, -.035)):   # piano keys under the door
    td.append(box('TapeKey', (.017, .016, .008), (TD.x + kx, TD.y - .064, TD.z - .013), BAKELITE if k == 0 else TICK, bevel=.0015))
td.append(turned('TapeWheel', (TD.x + .075, TD.y - .03, TD.z - .0), (TD.x + .087, TD.y - .03, TD.z - .0), [(0, .014), (1, .014)], TICK, seg=16))
for k in range(12):   # the wheel's ribs
    a = k * math.tau / 12
    td.append(box('TapeRib', (.012, .003, .002), (TD.x + .081, TD.y - .03 + math.cos(a) * .0145, TD.z + math.sin(a) * .0145), CHROME, rot=(a, 0, 0)))
for sx in (-.07, .07):   # the straps up to the dash lip, a bolt head on each
    td.append(box('TapeStrap', (.014, .05, .004), (TD.x + sx, TD.y, TD.z + .041), CHROME, rot=(.0, 0, 0)))
    td.append(box('TapeStrapUp', (.014, .004, .03), (TD.x + sx, TD.y + .024, TD.z + .055), CHROME))
    td.append(turned('TapeBolt', (TD.x + sx, TD.y - .01, TD.z + .043), (TD.x + sx, TD.y - .01, TD.z + .047), [(0, .005), (1, .004)], CHROME, seg=6))
cabin.extend(td)
CS = pivot('Cassette', Matrix.Translation((TD.x - .02, TD.y - .06, TD.z + .004)), root)
TSHELL, TLABEL, TREEL = mat('CassetteShell', 0x2B2B30, .45), mat('CassetteLabel', 0xE9DCC0, .7), mat('CassetteReel', 0xEDEBE6, .5)
cs = [box('CassetteBody', (.098, .024, .0155), (0, -.008, 0), TSHELL, bevel=.0015),
      box('CassetteLabel', (.08, .001, .01), (0, -.0205, .0005), TLABEL),
      box('CassetteStripe', (.08, .0012, .0018), (0, -.0208, .003), mat('CassetteStripe', 0xB0402E, .6)),
      box('CassetteWindow', (.034, .0012, .004), (0, -.0212, -.002), mat('CassetteWindow', 0x50463C, .2))]
for rx in (-.011, .011):
    cs.append(turned('CassetteHub', (rx, -.0215, -.002), (rx, -.0205, -.002), [(0, .0018), (1, .0018)], TREEL, seg=8))
hang(join('CassetteMesh', cs), CS)

# where the game sets things down: Biscuit's spot on the passenger seat, the dash-top spot for a trinket
empty('CatSeat', (-DRV, -.34, FLOOR + .19), root)
empty('TrinketSpot', (.16, .36, 1.034), root)

