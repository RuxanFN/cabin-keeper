"""
The other people's cars for Godot 2.0 (Kevin, 2026-12-13: "completely overhaul npc cars ... highly detailed, high quality and
nice"): guests' cars that park at the inn (guest_car.gd), the oncoming cars on the mountain road (road_traffic.gd) and the
street's spike cars (car.gd). Four kinds, all built round the same footprint so the game's numbers hold for every one:

  Npc_wagon      a long-roofed estate with a cream roof, wood-panelled flanks and a ski rack.
  Npc_sedan      a three-box saloon: chrome side spear and window trim, a long boot, round tail lamps.
  Npc_pickup     a short pickup: tall cab, a bed with a load of split firewood and a little spruce under twine, chained tailgate.
  Npc_hatch      a rounded two-tone hatchback with a white roof and a snowy roof box.

  blender.exe -b --factory-startup --python build_npc_cars.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/npc_wagon.glb, npc_sedan.glb, npc_pickup.glb and npc_hatch.glb (glTF Y up), one car each. Front toward Blender +Y (Godot -Z). Node contract, as the old Town_car's
(build_town.py), so guest_car.gd / road_traffic.gd / car.gd work on any kind:
  WheelFL/FR/BL/BR  pivots at the wheel centres (x +-.80, y +-1.30, z .34; tyre radius .34): the game spins them.
  DoorL / DoorR     hinge pivots on each front door's front edge (y .15); the door runs back to y -.75.
  DoorHoleL/R       the dark cabin behind each door (seat and all), shown only while that door is open.
  DriverOut         where the driver steps out. Materials CarPaint (the game repaints it per car), Headlight, Taillight.
  Lamps: headlight lenses about (+-.62, 2.0, .72), so car.tscn's spots sit in front of them.
Body, glass and dressing are joined per material so each car is a handful of draw calls.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
_car_src = open(os.path.join(HERE, 'build_car.py'), encoding='utf8').read()
_car_src = _car_src.split('# ---------------------------------------------------------------- the numbers everything hangs off')[0]
exec(compile(_car_src, os.path.join(HERE, 'build_car.py'), 'exec'))   # helpers (mesh, prism, lathe, boolean, snow_sheet...) and car materials
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None

PAINT = mat('CarPaint', 0x9B3A2E, .4)   # the game swaps its colour per car
_pb = PAINT.node_tree.nodes.get('Principled BSDF')
for k, v in (('Coat Weight', .4), ('Coat Roughness', .1)):
    if k in _pb.inputs: _pb.inputs[k].default_value = v
NGLASS = mat('NpcGlass', 0x1B232B, .06)   # dark and glossy: the cabins aren't modelled behind it
_pb = NGLASS.node_tree.nodes.get('Principled BSDF')
_pb.inputs['Metallic'].default_value = .2
ROOF_CREAM, ROOF_WHITE = mat('NpcRoofCream', 0xEDE3C9, .45), mat('NpcRoofWhite', 0xF1F0EA, .4)
GRILLE = mat('NpcGrille', 0x1A1918, .6)
RIM = mat('NpcRim', 0xD7D9DB, .3)
_pb = RIM.node_tree.nodes.get('Principled BSDF'); _pb.inputs['Metallic'].default_value = .7
RIMC = mat('NpcRimCream', 0xE6DCC4, .4)
REV = mat('NpcReverse', 0xF2F0EA, .2)
WOODP = mat('NpcWoodPanel', 0x8E5B34, .6)
WOODF = mat('NpcWoodFrame', 0xC79A62, .6)
SEATN = mat('NpcSeat', 0x5E4032, .85)
HOLE = mat('NpcCabin', 0x181615, .95)
BEDM = mat('NpcBed', 0x2B2725, .8)
TARP = mat('NpcTarp', 0x3F5B48, .85)
TWINE = mat('NpcTwine', 0xC9AE7A, .9)
PINE = mat('NpcSpruce', 0x2E5638, .85)
BOXM = mat('NpcRoofBox', 0x2E3236, .45)
PLATEN = mat('NpcPlate', 0xF1E8CF, .6)
INK = mat('NpcPlateInk', 0x2A3B5C, .6)
ARCHM = mat('NpcArch', 0x161515, .95)

WX, WY, WZ, WR, WW = .80, 1.30, .34, .34, .24
ARCH = .41
HW = .87
DOOR_F, DOOR_B, DOOR_Z = .15, -.75, .34

roots = []

# ---------------------------------------------------------------- one wheel (outer face +X), reused for all
def make_wheel():
    ps = []
    w = WW / 2
    ps.append(lathe('Tyre', (0, 0, 0), (1, 0, 0), [(-w, 0), (-w, .19), (-w - .006, .25), (-w + .004, WR - .03), (-w + .03, WR - .004),
                                                  (w - .03, WR - .004), (w - .004, WR - .03), (w + .006, .25), (w, .19), (w, 0)], TIRE, seg=28))
    for k in range(24):   # snow-tyre tread blocks, staggered
        a = k / 24 * math.tau
        for side in (-1, 1):
            ps.append(box('Tread', (.08, .026, .012), (side * .045, math.cos(a + side * .06) * (WR - .002), math.sin(a + side * .06) * (WR - .002)), TIRE,
                          rot=(a + math.pi / 2, 0, 0)))
    ps.append(lathe('Rim', (0, 0, 0), (1, 0, 0), [(w - .02, 0), (w - .02, .17), (w + .004, .19), (w + .01, .2), (w + .002, .21), (w - .03, .2), (w - .03, 0)], RIM, seg=24))
    ps.append(lathe('Hubcap', (0, 0, 0), (1, 0, 0), [(w + .002, 0), (w + .002, .1), (w + .02, .095), (w + .032, .06), (w + .036, 0)], CHROME, seg=20))
    for k in range(5):
        a = k / 5 * math.tau
        ps.append(turned('Lug', (w + .004, math.cos(a) * .125, math.sin(a) * .125), (w + .018, math.cos(a) * .125, math.sin(a) * .125),
                         [(0, .011), (1, .009)], CHROME, seg=6))
    for k in range(8):   # vent slots round the rim's face
        a = (k + .5) / 8 * math.tau
        ps.append(box('RimSlot', (.004, .03, .05), (w - .015, math.cos(a) * .155, math.sin(a) * .155), ARCHM, rot=(a, 0, 0)))
    return join('WheelSrc', ps)

WHEEL_SRC = make_wheel()

def wheels(root, rimmat=None):
    for (wx, wy, n) in ((-WX, WY, 'WheelFL'), (WX, WY, 'WheelFR'), (-WX, -WY, 'WheelBL'), (WX, -WY, 'WheelBR')):
        piv = empty(n, (wx, wy, WZ), root)
        o = dup(WHEEL_SRC, n + 'Mesh')
        if rimmat:
            for i, s in enumerate(o.data.materials):
                if s and s.name == RIM.name: o.data.materials[i] = rimmat
        o.location = (wx, wy, WZ)
        o.rotation_euler = (0, 0, 0 if wx > 0 else math.pi)
        parent_keep(o, piv)

# ---------------------------------------------------------------- shared pieces
def pane(name, quad, m, inset=.03, out=.004):
    """A flat panel on a face: quad's 4 corners (in order), pulled in from its edges by `inset` and out along its normal.
    Wound so its face looks outward, away from the car's middle (Godot culls back faces)."""
    q = [Vector(p) for p in quad]
    c = sum(q, Vector()) / 4
    nrm = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
    if nrm.dot(c - Vector((0, 0, .7))) < 0:
        q = q[::-1]; nrm = -nrm
    vs = []
    for p in q:
        d = (c - p)
        vs.append(p + d.normalized() * min(inset * 1.41, d.length * .5) + nrm * out)
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], [(0, 1, 2, 3)]); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    return o

def framed(name, quad, inset, m_glass, frame=.022):
    """A window: a dark rubber seal with the glass just inside it."""
    return [pane(name + 'Seal', quad, SEAL, inset=inset, out=.003), pane(name, quad, m_glass, inset=inset + frame, out=.006)]

def lamp_round(name, c, r, m, axis=(0, 1, 0), chrome=True):
    ax = Vector(axis)
    ps = [lathe(name, Vector(c) + ax * .004, ax, [(0, 0), (0, r), (.012, r * .9), (.02, r * .5), (.022, 0)], m, seg=18)]
    if chrome:
        ps.append(lathe(name + 'Bezel', c, ax, [(-.01, r + .016), (.006, r + .014), (.012, r + .004), (.0, r - .001), (-.01, r - .001)], CHROME, seg=18))
    return ps

def plate(c, axis_y):
    s = 1 if axis_y > 0 else -1
    ps = [box('Plate', (.42, .012, .12), c, PLATEN, bevel=.006)]
    for k in range(5):   # the plate's characters, raised a touch
        ps.append(box('PlateInk', (.045, .004, .06), (c[0] - .14 + k * .07, c[1] + s * .008, c[2]), INK))
    ps.append(box('PlateBand', (.40, .004, .012), (c[0], c[1] + s * .008, c[2] + .045), INK))
    return ps

def mirror(side, y, z, m):
    x = side * (HW + .08)
    return [box('MirrorArm', (.12, .018, .018), (side * (HW + .03), y, z - .02), CHROME, bevel=.005),
            ico('MirrorHead', .045, (x + side * .02, y - .01, z + .01), m, scale=(1.1, .55, .75), sub=2),
            box('MirrorGlass', (.065, .003, .04), (x + side * .02, y - .036, z + .01), NGLASS)]

def handle(side, y, z):
    return [box('Handle', (.02, .13, .026), (side * (HW + .012), y, z), CHROME, bevel=.008),
            box('HandleWell', (.006, .1, .018), (side * (HW + .002), y, z - .004), ARCHM)]

# ---------------------------------------------------------------- one car from its numbers
def car(spec):
    name, belt, top = spec['name'], spec['belt'], spec['top']
    root = empty(name, (0, 0, 0)); roots.append(root)
    gb, gt = spec['gb'], spec['gt']   # greenhouse bottom (half width, front y, rear y) at belt; top at `top`
    def gx(z): return gb[0] + (z - belt) / (top - belt) * (gt[0] - gb[0])
    def gf(z): return gb[1] + (z - belt) / (top - belt) * (gt[1] - gb[1])
    def gr(z): return gb[2] + (z - belt) / (top - belt) * (gt[2] - gb[2])
    paint_parts, chrome, dark, misc = [], [], [], []
    # the lower body
    body = prism('Body', spec['profile'], -HW, HW, PAINT)
    bevel(body, .09, seg=4, angle=30)
    for sy in (1, -1):
        for sx in (1, -1):
            c = cone('Well', ARCH, ARCH, .5, (sx * (HW - .14 + .25), sy * WY, WZ), None, verts=32, rot=(0, math.pi / 2, 0))
            boolean(body, c); kill(c)
    if spec.get('bed'):
        y0, y1 = spec['bed']
        c = box('BedCut', (2 * (HW - .07), y0 - y1, 1.0), (0, (y0 + y1) / 2, belt - .36 + .5), None)
        boolean(body, c); kill(c)
    # the front doors: a slab of the side swings, the body keeps a dark recess behind it
    doors = {}
    for side, nm in ((-1, 'L'), (1, 'R')):
        x0, x1 = (-1.3, -(HW - .1)) if side < 0 else (HW - .1, 1.3)
        gap = .008
        big = box('DoorCut', (x1 - x0, DOOR_F - DOOR_B, belt - DOOR_Z + .3), ((x0 + x1) / 2, (DOOR_F + DOOR_B) / 2, (DOOR_Z + belt + .3) / 2), None)
        small = box('DoorKeep', (x1 - x0, DOOR_F - DOOR_B - 2 * gap, belt - DOOR_Z + .3), ((x0 + x1) / 2, (DOOR_F + DOOR_B) / 2, (DOOR_Z + belt + .3) / 2 + gap), None)
        d = dup(body, 'Door' + nm + 'Skin'); boolean(d, small, 'INTERSECT')
        boolean(body, big); kill(big, small)
        paint(d, [(HOLE, lambda c, n, s=side: n.x * s < -.5)])
        doors[side] = d
    paint(body, [(ARCHM, lambda c, n: n.z < -.9 or (abs(n.x) < .75 and min((Vector((0, c.y, c.z)) - Vector((0, sy * WY, WZ))).length for sy in (1, -1)) < ARCH + .03)),
                 (HOLE, lambda c, n: abs(c.x) < HW - .05 and DOOR_B - .02 < c.y < DOOR_F + .02 and DOOR_Z - .02 < c.z < belt + .02 and abs(n.x) > .5)])
    if spec.get('bed'):
        paint(body, [(BEDM, lambda c, n, b=spec['bed']: b[1] - .01 < c.y < b[0] + .01 and abs(c.x) < HW - .06 and c.z > .3)])
    smooth_by_angle(body, 35)
    # greenhouse
    roofm = spec.get('roof', PAINT)
    gh = frustum('Greenhouse', belt - .02, top, gb[0], gt[0], gb[1], gb[2], gt[1], gt[2], roofm)
    bevel(gh, .05, seg=3, angle=20)
    smooth_by_angle(gh, 35)
    zb, zt = belt + .035, top - .05
    # windscreen and rear glass on the greenhouse's own faces
    misc += framed('Windscreen', [(-gx(zb), gf(zb), zb), (gx(zb), gf(zb), zb), (gx(zt), gf(zt), zt), (-gx(zt), gf(zt), zt)], .055, NGLASS)
    misc += framed('RearGlass', [(gx(zb), gr(zb), zb), (-gx(zb), gr(zb), zb), (-gx(zt), gr(zt), zt), (gx(zt), gr(zt), zt)], .06, NGLASS)
    # side glass behind the door, and the door's own pane (it swings with the door)
    door_bits = {-1: [], 1: []}
    for side in (-1, 1):
        def sp(y, z): return (side * gx(z), y, z)
        yb = DOOR_B - .05
        q = [sp(yb, zb), sp(max(gr(zb) + .08, yb - 2.5), zb), sp(gr(zt) + .1, zt), sp(yb, zt)]
        if q[1][1] < yb - .12 and q[2][1] < yb - .12:   # no quarter window behind a steep rear pillar (the saloon)
            misc += framed('SideGlass', q if side > 0 else q[::-1], .03, NGLASS)
        dq = [sp(DOOR_F - .01, zb), sp(max(DOOR_B + .01, gr(zb) + .06), zb), sp(max(DOOR_B + .01, gr(zt) + .06), zt), sp(min(DOOR_F - .01, gf(zt) - .06), zt)]
        dq2 = [sp(min(DOOR_F - .01, gf(zb) - .05), zb), dq[1], dq[2], dq[3]]
        door_bits[side] += [pane('DoorFrame', dq2 if side > 0 else dq2[::-1], roofm if spec.get('roof') else PAINT, inset=.0, out=.008)]
        door_bits[side] += framed('DoorPane', dq2 if side > 0 else dq2[::-1], .02, NGLASS)
        for p in door_bits[side][-2:]:
            p.location.x += side * .004
        door_bits[side] += handle(side, DOOR_B + .1, belt - .1)
        door_bits[side] += mirror(side, DOOR_F - .06, belt + .08, roofm if spec.get('mirror_roof') else PAINT)
        door_bits[side].append(box('DoorSill', (.03, DOOR_F - DOOR_B - .03, .025), (side * (HW - .005), (DOOR_F + DOOR_B) / 2, belt - .005), SEAL))
    # drip rails along the roof, a little chrome
    for side in (-1, 1):
        chrome.append(turned('DripRail', (side * (gt[0] + .012), gt[1] - .04, top - .03), (side * (gt[0] + .012), gt[2] + .04, top - .03), [(0, .009), (1, .009)], CHROME, seg=6))
    # nose: grille, lamps, bumper, plate
    ny = spec['nose_y']
    chrome += [box('GrilleFrame', (spec.get('grille_w', .78), .04, .2), (0, ny + .0, .62), CHROME, bevel=.02)]
    dark.append(box('Grille', (spec.get('grille_w', .78) - .05, .04, .15), (0, ny + .006, .62), GRILLE))
    for k in range(5):
        chrome.append(box('GrilleBar', (spec.get('grille_w', .78) - .06, .012, .01), (0, ny + .03, .56 + k * .03), CHROME))
    for k in range(7):
        chrome.append(box('GrilleRib', (.008, .012, .14), (-(spec.get('grille_w', .78) - .1) / 2 + k * (spec.get('grille_w', .78) - .1) / 6, ny + .03, .62), CHROME))
    for s in (-1, 1):
        if spec.get('quad_lamps'):   # twin lamps a side
            for (lx, lr) in ((.72, .062), (.53, .062)):
                misc += lamp_round('Headlamp', (s * lx, ny - .035, .72), lr, HEAD)
        else:
            misc += lamp_round('Headlamp', (s * .62, ny - .03, .72), .085, HEAD)
        misc.append(box('Indicator', (.1, .02, .045), (s * .62, ny - .03, .58), AMBER, bevel=.01))
    chrome += [box('BumperF', (2 * HW + .04, .1, .13), (0, ny + .03, .42), CHROME, bevel=.04)]
    dark.append(box('BumperStripF', (2 * HW + .05, .02, .025), (0, ny + .085, .43), SEAL))
    for s in (-1, 1):
        chrome.append(box('Overrider', (.06, .06, .2), (s * .36, ny + .08, .45), CHROME, bevel=.025))
    misc += plate((0, ny + .095, .36), 1)
    # tail: lamps, reverse lamps, bumper, plate, exhaust
    ty = spec['tail_y']
    for s in (-1, 1):
        if spec.get('round_tail'):
            misc += lamp_round('TailLamp', (s * .66, ty + .03, .74), .06, TAIL, axis=(0, -1, 0))
            misc += lamp_round('TailLamp2', (s * .5, ty + .03, .74), .045, TAIL, axis=(0, -1, 0))
        else:
            misc.append(box('TailLamp', (.24, .03, .13), (s * .66, ty + .005, .74), TAIL, bevel=.012))
            chrome.append(box('TailBezel', (.26, .02, .15), (s * .66, ty + .015, .74), CHROME, bevel=.012))
        misc.append(box('Reverse', (.07, .03, .04), (s * .66, ty + .005, .63), REV, bevel=.006))
    chrome += [box('BumperR', (2 * HW + .04, .1, .13), (0, ty - .03, .42), CHROME, bevel=.04)]
    dark.append(box('BumperStripR', (2 * HW + .05, .02, .025), (0, ty - .085, .43), SEAL))
    misc += plate((0, ty - .095, .58 if not spec.get('bed') else .36), -1)
    chrome.append(turned('Exhaust', (.5, ty + .2, .27), (.5, ty - .06, .27), [(0, .028), (1, .03)], CHROME, seg=10))
    dark.append(turned('ExhaustHole', (.5, ty - .055, .27), (.5, ty - .062, .27), [(0, .022), (1, .022)], ARCHM, seg=10))
    # sills, a side trim and the fuel cap
    for s in (-1, 1):
        dark.append(box('Rocker', (.04, 2 * (WY - ARCH) - .06, .07), (s * (HW - .01), 0, .37), ARCHM, bevel=.012))
        if spec.get('spear'):
            for (y0, y1) in ((ny - .25, DOOR_F + .01), (DOOR_F - .01, DOOR_B + .01), (DOOR_B - .01, ty + .25)):
                if y0 - y1 < .05: continue
                p = box('Spear', (.016, y0 - y1, .022), (s * (HW + .006), (y0 + y1) / 2, .78), CHROME, bevel=.006)
                (door_bits[s] if (y0 + y1) / 2 < DOOR_F and (y0 + y1) / 2 > DOOR_B else chrome).append(p)
    chrome.append(turned('FuelCap', (HW - .005, -1.05, .82), (HW + .01, -1.05, .82), [(0, .045), (1, .042)], CHROME, seg=14))
    # wipers on the windscreen
    for s in (-.32, .12):
        a = Vector((s, gf(belt + .03) + .03, belt + .03))
        b2 = Vector((s - .32, gf(belt + .12) + .02, belt + .12))
        dark.append(turned('Wiper', tuple(a), tuple(b2), [(0, .008), (1, .006)], GRILLE, seg=5))
    misc.append(turned('Aerial', (-.7, gf(belt) + .05, belt + .01), (-.74, gf(belt) - .1, belt + .62), [(0, .005), (1, .002)], CHROME, seg=5))
    # the kind's own extras
    for f in spec.get('extras', []):
        f(locals(), paint_parts, chrome, dark, misc, door_bits)
    # snow on the roof and the hood
    rb = [o for o in misc if o.name.startswith('RoofBox')]
    snow = [snow_sheet('RoofSnow', [gh], -gt[0] - .1, gt[0] + .1, gt[2] - .1, gt[1] + .1, .045, .07, .35, len(roots) * 3.1,
                       fade=(lambda x, y: 9.0 if rb and abs(x) < .45 and abs(y - (gt[1] + gt[2]) / 2) < .68 else 0.0))]
    if rb:
        snow.append(snow_sheet('BoxSnow', rb, -.42, .42, (gt[1] + gt[2]) / 2 - .65, (gt[1] + gt[2]) / 2 + .65, .04, .04, .3, len(roots) * 4.3))
    yw = gb[1] + .05   # the hood's drift: deep against the windscreen, thinning to nothing a little way up the hood
    snow.append(snow_sheet('HoodSnow', [body], -HW + .05, HW - .05, yw, yw + .7, .04, .045, .35, len(roots) * 5.7,
                           fade=lambda x, y: max(0.0, (y - yw) * 1.6 - .25)))
    if spec.get('bed'):
        snow.append(snow_sheet('BedSnow', [body] + [o for o in misc if o.name.startswith('Log')], -HW + .07, HW - .07, spec['bed'][1], spec['bed'][0], .05, .05, .25, len(roots) * 2.3))
    # the doors: hinge pivots with their skins and bits
    for side, nm in ((-1, 'L'), (1, 'R')):
        hinge = empty('Door' + nm, (side * (HW + .035), DOOR_F, 0), root)
        dd = join('Door' + nm + 'Mesh', [doors[side]] + door_bits[side])
        smooth_by_angle(dd, 35)
        parent_keep(dd, hinge)
        # behind it: the cabin's dark opening, a seat cushion and back, only shown while it is open
        hole = empty('DoorHole' + nm, (side * .8, (DOOR_F + DOOR_B) / 2, .6), root)
        hp = [box('HoleLow', (.004, DOOR_F - DOOR_B - .02, belt - DOOR_Z - .02), (side * (HW - .099), (DOOR_F + DOOR_B) / 2, (belt + DOOR_Z) / 2), HOLE),
              pane('HoleHigh', [(side * gx(zb), DOOR_F - .02, zb), (side * gx(zb), max(DOOR_B + .02, gr(zb) + .07), zb), (side * gx(zt), max(DOOR_B + .02, gr(zt) + .07), zt), (side * gx(zt), min(DOOR_F - .02, gf(zt) - .07), zt)], HOLE, inset=.0, out=.002),
              plump('SeatCushion', (.05, .46, .1), (side * (HW - .13), -.33, belt - .26), SEATN, crown=.01, bevel=.02, cuts=2),
              plump('SeatBack', (.05, .12, .46), (side * (gx(belt + .2) - .03), DOOR_B + .1, belt + .18), SEATN, crown=.01, bevel=.02, cuts=2)]
        parent_keep(join('DoorHole' + nm + 'Mesh', hp), hole)
    empty('DriverOut', (1.4, .1, 0), root)
    # under: a dark floor so nothing shows through from below
    dark.append(box('Floor', (2 * HW - .2, (ny - ty) - .5, .02), (0, (ny + ty) / 2, .3), ARCHM))
    for nm, grp in (('Body', [body] + paint_parts), ('Greenhouse', [gh]), ('Chrome', chrome), ('Dark', dark), ('Trim', misc), ('Snow', snow)):
        grp = [o for o in grp if o and o.type == 'MESH' and len(o.data.polygons)]
        if grp: parent_keep(join(name + nm, grp), root)
    wheels(root, spec.get('rim'))
    return root

# ---------------------------------------------------------------- the kinds' extras
def woodie(L, pp, chrome, dark, misc, door_bits):
    """Wood-panelled flanks with light ash frames, split at the door's shut lines."""
    belt = L['belt']
    for s in (-1, 1):
        for (y0, y1) in ((.85, DOOR_F + .02), (DOOR_F - .03, DOOR_B + .03), (DOOR_B - .02, -.85)):
            if y0 <= y1: continue
            z0, z1 = .5, belt - .09
            if abs((y0 + y1) / 2 - WY) < .6 or abs((y0 + y1) / 2 + WY) < .6:
                z0 = WZ + ARCH + .04
            on_door = DOOR_B < (y0 + y1) / 2 < DOOR_F
            ps = [box('WoodPanel', (.012, y0 - y1 - .06, z1 - z0 - .05), (s * (HW + .004), (y0 + y1) / 2, (z0 + z1) / 2), WOODP)]
            for (fy, fz, sy_, sz_) in (((y0 + y1) / 2, z1 - .012, y0 - y1, .03), ((y0 + y1) / 2, z0 + .012, y0 - y1, .03), (y0 - .015, (z0 + z1) / 2, .03, z1 - z0), (y1 + .015, (z0 + z1) / 2, .03, z1 - z0)):
                ps.append(box('WoodFrame', (.022, sy_, sz_), (s * (HW + .009), fy, fz), WOODF, bevel=.006))
            (door_bits[s] if on_door else misc).extend(ps)

def ski_rack(L, pp, chrome, dark, misc, door_bits):
    top, gt = L['top'], L['gt']
    for y in (gt[1] - .25, gt[2] + .3):
        dark.append(box('RackBar', (2 * gt[0] + .08, .04, .03), (0, y, top + .05), GRILLE, bevel=.008))
        for s in (-1, 1):
            dark.append(box('RackFoot', (.05, .06, .06), (s * (gt[0] - .02), y, top + .02), GRILLE, bevel=.01))
    for k, x in enumerate((-.22, -.12, .12, .22)):
        misc.append(box('Ski', (.07, 1.9, .015), (x, (gt[1] + gt[2]) / 2 - .05, top + .075 + (k % 2) * .004), WOODP if k < 2 else mat('NpcSkiRed', 0xA8362B, .5), bevel=.006))
        misc.append(box('SkiTip', (.07, .12, .02), (x, (gt[1] + gt[2]) / 2 + .88, top + .1), WOODF, rot=(.35, 0, 0), bevel=.006))

def roof_box(L, pp, chrome, dark, misc, door_bits):
    top, gt = L['top'], L['gt']
    misc.append(plump('RoofBox', (.78, 1.2, .2), (0, (gt[1] + gt[2]) / 2, top + .14), BOXM, crown=.04, bevel=.07, cuts=3))
    for y in (gt[1] - .2, gt[2] + .25):
        dark.append(box('RackBar', (2 * gt[0] + .08, .04, .03), (0, y, top + .04), GRILLE, bevel=.008))

def firewood_bed(L, pp, chrome, dark, misc, door_bits):
    belt = L['belt']
    y0, y1 = L['spec']['bed']
    rnd = random.Random(11)
    # split logs stacked across the bed, ends out
    for row in range(3):
        for k in range(5 - row):
            x = -.26 + k * .2 + row * .1
            y = (y0 + y1) / 2 + .2 + rnd.uniform(-.05, .05)
            z = belt - .36 + .072 + row * .13
            misc.append(turned('Log', (x, y - .3, z), (x, y + .3, z), [(0, .068), (.5, .072), (1, .066)], BARK, seg=7))
            for e in (-1, 1):
                misc.append(turned('LogEnd', (x, y + e * .3, z), (x, y + e * .302, z), [(0, .064), (1, .062)], LOGEND, seg=7))
    # a little spruce for the inn's tree, lying under twine
    # it lies along the bed's left side on the floor, its top toward the cab, beside the logs
    base = Vector((-.58, y1 + .1, belt - .36 + .14))
    ax = Vector((.03, .82, .06))
    misc.append(turned('Trunk', tuple(base - ax * .12), tuple(base + ax), [(0, .03), (1, .01)], BARK, seg=6))
    tilt = math.atan2(ax.z, ax.y)
    for k in range(5):
        p = base + ax * (.12 + k * .17)
        r = .17 - k * .027
        misc.append(cone('Bough', r, .008, .24, tuple(p), PINE, verts=8, rot=(-math.pi / 2 + tilt, 0, 0)))
    for k in range(3):
        p = base + ax * (.25 + k * .22)
        misc.append(torus('Twine', .15 - k * .03, .005, tuple(p), TWINE, rot=(math.pi / 2 + tilt, 0, 0), seg=12, ring=3))
    # the tailgate: shut lines, a latch and two chains
    ty = L['spec']['tail_y']
    dark.append(box('GateSeam', (2 * HW - .12, .006, .008), (0, ty - .003, belt - .03), ARCHM))
    chrome.append(box('GateLatch', (.18, .02, .04), (0, ty - .01, belt - .1), CHROME, bevel=.008))
    for s in (-1, 1):
        for k in range(6):
            chrome.append(torus('Chain', .014, .003, (s * (HW - .1), ty + .02 + k * .025, belt + .01 - k * .012), CHROME, rot=(0, math.pi / 2 if k % 2 else 0, 0), seg=8, ring=3))
    # the bed's rail caps
    for s in (-1, 1):
        dark.append(box('BedRail', (.08, y0 - y1 + .04, .025), (s * (HW - .035), (y0 + y1) / 2, belt + .012), GRILLE, bevel=.008))

def sedan_trunk(L, pp, chrome, dark, misc, door_bits):
    belt, ty = L['belt'], L['spec']['tail_y']
    chrome.append(box('TrunkHandle', (.22, .03, .03), (0, ty + .02, belt - .12), CHROME, bevel=.01))
    dark.append(box('TrunkSeam', (1.3, .006, .006), (0, ty + .1, belt - .005), ARCHM))
    dark.append(box('HoodSeam', (1.3, .006, .006), (0, L['gb'][1] + .12, belt + .002), ARCHM))

# ---------------------------------------------------------------- the four
B = .98
car({'name': 'Npc_wagon', 'belt': B, 'top': 1.53, 'gb': (.80, .52, -1.95), 'gt': (.69, -.05, -1.9), 'roof': ROOF_CREAM, 'mirror_roof': True,
     'profile': [(-2.0, .30), (1.97, .30), (2.04, .40), (2.06, .62), (2.0, .80), (1.86, .88), (1.2, .94), (.52, B), (-1.97, B), (-2.02, .94), (-2.05, .78), (-2.03, .42)],
     'nose_y': 2.06, 'tail_y': -2.05, 'rim': RIMC, 'extras': [woodie, ski_rack]})
car({'name': 'Npc_sedan', 'belt': B - .02, 'top': 1.43, 'gb': (.80, .45, -1.05), 'gt': (.70, -.12, -.6),
     'profile': [(-2.02, .30), (1.97, .30), (2.04, .40), (2.06, .6), (2.0, .78), (1.86, .86), (1.2, .92), (.45, B - .02), (-1.05, B - .02), (-1.8, B - .03), (-2.0, .9), (-2.06, .74), (-2.04, .42)],
     'nose_y': 2.06, 'tail_y': -2.06, 'spear': True, 'round_tail': True, 'quad_lamps': True, 'grille_w': .62, 'extras': [sedan_trunk]})
car({'name': 'Npc_pickup', 'belt': 1.0, 'top': 1.62, 'gb': (.80, .55, -.86), 'gt': (.71, .02, -.8), 'bed': (-.96, -1.98),
     'profile': [(-2.02, .32), (1.97, .32), (2.05, .42), (2.07, .66), (2.02, .84), (1.88, .92), (1.2, .97), (.55, 1.0), (-2.02, 1.0), (-2.05, .9), (-2.05, .44)],
     'nose_y': 2.07, 'tail_y': -2.05, 'grille_w': 1.0, 'rim': RIMC, 'extras': [firewood_bed]})
car({'name': 'Npc_hatch', 'belt': .96, 'top': 1.5, 'gb': (.80, .42, -1.72), 'gt': (.68, -.2, -1.5), 'roof': ROOF_WHITE, 'mirror_roof': True,
     'profile': [(-1.86, .30), (1.9, .30), (1.98, .40), (2.0, .6), (1.94, .76), (1.8, .84), (1.1, .92), (.42, .96), (-1.72, .96), (-1.84, .9), (-1.9, .74), (-1.88, .42)],
     'nose_y': 2.0, 'tail_y': -1.9, 'round_tail': True, 'extras': [roof_box]})
kill(WHEEL_SRC)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    for i, r in enumerate(roots):
        r.location.x = (i - 1.5) * 2.6
    for o in bpy.data.objects:
        if o.name.startswith('DoorHole'): o.hide_render = True
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 700
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.55, 0.6, 0.66)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    cam.data.lens = 45
    for nm, loc, tgt in (('npc_front.png', (6, 9, 3.2), (0, 0, .7)), ('npc_rear.png', (-6, -9, 3.2), (0, 0, .7)), ('npc_side.png', (13, 0, 2.2), (0, 0, .7))):
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, nm); bpy.ops.render.render(write_still=True)
    for i, r in enumerate(roots):   # close-ups, one car at a time at the origin
        for o in roots: o.location.x = 50
        r.location.x = 0
        cam.location = (4.2, 4.6, 2.0); cam.rotation_euler = (Vector((0, .2, .75)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, 'npc_%s.png' % r.name[4:]); bpy.ops.render.render(write_still=True)
    for r in roots: r.location.x = 0

import re
for rt in roots:   # one file a kind, so a car loads only its own model
    # Blender keeps names unique (DoorL, DoorL.001...): give this car's nodes their plain contract names while it is written
    for o in roots:
        if o is not rt:
            for c in o.children_recursive: c.name = 'zz_' + c.name
    for c in rt.children_recursive: c.name = re.sub(r'(\.\d+)+$', '', c.name.replace('zz_', ''))
    names = [c.name for c in rt.children_recursive]
    assert all(n in names for n in ('DoorL', 'DoorR', 'DoorHoleL', 'DoorHoleR', 'WheelFL', 'WheelFR', 'WheelBL', 'WheelBR', 'DriverOut')), (rt.name, names)
    bpy.ops.object.select_all(action='DESELECT')
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'npc_%s.glb' % rt.name[4:]), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
tris = {r.name: sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in r.children_recursive if c.type == 'MESH') for r in roots}
print('NPC_CARS_OK', tris)
