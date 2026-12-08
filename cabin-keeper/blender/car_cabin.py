# The keeper's car's cabin, built to be sat in (the first-person drive, drive_car.gd / car_cockpit.gd): the lower body
# is hollowed into a footwell tub with a floor, so the seats sit low and the eye lands at a real driver's height behind
# a painted steel dash (the body's mustard, like old wagons), a dark padded top, a binnacle with a speedometer and a fuel
# gauge, a cream bakelite steering wheel on its own pivot, a radio, vents, switches, a glovebox, pedals, a gear lever,
# door cards, sun visors and a rear-view mirror. exec'd by build_car.py inside its globals (body, doors, root, cabin, mats,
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
#   Materials GaugeFace (the dials), RadioDial (the tuning window) and DomeLens get their glow in the game.
from mathutils import Matrix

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
def in_tub(c, n): return abs(c.x) < .785 and -1.705 < c.y < .565 and FLOOR - .01 < c.z < BELT + .01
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
cabin.append(turned('Stalk', tuple(st0), tuple(st0 + Vector((-.13, .02, -.01))), [(0, .006), (1, .005)], CHROME, seg=6))
cabin.append(ico('StalkKnob', .011, tuple(st0 + Vector((-.135, .02, -.01))), BAKELITE, sub=1))

# ---------------------------------------------------------------- seats, gear lever, pedals
for x in (DRV, -DRV):
    cabin.append(box('SeatFrame', (.40, .40, .08), (x, -.30, FLOOR + .04), DARK, bevel=.01))
    cabin.append(plump('SeatBase', (.48, .48, .10), (x, -.30, FLOOR + .13), SEAT, crown=.025, bevel=.03, rot=(math.radians(4), 0, 0), cuts=2))
    cabin.append(plump('SeatBack', (.48, .12, .56), (x, -.59, FLOOR + .45), SEAT, crown=.025, bevel=.035, rot=(math.radians(-14), 0, 0), cuts=2))
    cabin.append(plump('Headrest', (.28, .09, .14), (x, -.71, 1.27), SEAT, crown=.015, bevel=.025, cuts=2))
    for sx in (-1, 1):
        cabin.append(turned('HeadrestPost', (x + sx * .07, -.70, 1.19), (x + sx * .07, -.69, 1.09), [(0, .006), (1, .006)], CHROME, seg=6))
cabin.append(box('RearSeatFrame', (1.18, .42, .08), (0, -1.14, FLOOR + .04), DARK, bevel=.01))
cabin.append(plump('RearBase', (1.22, .46, .10), (0, -1.14, FLOOR + .13), SEAT2, crown=.025, bevel=.03, cuts=2))
cabin.append(plump('RearBench', (1.22, .12, .52), (0, -1.45, FLOOR + .43), SEAT2, crown=.025, bevel=.03, rot=(math.radians(-10), 0, 0), cuts=2))
cabin.append(plump('Blanket', (.5, .36, .05), (.28, -1.12, FLOOR + .2), mat('CarBlanket', 0x3E6B55, .9), crown=.03, bevel=.02, rot=(0, 0, .25), cuts=2))
GL0 = (0, .14, FLOOR + .1)
cabin.append(cone('GearBoot', .05, .02, .07, (GL0[0], GL0[1], GL0[2] + .035), DARK, verts=10))
cabin.append(turned('GearLever', GL0, (.015, .02, .86), [(0, .009), (1, .007)], CHROME, seg=8))
cabin.append(ico('GearKnob', .028, (.016, .015, .875), WOODL, sub=2))
for k, x in enumerate((DRV - .12, DRV + .01, DRV + .14)):
    w = .07 if k < 2 else .05
    cabin.append(box('Pedal', (w, .02, .08 if k < 2 else .11), (x, .40, FLOOR + .12), DARK, rot=(math.radians(-25), 0, 0), bevel=.004))
    cabin.append(turned('PedalArm', (x, .42, FLOOR + .15), (x, .47, .72), [(0, .007), (1, .007)], DARK, seg=6))

# ---------------------------------------------------------------- doors: vinyl cards, armrest, pull, window crank
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    x0 = side * .755
    dp = [box('DoorCard', (.01, .74, .34), (x0 - side * .005, .02, .69), VINYL, bevel=.003),
          plump('Armrest', (.05, .26, .045), (x0 - side * .03, -.10, .80), DASH_PAD, crown=.006, bevel=.012, cuts=1),
          box('DoorPull', (.012, .1, .016), (x0 - side * .02, .27, .86), CHROME, bevel=.004),
          turned('CrankHub', (x0 - side * .01, .05, .74), (x0 - side * .03, .05, .74), [(0, .016), (1, .012)], CHROME, seg=10),
          box('CrankArm', (.008, .07, .012), (x0 - side * .03, .05, .715), CHROME, rot=(math.radians(-70), 0, 0)),
          turned('CrankKnob', (x0 - side * .03, .05, .69), (x0 - side * .06, .05, .69), [(0, .009), (1, .008)], BAKELITE, seg=8)]
    parent_keep(join(nm + 'Card', dp), doors[nm])

# ---------------------------------------------------------------- roof: rear-view mirror, sun visors, dome light
ROOF_IN = TOP - .045                   # the lining's underside
cabin.append(box('MirrorFoot', (.04, .03, .012), (0, -.05, ROOF_IN - .006), DASH_PAD, bevel=.004))
cabin.append(turned('MirrorStem', (0, -.05, ROOF_IN - .01), (0, -.06, ROOF_IN - .06), [(0, .006), (1, .006)], CHROME, seg=6))
mr = plump('RearMirror', (.23, .035, .065), (0, -.068, ROOF_IN - .08), DASH_PAD, crown=.006, bevel=.012, rot=(math.radians(-6), 0, -.28), cuts=1)
cabin.append(mr)
cabin.append(box('RearMirrorGlass', (.205, .004, .048), (-.0055, -.087, ROOF_IN - .08), CHROME, rot=(math.radians(-6), 0, -.28)))
mv = empty('MirrorView', (-.0055, -.0895, ROOF_IN - .08), root)   # the game's live mirror picture sits here, facing the driver (local -Y)
mv.rotation_euler = (math.radians(-6), 0, -.28)
for x in (DRV, -DRV):
    cabin.append(plump('Visor', (.40, .16, .022), (x, -.09, ROOF_IN - .016), VISOR, crown=.004, bevel=.008, cuts=1))
    cabin.append(turned('VisorRod', (x - .21, -.015, ROOF_IN - .016), (x + .2, -.015, ROOF_IN - .016), [(0, .005), (1, .005)], CHROME, seg=6))
cabin.append(ico('DomeLight', .05, (0, -.62, ROOF_IN), DOME, scale=(1.2, 1, .35), sub=2))
cabin.append(box('DomeRim', (.13, .11, .008), (0, -.62, ROOF_IN - .002), CHROME, bevel=.004))

empty('DriverEye', tuple(EYE), root)
