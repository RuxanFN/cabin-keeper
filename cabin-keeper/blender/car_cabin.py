# The keeper's car's cabin, built to be sat in (the first-person drive, drive_car.gd / car_cockpit.gd): the lower body
# is hollowed into a footwell tub with a carpeted floor, so the seats sit low and the eye lands at a real driver's height
# behind a painted steel dash (the body's mustard, like old wagons) with a padded leather roll that lifts into a brow over
# the dials, a walnut fascia, a cream bakelite banjo wheel on its own pivot, a push-button radio, vents, switches, a
# glovebox, pedals and a gear lever. Cognac leather seats with pleated plaid wool centres and piping, door cards with a
# walnut strip, a plaid insert, an armrest, a map pocket and a speaker, a cream cloth headliner, visors, a mirror and a pine
# air freshener. Soft parts are real rounded surfaces (soft, loft, tube), and leather, wool, walnut, carpet and cloth have
# painted textures (cabin_tex.py), laid on by cabin_uv. exec'd by build_car.py inside its globals (body, doors, root, cabin,
# mats, BELT, TOP, HW, DRV, g_front, helpers). Front is +Y.
#
# Node contract (car_cockpit.gd):
#   SteerWheel            pivot at the wheel's centre; its local Z (Godot Y) is the column axis, toward the driver.
#                         Local +Y (Godot -Z) is twelve o'clock on the rim, +X the driver's right. RIM_R below.
#   NeedleSpeed/NeedleFuel  needle pivots: local Z (Godot Y) out of the dial; at rest on the dial's zero (Speed) and E (Fuel).
#                         The speedometer sweeps SPEED_SWEEP clockwise as seen by the driver, the fuel gauge FUEL_SWEEP.
#   DriverEye             where the driver's eyes are.
#   Freshener             the air freshener's pivot at the top of its string (the game swings it).
#   CupSpotL/CupSpotR     the bottoms of the two cup wells (car_thermos.gd). CatSeat: on the passenger cushion (car_cat.gd).
#   TrinketSpot           on the dash top, passenger side of the middle (car_trinkets.gd).
#   Cassette              the tape in the under-dash deck (car_tapes.gd); material TapeLamp is its PLAY lamp.
#   Materials GaugeFace (the dials), RadioDial (the tuning window) and DomeLens get their glow in the game.
from mathutils import Matrix, Euler
import numpy as np
sys.path.insert(0, HERE)
import cabin_tex

FLOOR = .42                      # top of the cabin floor
FACE0, FACE1 = (.25, .74), (.30, .985)   # the dash face, bottom and top (y, z): it leans back toward the driver's eyes
EYE = Vector((DRV, -.36, 1.27))
RIM_R, RIM_T = .175, .016        # steering wheel rim radius and tube radius
TILT = math.radians(30)          # the wheel leans back this far from upright
WC = Vector((DRV, .02, 1.0))     # the wheel's centre
PI2 = math.pi / 2

# ---------------------------------------------------------------- materials
def tex_image(name, rgb, data=False):
    h_, w_ = rgb.shape[:2]
    im = bpy.data.images.new(name, w_, h_, alpha=False, is_data=data)
    if data: im.colorspace_settings.name = 'Non-Color'
    px = np.ones((h_, w_, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'PNG'; im.pack(); return im

NORMALS = {}
TILE = {}                        # material name -> metres one texture tile covers (cabin_uv)
def textured(m, kind, tile, strength=1.0, **kw):
    """Give material m a painted surface from cabin_tex.py: its colour and the relief in a normal map."""
    a, h = getattr(cabin_tex, kind)(**kw)
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = tex_image(m.name + 'Tex', a)
    nt.links.new(ta.outputs['Color'], b.inputs['Base Color'])
    if (kind, strength) not in NORMALS: NORMALS[kind, strength] = tex_image('Cabin_%s_n%d' % (kind, round(strength * 100)), cabin_tex.normal(h, strength), True)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = NORMALS[kind, strength]
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    TILE[m.name] = tile
    return m

def cabin_uv(o):
    """Box-mapped UVs in metres over each textured material's tile, from where the faces sit in the car. Wood's grain runs
    along u: across the dash, along the car elsewhere."""
    me = o.data; uvl = me.uv_layers.get('UVMap') or me.uv_layers.new(name='UVMap')
    mw = o.matrix_world; r3 = mw.to_3x3()
    tiles = [TILE.get(s.name, 1.0) if s else 1.0 for s in me.materials]; wood = [bool(s) and s.name == 'CarWalnut' for s in me.materials]
    co = [mw @ v.co for v in me.vertices]
    for p in me.polygons:
        if me.materials[p.material_index] == FACE: continue   # the dials bring their own
        n = r3 @ p.normal; ax = max(range(3), key=lambda k: abs(n[k])); k = 1 / tiles[p.material_index]
        i, j = (1, 2) if ax == 0 else (0, 2) if ax == 1 else ((1, 0) if wood[p.material_index] else (0, 1))
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]; uvl.data[li].uv = (c[i] * k, c[j] * k)

def finish_cabin(o, deg=38):
    """Smooth curved parts, keep hard edges, and let the big faces own the shading of their bevels."""
    smooth_by_angle(o, deg); cabin_uv(o)
    mod = o.modifiers.new('wn', 'WEIGHTED_NORMAL'); mod.keep_sharp = True; mod.weight = 60
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

BODY_CHROME = CHROME
CHROME = mat('CarTrimChrome', 0xD5D3CC, .24)   # the cabin's own chrome: less mirror, so it still shines in the shade
CHROME.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .55
CARPET = textured(mat('CarFloor', 0x5C4636, .95), 'carpet', .22, 1.4, col=0x5C4636)
textured(LINING, 'cloth', .11, .15, col=0xE0D0B0)
DASH_PAD = textured(mat('CarDashPad', 0x5E4231, .55), 'leather', .17, .55, col=0x6A4B38)   # dark brown leather
textured(SEAT, 'leather', .15, .5, col=0xA0633D)                                            # cognac leather
SEAT.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = .55
VINYL = textured(mat('CarDoorCard', 0x8C5433, .6), 'leather', .17, .5, col=0x955A37)
INSERT = textured(mat('CarSeatWool', 0x9C4A36, .95), 'plaid', .17, 1.0)                       # the seats' and doors' plaid wool
WALNUT = textured(mat('CarWalnut', 0x7E4C2B, .3), 'walnut', .5, .25, col=0x9A6039, dark=0x54321E)
MATR = mat('CarMat', 0x2E2A28, .85)
BAKELITE = mat('CarBakelite', 0xEDD9B0, .28)
FACE = mat('GaugeFace', 0xF1E4C0, .5)
NEEDLE = mat('GaugeNeedle', 0xD2482A, .4)
TICK = mat('GaugeTick', 0x2A2220, .6)
BINN = mat('CarBinnacle', 0x352A25, .5)
DIAL = mat('RadioDial', 0xE8C27A, .4)
VISOR = textured(mat('CarVisor', 0xC4B899, .9), 'cloth', .11, .15, col=0xCDBD9A)
DOME = mat('DomeLens', 0xF4EBD2, .3)
BRASS = mat('CarKeyBrass', 0xC09A48, .35)
BRASS.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .6
STITCH = mat('CarStitch', 0xEADBB8, .8)        # cream thread on the leather
PIPING = mat('CarPiping', 0xE2CFA6, .6)        # cream piping round the seats
RUBBER = mat('CarPedalRubber', 0x1A1817, .95)
WEB = mat('CarBeltWeb', 0x4A4038, .9)

# ---------------------------------------------------------------- shapes
def frame_at(c, look):
    """A frame at c whose local +Z points at `look` and +Y stays as near up as it can."""
    d = (Vector(look) - Vector(c)).normalized()
    return Matrix.Translation(c) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()

def placed(objs, M):
    for o in objs: o.matrix_world = M @ o.matrix_world
    return objs

def face_y(z):
    return FACE0[0] + (z - FACE0[1]) / (FACE1[1] - FACE0[1]) * (FACE1[0] - FACE0[0])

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

def pivot(name, M, parent):
    e = empty(name, (0, 0, 0)); e.matrix_world = M; parent_keep(e, parent); return e

def hang(o, piv):
    """o was built in piv's own frame: put it there and keep it under the pivot."""
    bpy.context.view_layer.update()
    o.matrix_world = piv.matrix_world @ o.matrix_world
    parent_keep(o, piv)
    return o

def euler_m(c, rot=(0, 0, 0)):
    return Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()

def soft(name, size, c, m, r=.02, res=.02, fn=None, rot=(0, 0, 0), arc=4):
    """An upholstered block: a box whose every edge and corner is a true round of radius r, meshed finely enough for fn(p)
    -> p (local, metres) to shape it. res: one spacing, or one per axis."""
    half = [s / 2 for s in size]; r = min(r, *half); res = res if isinstance(res, tuple) else (res,) * 3
    axes = []
    for h_, q in zip(half, res):
        i = h_ - r; k = max(1, math.ceil(2 * i / q)) if i > 1e-6 else 0
        mids = [-i + 2 * i * j / k for j in range(k + 1)] if k else [0.0]
        edge = [i + r * math.tan(math.radians(45 * j / arc)) for j in range(1, arc + 1)]
        axes.append([-e for e in reversed(edge)] + mids + edge)
    inner = [h_ - r for h_ in half]; ids, vs, fs = {}, [], []
    def vid(key):
        if key not in ids:
            p = Vector(axes[a][key[a]] for a in range(3)); q = Vector(max(-inner[a], min(inner[a], p[a])) for a in range(3))
            p = q + (p - q).normalized() * r
            ids[key] = len(vs); vs.append(tuple(fn(p) if fn else p))
        return ids[key]
    for a in range(3):
        u, w = (a + 1) % 3, (a + 2) % 3
        for end in (0, len(axes[a]) - 1):
            for i in range(len(axes[u]) - 1):
                for j in range(len(axes[w]) - 1):
                    f = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        key = [0, 0, 0]; key[a] = end; key[u] = i + di; key[w] = j + dj; f.append(vid(tuple(key)))
                    fs.append(tuple(f) if end else tuple(reversed(f)))
    o = mesh(name, vs, fs, m); o.matrix_world = euler_m(c, rot)
    return o

def loft(name, loops, m):
    """A closed skin through equal-length closed loops of points, its two ends capped."""
    n = len(loops[0]); vs = [tuple(p) for lp in loops for p in lp]; fs = [tuple(range(n)), tuple(range(len(vs) - n, len(vs)))]
    for a in range(len(loops) - 1):
        for k in range(n): fs.append((a * n + k, a * n + (k + 1) % n, (a + 1) * n + (k + 1) % n, (a + 1) * n + k))
    return mesh(name, vs, fs, m)

def flow(pts, sub=6, closed=False):
    """A smooth line through pts (Catmull-Rom)."""
    P = [Vector(p) for p in pts]; n = len(P); out = []
    for i in range(n if closed else n - 1):
        g_ = (lambda k: P[k % n]) if closed else (lambda k: P[max(0, min(n - 1, k))])
        a, b, c, d = g_(i - 1), g_(i), g_(i + 1), g_(i + 2)
        for s in range(sub):
            t = s / sub; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out if closed else out + [P[-1]]

def tube(name, pts, r, m, seg=8, closed=False):
    """A round cord along pts; r a radius, or fn(t 0..1) -> radius. Open ends are domed."""
    P = [Vector(p) for p in pts]; n = len(P); R = r if callable(r) else (lambda t: r)
    T = [((P[(i + 1) % n] - P[i - 1]) if closed or 0 < i < n - 1 else (P[1] - P[0]) if i == 0 else (P[-1] - P[-2])).normalized() for i in range(n)]
    u = T[0].orthogonal().normalized(); rows = []
    for i in range(n):
        u = (u - T[i] * u.dot(T[i])).normalized(); w = T[i].cross(u); q = R(i / max(1, n - 1))
        rows.append([P[i] + (u * math.cos(k / seg * math.tau) + w * math.sin(k / seg * math.tau)) * q for k in range(seg)])
    if closed:   # carry the first ring round to the last, turned back by however far the frame twisted on the way
        base = (rows[0][0] - P[0]).normalized(); d = [((v - P[-1]).normalized() - base).length for v in rows[-1]]; tw = d.index(min(d))
        vs = [tuple(v) for q in rows for v in q]; fs = []
        for i in range(n):
            j = (i + 1) % n; o_ = tw if j == 0 else 0
            for k in range(seg):
                a, b = i * seg + (k + o_) % seg, i * seg + (k + 1 + o_) % seg
                fs.append((a, b, j * seg + (k + 1) % seg, j * seg + k))
        return mesh(name, vs, fs, m)
    def dome(i, s):
        q = R(0 if i == 0 else 1); c = P[i]
        return [[c + (v - c) * math.cos(a) + T[i] * s * q * math.sin(a) for v in rows[i]] for a in (math.radians(40), math.radians(75))]
    return loft(name, list(reversed(dome(0, -1))) + rows + dome(n - 1, 1), m)

def plate(name, size, c, m, r=.01, rot=(0, 0, 0), bev=.002, steps=5):
    """A flat panel facing local -Y with rounded corners: size (across X, thick Y, up Z), edges eased by bev."""
    w, d, h = size
    pts = rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], r, steps)
    o = loft(name, [[(x, y, z) for (x, z) in pts] for y in (-d / 2, d / 2)], m)
    if bev: bevel(o, bev, seg=2, angle=40)
    o.matrix_world = euler_m(c, rot)
    return o

def ring_path(w, h, r, steps=5):
    return rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], r, steps)

def pillow(f, p=2.2):
    """Across one pleat (f 0..1): 0 in the seams, 1 along its back."""
    return 1 - abs(2 * (f - math.floor(f)) - 1) ** p

def ease(t): t = max(0., min(1., t)); return t * t * (3 - 2 * t)

def strap(name, a, b, w, t, m, n):
    """A flat band (seat belt webbing) from a to b, `w` wide, `t` thick, its flat face toward n."""
    a, b = Vector(a), Vector(b); Z = (b - a).normalized(); X = Vector(n).cross(Z).normalized(); Y = Z.cross(X)
    o = box(name, (w, t, (b - a).length), (0, 0, 0), m)
    o.matrix_world = Matrix.Translation((a + b) / 2) @ Matrix((X, Y, Z)).transposed().to_4x4()
    return o

# ---------------------------------------------------------------- the tub: a footwell and floor inside the lower body
# Narrower behind the doors, so the rear wheel wells (inner face x .66) stay closed.
for (x, y0, y1) in ((.78, -.70, .56), (.62, -1.70, -.69)):   # they overlap: cuts that only met left a wall across the floor
    c = box('TubCut', (2 * x, y1 - y0, BELT + .2 - FLOOR), (0, (y0 + y1) / 2, (FLOOR + BELT + .2) / 2), None)
    boolean(body, c); kill(c)
# the cargo bay behind the rear bench, back to the tail door's frame (BAY_Y), under a 5 cm deck that carries the rear glass
BAY_Y = -1.765
c = box('BayCut', (1.24, -1.69 - BAY_Y, BELT - .05 - FLOOR), (0, (BAY_Y - 1.69) / 2, (FLOOR + BELT - .05) / 2), None)
boolean(body, c); kill(c)
def in_tub(c, n): return abs(c.x) < .785 and BAY_Y - .005 < c.y < .565 and FLOOR - .01 < c.z < BELT + .01
def tub_paint():   # build_car.py calls it again after its last cut into the body: a cut mixes up the material slots
    paint(body, [(CARPET, lambda c, n: n.z > .9 and abs(c.z - FLOOR) < .01 and in_tub(c, n)), (INT, lambda c, n: in_tub(c, n) and not (n.z > .9 and c.z > BELT - .004 and (abs(c.x) > .74 or c.y < GB[2] + .02)))])
tub_paint()
# carpet laid over the floor, up the toe board and the firewall, and over the gearbox tunnel
cabin.append(box('Carpet', (1.55, 1.25, .006), (0, -.07, FLOOR + .003), CARPET))
cabin.append(box('CarpetRear', (1.23, .99, .006), (0, -1.193, FLOOR + .003), CARPET))
cabin.append(box('ToeBoard', (1.55, .2, .012), (0, .49, FLOOR + .06), CARPET, rot=(math.radians(48), 0, 0)))
cabin.append(box('Firewall', (1.55, .012, .32), (0, .551, .58), CARPET))
tun = [(.155 * math.copysign(abs(math.cos(a)) ** .55, math.cos(a)), .1 * math.sin(a) ** .6) for a in (math.pi * k / 18 for k in range(19))]
cabin.append(loft('Tunnel', [[(x, y, FLOOR + .002 + z * k) for (x, z) in tun] for (y, k) in ((-.68, .6), (-.6, .95), (-.4, 1), (0, 1), (.4, 1.04), (.545, 1.12))], CARPET))
# rubber mats: a raised border, a ribbed field, a heel pad on the driver's
for x in (DRV - .03, -DRV + .03):
    def ribs(p):
        q = Vector((p.x, p.y, p.z))
        if p.z > 0:
            e = min(.205 - abs(p.x), .245 - abs(p.y))
            q.z += .004 * ease(1 - abs(e - .012) / .012) + (.003 * pillow((p.x + .18) / .024, 4) if e > .03 else 0)
        return q
    cabin.append(soft('FloorMat', (.41, .49, .012), (x, .18, FLOOR + .012), MATR, r=.005, res=(.0045, .06, .02), fn=ribs, arc=2))

# ---------------------------------------------------------------- dash
def dash_y(x): return .035 * ease((abs(x) - .69) / .05) ** 2     # the ends curl away toward the doors
XS = [-.738 + 1.476 * k / 72 for k in range(73)]
sec = rounded([(FACE0[0], FACE0[1]), (.56, .74), (.56, FACE1[1]), (FACE1[0], FACE1[1])], .022, 5)
dash = loft('Dash', [[(x, min(.56, y + dash_y(x)), z) for (y, z) in sec] for x in XS], PAINT)
cabin.append(dash)
# the padded top: a fat leather roll along the front edge that swells into a brow over the dials. The brow's underside stays
# clear of the driver's sight line to the tops of the bezels.
def brow(x): return ease(1 - (abs(x - DRV) - .17) / .16)
def pad_loop(x):
    b = brow(x); e = max(0., (abs(x) - .712) / .02); k = math.sqrt(max(.02, 1 - min(1, e) ** 2))   # rounded off at the ends
    yf, zf, r = .27 - .024 * b, 1.005 + .022 * b, .0275
    pts = [(.33, .981)] + [(yf - r * math.sin(a), zf - r * math.cos(a)) for a in (math.radians(d) for d in range(-10, 191, 15))]
    pts += [(.32, 1.0338 + .021 * b), (.36, 1.034 + .016 * b), (.41, 1.031 + .006 * b), (.445, 1.022), (.462, 1.008), (.462, .985)]
    return [(x, .36 + (y - .36) * (k * .3 + .7) , 1.0 + (z - 1.0) * k) for (y, z) in pts]
PX = [-.732, -.7295, -.725, -.719, -.712] + [-.7 + 1.4 * k / 70 for k in range(71)] + [.712, .719, .725, .7295, .732]
cabin.append(loft('DashPad', [pad_loop(x) for x in PX], DASH_PAD))
for dy, z_ in ((.028, .0005), (.036, .0008)):   # a double row of stitching just behind the roll
    cabin.append(stitch('PadStitch', [(x, .27 - .024 * brow(x) + dy, 1.0327 + .0215 * brow(x) + z_) for x in [-.7 + 1.4 * k / 60 for k in range(61)]], (0, -.05, 1), step=.012, w=.002, lift=.002))
# under the dash: a dark lip and the parcel shelf's shadow
cabin.append(box('DashLip', (1.47, .28, .02), (0, .42, .735), INT, bevel=.005))

FACE_TILT = math.atan2(FACE1[0] - FACE0[0], FACE1[1] - FACE0[1])   # rotate about X so a box's +Y lies along the face
FT_ = (-FACE_TILT, 0, 0)                                           # the same lean for a plate(), whose up is Z
def on_face(x, z, out=0.0):
    return (x, face_y(z) - out, z)

# a walnut fascia across the dash inside a chrome bead; the dials, the radio, the vents and the glovebox are set into it
FAS = (.826, .974)
FAS_C, FAS_W = sum(FAS) / 2, 1.40
fascia = plate('Fascia', (FAS_W, .012, FAS[1] - FAS[0]), on_face(0, FAS_C, .004), WALNUT, r=.03, rot=FT_, bev=.002)
cabin.append(fascia)
cabin += placed([tube('FasciaTrim', [(x, 0, z) for (x, z) in ring_path(FAS_W + .004, FAS[1] - FAS[0] + .004, .032, 8)], .0036, CHROME, seg=8, closed=True)],
                euler_m(on_face(0, FAS_C, .009), FT_))
# the binnacle: a dark padded plate round both dials, edged in chrome
BIN_C, BIN_W, BIN_H = (DRV - .004, .907), .394, .152
binn = plate('Binnacle', (BIN_W, .016, BIN_H), on_face(*BIN_C, .012), BINN, r=.045, rot=FT_, bev=.005, steps=8)
cabin.append(binn)
cabin += placed([tube('BinnacleTrim', [(x, 0, z) for (x, z) in ring_path(BIN_W + .003, BIN_H + .003, .0465, 10)], .0026, CHROME, seg=6, closed=True)],
                euler_m(on_face(*BIN_C, .0145), FT_))

SPEED_R, FUEL_R = .060, .050                                  # the dials' radii
SPEED_A0, SPEED_A1 = math.radians(225), math.radians(-45)   # 0 at the lower left, round clockwise to the lower right
FUEL_A0, FUEL_A1 = math.radians(150), math.radians(30)
# the printed faces (gauge_faces.py): speedometer on the left half of the picture, fuel gauge on the right
_gi = bpy.data.images.load(os.path.join(HERE, 'gauge_faces.png')); _gi.pack()
_gn = FACE.node_tree.nodes.new('ShaderNodeTexImage'); _gn.image = _gi
FACE.node_tree.links.new(_gn.outputs['Color'], next(n for n in FACE.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'])
def printed(name, r, half):
    """A dial's face: a flat disc with its half of the picture on it, up along +Y."""
    n = 64; vs = [(0, 0, -.0078)] + [(math.cos(k / n * math.tau) * r, math.sin(k / n * math.tau) * r, -.0078) for k in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], [(0, k + 1, (k + 1) % n + 1) for k in range(n)]); me.update()
    uv = me.uv_layers.new(name='UVMap')
    for lp in me.loops:
        x, y, _ = vs[lp.vertex_index]; uv.data[lp.index].uv = ((half + .5 + x / r / 2) / 2, .5 + y / r / 2)
    o = bpy.data.objects.new(name, me); coll().objects.link(o); me.materials.append(FACE); return o

def gauge(name, c, r, a0, half):
    """A dial facing the driver: a stepped chrome bezel, its printed face, a tapered needle resting at angle a0."""
    M = frame_at(c, EYE)
    ps = [lathe(name + 'Cup', (0, 0, 0), (0, 0, 1), [(-.05, 0), (-.05, r * 1.15), (-.012, r * 1.17), (-.012, 0)], TICK, seg=64),
          printed(name + 'Face', r, half),
          # an outer roll, a groove, a dark shadow ring and a thin inner lip down to the face
          lathe(name + 'Bezel', (0, 0, 0), (0, 0, 1), [(-.012, r * 1.16), (0, r * 1.18), (.005, r * 1.17), (.0085, r * 1.135), (.009, r * 1.10), (.0072, r * 1.075),
                                                        (.0072, r * 1.06), (.0055, r * 1.045), (.003, r * 1.03), (.003, r * 1.0), (-.012, r * 1.0), (-.012, r * 1.16)], CHROME, seg=64),
          lathe(name + 'Lip', (0, 0, 0), (0, 0, 1), [(-.0085, r * .965), (.0025, r * .995), (.0025, r * 1.01), (-.0085, r * 1.01), (-.0085, r * .965)], TICK, seg=64)]
    ps.append(lathe(name + 'Cap', (0, 0, -.003), (0, 0, 1), [(-.004, 0), (-.004, r * .15), (.001, r * .145), (.003, r * .11), (.0034, r * .07), (.0045, r * .055), (.005, 0)], CHROME, seg=28))
    cabin.extend(placed(ps, M))
    hole = placed([turned('Hole', (0, 0, -.052), (0, 0, .06), [(0, r * 1.165), (1, r * 1.165)], None, seg=64)], M)[0]
    for o in (binn, fascia, dash):   # a round pocket through the plate, the wood and the steel: the dial faces the eye more steeply
        boolean(o, hole)             # than the dash leans, so without it the dash's face cut across the top of the dial
    kill(hole)
    piv = pivot('Needle' + name, M @ Matrix.Translation((0, 0, -.0045)) @ Matrix.Rotation(a0 - math.pi / 2, 4, 'Z'), root)
    nd = mesh(name + 'NeedleMesh', [(sx * w * r, y * r, z) for (w, y) in ((.038, -.26), (.05, 0), (.02, .86)) for sx in (-1, 1) for z in (-.0007, .0007)],
              [(0, 1, 3, 2), (8, 10, 11, 9)] + [f for q in (0, 4) for f in ((q, q + 4, q + 5, q + 1), (q + 2, q + 3, q + 7, q + 6), (q, q + 2, q + 6, q + 4), (q + 1, q + 5, q + 7, q + 3))], NEEDLE)
    hang(join(name + 'Needle', [nd]), piv)
# set wide apart and high under the brow, so the wheel's boss hides neither; low enough that the brow never hides the top of a bezel
SPEED_C = (DRV - .098, face_y(.897) - .022, .897)
FUEL_C = (DRV + .098, face_y(.897) - .022, .897)
gauge('Speed', SPEED_C, SPEED_R, SPEED_A0, 0)
gauge('Fuel', FUEL_C, FUEL_R, FUEL_A0, 1)

def knob(name, x, z, out, r, L, m, ribs=0):
    """A turned dash knob standing `out` off the face: a rounded crown, a chrome collar, fine ribs round its skirt."""
    a, d = Vector(on_face(x, z, out)), Vector((0, -math.cos(FACE_TILT), math.sin(FACE_TILT)))
    ps = [lathe(name + 'Collar', a, d, [(0, 0), (0, r * 1.25), (.003, r * 1.2), (.004, 0)], CHROME, seg=24),
          lathe(name, a, d, [(.003, 0), (.003, r), (L * .7, r * .94), (L * .9, r * .82), (L, r * .55), (L * 1.02, 0)], m, seg=24)]
    u = d.orthogonal().normalized(); w = d.cross(u)
    for k in range(ribs):
        t = math.tau * k / ribs; p = u * math.cos(t) + w * math.sin(t)
        ps.append(tube(name + 'Rib', [a + d * .005 + p * r * .99, a + d * L * .66 + p * r * .95], .0009, m, seg=4))
    return ps

# radio in the middle: a chrome surround, an amber tuning window with its scale and red pointer, five piano keys, two cream knobs
cabin.append(plate('Radio', (.262, .02, .082), on_face(0, .871, .014), CHROME, r=.016, rot=FT_, bev=.004))
cabin.append(plate('RadioFace', (.244, .008, .066), on_face(0, .871, .023), BINN, r=.011, rot=FT_, bev=.0015))
cabin.append(plate('RadioFrame', (.146, .005, .031), on_face(0, .884, .0275), CHROME, r=.006, rot=FT_, bev=.0012))
cabin.append(plate('RadioDial', (.138, .005, .023), on_face(0, .884, .0285), DIAL, r=.004, rot=FT_, bev=0))
for k in range(13):
    cabin.append(box('DialMark', (.0014, .0012, .008 if k % 3 == 0 else .0045), on_face(-.06 + k * .01, .889, .0312), TICK, rot=FT_))
cabin.append(box('DialPointer', (.0022, .0014, .02), on_face(.021, .884, .0318), NEEDLE, rot=FT_))
for k in range(5):
    cabin.append(plate('RadioKey', (.024, .012, .014), on_face(-.056 + k * .028, .8545, .029), BAKELITE, r=.003, rot=FT_, bev=.0018))
for x in (-.1, .1):
    cabin += knob('RadioKnob', x, .871, .026, .0165, .022, BAKELITE, ribs=20)
# centre vent over the radio: a dark slot with four chrome louvres in a chrome frame
cabin.append(plate('VentC', (.226, .01, .043), on_face(0, .9435, .009), TICK, r=.014, rot=FT_, bev=.001))
cabin += placed([tube('VentFrame', [(x, 0, z) for (x, z) in ring_path(.228, .045, .015, 6)], .0032, CHROME, seg=8, closed=True)], euler_m(on_face(0, .9435, .014), FT_))
for k in range(4):
    cabin.append(plate('Louvre', (.212, .0022, .011), on_face(0, .9285 + k * .01, .016), CHROME, r=.001, rot=(-FACE_TILT + .75, 0, 0), bev=.0008, steps=1))
# round eyeball vents at the dash's ends
D_ = (0, -math.cos(FACE_TILT), math.sin(FACE_TILT))
for x in (-.635, .635):
    c = on_face(x, .9, .008)
    cabin.append(lathe('VentRing', c, D_, [(0, 0), (0, .05), (.006, .0495), (.0095, .046), (.0085, .042), (.002, .039), (.001, 0)], CHROME, seg=36))
    cabin.append(lathe('VentBall', c, D_, [(.0015, 0), (.0015, .038), (.012, .034), (.017, .029), (.0175, .027), (.011, .025), (.0105, 0)], BINN, seg=36))
    for k in (-1, 0, 1):
        cabin.append(plate('VentVane', (2 * math.sqrt(.0245 ** 2 - (k * .012) ** 2), .002, .008), on_face(x, .901 + k * .012, .021), CHROME, r=.001, rot=(-FACE_TILT + .5, 0, 0), bev=.0006, steps=1))
# a row of toggle switches under the radio, cream pull knobs either side, the ignition right of the column
for k in range(4):
    x = -.075 + k * .05; a = Vector(on_face(x, .79, 0)); up = .009 if k % 2 else -.009
    cabin.append(lathe('SwitchBase', a, D_, [(0, 0), (0, .0125), (.003, .012), (.004, .0085), (.009, .0075), (.0095, 0)], CHROME, seg=18))
    cabin.append(tube('Toggle', [a + Vector((0, -.006, 0)), a + Vector((0, -.028, up))], lambda t: .0026 + .0022 * t, CHROME, seg=10))
for x in (-.17, .17):
    cabin.append(turned('PullStem', on_face(x, .79, 0), on_face(x, .79, .02), [(0, .004), (1, .004)], CHROME, seg=10))
    cabin += knob('PullKnob', x, .79, .014, .0135, .02, BAKELITE)
IG = (DRV + .16, .79)
cabin.append(lathe('Ignition', on_face(*IG), D_, [(0, 0), (0, .02), (.004, .0195), (.006, .0155), (.013, .014), (.014, .012), (.012, 0)], CHROME, seg=24))
cabin.append(box('KeyBlade', (.006, .03, .012), on_face(IG[0], IG[1], .025), BRASS, rot=(FACE_TILT - math.pi / 2, 0, 0)))
cabin.append(plate('KeyHead', (.027, .004, .024), on_face(IG[0], IG[1] - .002, .046), BRASS, r=.009, rot=FT_, bev=.0012))
cabin.append(tube('KeyRing', [Vector(on_face(IG[0], IG[1] - .02, .046)) + Vector((math.cos(a) * .011, 0, math.sin(a) * .011)) for a in (math.tau * k / 16 for k in range(16))], .0011, CHROME, seg=5, closed=True))
cabin.append(strap('KeyFob', on_face(IG[0], IG[1] - .029, .046), on_face(IG[0] + .003, IG[1] - .068, .046), .017, .003, SEAT, (0, -1, 0)))
# glovebox on the passenger side: a walnut door in a dark shut line, a chrome lock and pull
GB_X, GB_Z = (.205, .565), (.842, .958)
cx, cz = (GB_X[0] + GB_X[1]) / 2, (GB_Z[0] + GB_Z[1]) / 2; gw, gh = GB_X[1] - GB_X[0], GB_Z[1] - GB_Z[0]
cabin.append(plate('GloveSeam', (gw + .007, .004, gh + .007), on_face(cx, cz, .0095), TICK, r=.021, rot=FT_, bev=0))
cabin.append(plate('Glovebox', (gw, .012, gh), on_face(cx, cz, .012), WALNUT, r=.018, rot=FT_, bev=.003))
cabin.append(plate('GlovePlate', (.082, .005, .022), on_face(cx, GB_Z[1] - .029, .0195), CHROME, r=.0105, rot=FT_, bev=.0015))
cabin.append(plate('GloveLatch', (.034, .009, .011), on_face(cx - .014, GB_Z[1] - .029, .024), CHROME, r=.005, rot=FT_, bev=.002))
cabin.append(lathe('GloveLock', on_face(cx + .024, GB_Z[1] - .029, .021), D_, [(0, 0), (0, .0065), (.004, .006), (.0045, 0)], CHROME, seg=16))
cabin.append(box('GloveSlot', (.0014, .002, .007), on_face(cx + .024, GB_Z[1] - .029, .0252), TICK, rot=FT_))
cabin.append(tube('ChromeStrip', [on_face(x, .757, .001 - dash_y(x)) for x in XS[2:-2]], .0036, CHROME, seg=8))

# ---------------------------------------------------------------- steering wheel, column, stalk
N = Vector((0, -math.cos(TILT), math.sin(TILT)))       # the column axis, toward the driver
SW = pivot('SteerWheel', frame_at(WC, WC + N), root)
def rim_loop(a):   # shallow finger grips along the back of the rim, none where the spokes meet it
    u = Vector((math.cos(a), math.sin(a), 0)); lp = []
    for k in range(16):
        t = k / 16 * math.tau; back = max(0., -math.sin(t)); q = RIM_T - .0016 * back * (.5 + .5 * math.cos(a * 40))
        lp.append(tuple(u * (RIM_R + math.cos(t) * q) + Vector((0, 0, math.sin(t) * q))))
    return lp
RS = 200; loops = [rim_loop(k / RS * math.tau) for k in range(RS)]
wp = [mesh('Rim', [p for lp in loops for p in lp], [(a * 16 + k, a * 16 + (k + 1) % 16, (a + 1) % RS * 16 + (k + 1) % 16, (a + 1) % RS * 16 + k) for a in range(RS) for k in range(16)], BAKELITE),
      lathe('Hub', (0, 0, 0), (0, 0, 1), [(-.06, 0), (-.06, .028), (-.03, .032), (-.012, .039), (.004, .0415), (.011, .040), (.013, .036), (.013, 0)], CHROME, seg=40),
      lathe('Horn', (0, 0, 0), (0, 0, 1), [(.01, 0), (.01, .035), (.017, .0345), (.024, .031), (.029, .025), (.031, .0195), (.031, 0)], BAKELITE, seg=40),
      torus('HornRing', .0345, .0022, (0, 0, .014), PAINT, seg=40, ring=6),
      lathe('Badge', (0, 0, 0), (0, 0, 1), [(.029, 0), (.029, .0185), (.0325, .018), (.034, .012), (.0345, 0)], STRAP, seg=32),
      torus('BadgeRing', .0185, .0018, (0, 0, .032), BRASS, seg=32, ring=6)]
for a in (0, math.pi, -math.pi / 2):   # three banjo spokes, three wires each, at nine, three and six o'clock, dished toward the hub
    u = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-u.y, u.x, 0)); zz = Vector((0, 0, 1))
    for o in (-.011, 0, .011):
        wp.append(tube('Spoke', flow([u * .034 + s * o * .75 - zz * .006, u * .09 + s * o * .9 - zz * .005, u * (RIM_R - RIM_T * .6) + s * o], 5), .0027, CHROME, seg=8))
    wp.append(soft('SpokeClamp', (.012, .036, .013), u * (RIM_R - RIM_T - .003), CHROME, r=.004, res=.02, rot=(0, 0, a), arc=2))
# the horn's half ring, under the hub so it never crosses the dials
hr = [(math.cos(a) * .112, math.sin(a) * .112, .007) for a in (math.radians(180 + 180 * k / 36) for k in range(37))]
wp.append(tube('HornRing2', hr, .0034, CHROME, seg=8))
# a little brass pine on the badge
for k, (y0, w_, h_) in enumerate(((-.0085, .0092, .0085), (-.003, .0074, .008), (.0025, .0052, .0078))):
    wp.append(mesh('BadgePine', [(-w_, y0, .0342), (w_, y0, .0342), (0, y0 + h_, .0342), (-w_, y0, .0356 + k * .0002), (w_, y0, .0356 + k * .0002), (0, y0 + h_, .0356 + k * .0002)],
                   [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], BRASS))
wp.append(box('BadgeTrunk', (.0028, .005, .0016), (0, -.0105, .0348), BRASS))
hang(finish_cabin(join('SteerWheelMesh', wp)), SW)
cabin.append(turned('Column', tuple(WC - N * .05), tuple(WC - N * .44), [(0, .026), (.7, .03), (1, .034)], INT, seg=24))
cabin.append(lathe('Shroud', WC - N * .075, -N, [(0, 0), (0, .042), (.004, .047), (.02, .05), (.09, .051), (.12, .047), (.128, .04), (.128, 0)], DASH_PAD, seg=32))
cabin.append(lathe('ShroudRing', WC - N * .075, -N, [(-.001, .036), (-.003, .044), (.002, .0485), (.006, .049), (.006, .036)], CHROME, seg=32))
def stalk(name, st, sx):
    return [tube(name, flow([st, st + Vector((sx * .06, .004, .002)), st + Vector((sx * .125, .02, -.01))], 6), .0045, CHROME, seg=8),
            tube(name + 'Knob', [st + Vector((sx * .118, .0187, -.0088)), st + Vector((sx * .142, .0225, -.0128))], .0082, BAKELITE, seg=12),
            turned(name + 'Boot', tuple(st - Vector((sx * .006, 0, 0))), tuple(st + Vector((sx * .02, .002, .001))), [(0, .013), (.6, .011), (1, .007)], DASH_PAD, seg=12)]
# the indicator stalk, on its own pivot at the column (TurnStalk): the game flicks it up for right, down for left
st0 = WC - N * .13 + Vector((-.045, 0, 0))
TS = pivot('TurnStalk', Matrix.Translation(st0), root)
o = finish_cabin(join('TurnStalkMesh', stalk('Stalk', st0, -1))); parent_keep(o, TS)
cabin += stalk('WiperStalk', WC - N * .13 + Vector((.045, 0, 0)), 1)

# ---------------------------------------------------------------- seats
# Bucket seats: a cognac leather shell with raised bolsters, a pleated plaid centre let into it with cream piping round the
# edge, a shaped back, a headrest close on its posts, chrome runners, a recline lever and a map pocket behind.
BASE_ROT, BACK_ROT = (math.radians(4), 0, 0), (math.radians(-14), 0, 0)
def seat_base(p):
    q = p.copy(); u, w = p.x / .25, p.y / .25
    if p.z > 0: q.z += .024 * ease((abs(u) - .55) / .3) - .012 * ease((.72 - abs(u)) / .2) - .016 * ease((w - .45) / .55)   # bolsters, the well, the front rolls over
    q.x *= 1 - .05 * ease((w - .2) / .8)
    return q
def seat_back(p):
    q = p.copy(); w = p.z / .3
    q.x *= 1 - .16 * ease((w - .1) / .9)                                   # narrower at the shoulders
    if p.y > 0: q.y += .034 * ease((abs(p.x) / .25 - .55) / .3) * ease((.95 - w) / .5) - .010 * ease((.72 - abs(p.x) / .25) / .2) + .012 * math.exp(-((w + .45) / .35) ** 2)
    return q
def pleated(w_, n, h_, along):   # n pleats across local X, their backs h_ high on the side facing `along`
    ax, sg = along
    def fn(p):
        q = p.copy()
        if p[ax] * sg > 0:
            q[ax] += sg * h_ * (pillow((p.x + w_ / 2) / w_ * n) - .4)
        return q
    return fn
def cord(name, w_, h_, r, plane, fn=None):
    """Piping round a w_ x h_ cushion centre. plane(x, y) -> local point."""
    return tube(name, [plane(x, y) for (x, y) in rounded_dense(w_, h_, r)], .0042, PIPING, seg=8, closed=True)
def rounded_dense(w_, h_, r, step=.02):
    P = [Vector(p) for p in ring_path(w_, h_, r, 6)]; out = []
    for a, b in zip(P, P[1:] + P[:1]):
        k = max(1, int((b - a).length / step)); out += [tuple(a.lerp(b, i / k)) for i in range(k)]
    return out
for x in (DRV, -DRV):
    out = -1 if x < 0 else 1                     # toward the door
    cabin.append(soft('SeatFrame', (.40, .42, .07), (x, -.30, FLOOR + .045), DARK, r=.012, res=.2, arc=2))
    for rx in (-.16, .16):
        cabin.append(soft('SeatRunner', (.026, .56, .016), (x + rx, -.27, FLOOR + .014), CHROME, r=.004, res=.3, arc=2))
    MB = euler_m((x, -.30, FLOOR + .13), BASE_ROT)
    ps = [soft('SeatBase', (.50, .50, .13), (0, 0, 0), SEAT, r=.045, res=.022, fn=seat_base, arc=5),
          soft('SeatCentre', (.325, .43, .05), (0, -.015, .049), INSERT, r=.018, res=(.0055, .03, .03), fn=pleated(.325, 5, .015, (2, 1)), arc=3)]
    ps.append(cord('SeatPiping', .334, .438, .03, lambda a, b: (a, b - .015, .0635)))
    ps.append(tube('SeatWelt', [seat_base(Vector((a, b, .02))) for (a, b) in rounded_dense(.503, .503, .05)], .004, PIPING, seg=8, closed=True))
    cabin.extend(placed(ps, MB))
    MK = euler_m((x, -.59, FLOOR + .43), BACK_ROT)
    ps = [soft('SeatBack', (.50, .13, .60), (0, 0, 0), SEAT, r=.05, res=.022, fn=seat_back, arc=5)]
    centre = pleated(.30, 5, .014, (1, 1))
    def back_centre(p):
        q = centre(p); w = (p.z - .02) / .3; q.x *= 1 - .16 * ease((w - .1) / .9); q.y += .012 * math.exp(-((w + .45) / .35) ** 2); return q
    ps.append(soft('BackCentre', (.31, .04, .40), (0, .046, -.02), INSERT, r=.016, res=(.0055, .03, .03), fn=back_centre, arc=3))
    ps.append(cord('BackPiping', .318, .408, .03, lambda a, b: (a * (1 - .16 * ease(((b - .02) / .3 - .1) / .9)), .0605 + .012 * math.exp(-(((b - .02) / .3 + .45) / .35) ** 2), b - .02)))
    ps.append(stitch('BackStitchTop', [(-.15, .0565, .222), (.15, .0565, .222)], (0, 1, .1), lift=.003, w=.002))
    ps.append(soft('BackPocket', (.34, .022, .22), (0, -.068, -.10), DASH_PAD, r=.01, res=.03, fn=lambda p: Vector((p.x, p.y - .014 * ease((p.z + .02) / .1), p.z)), arc=3))
    ps.append(tube('PocketWelt', flow([(-.166, -.078, .008), (-.08, -.092, .004), (.08, -.092, .004), (.166, -.078, .008)], 6), .0045, SEAT, seg=8))
    cabin.extend(placed(ps, MK))
    hr_ = lambda p: Vector((p.x * (1 - .14 * ease((p.z + .02) / .1)), p.y + .008 * (1 - (p.x / .14) ** 2), p.z))
    cabin.append(soft('Headrest', (.28, .095, .15), (x, -.705, 1.237), SEAT, r=.036, res=.022, fn=hr_, rot=(math.radians(-6), 0, 0), arc=5))
    cabin += placed([tube('HeadrestPiping', [hr_(Vector((a, .034, b))) + Vector((0, .006, 0)) for (a, b) in rounded_dense(.235, .105, .035)], .0034, PIPING, seg=6, closed=True)], euler_m((x, -.705, 1.237), (math.radians(-6), 0, 0)))
    for sx in (-1, 1):
        cabin.append(turned('HeadrestPost', (x + sx * .06, -.705, 1.19), (x + sx * .06, -.685, 1.09), [(0, .006), (1, .006)], CHROME, seg=12))
    lv0 = Vector((x + out * .235, -.16, FLOOR + .06))
    cabin.append(tube('ReclineLever', flow([lv0, lv0 + Vector((out * .024, .03, 0)), lv0 + Vector((out * .03, .13, -.005))], 5), .0055, CHROME, seg=8))
    cabin.append(tube('ReclineKnob', [lv0 + Vector((out * .03, .12, -.005)), lv0 + Vector((out * .03, .155, -.006))], .0105, BAKELITE, seg=12))
    # the belt: webbing down the door pillar from a chrome D-ring, its buckle on a stalk by the console
    top, low = (out * .70, -.50, 1.30), (out * .71, -.60, FLOOR + .14)
    cabin.append(strap('Belt', top, low, .045, .003, WEB, (-out, 0, 0)))
    cabin.append(torus('BeltRing', .024, .004, top, CHROME, rot=(0, math.pi / 2, 0), seg=24, ring=8))
    cabin.append(lathe('BeltAnchor', (out * .708, top[1], top[2] + .03), (-out, 0, 0), [(-.012, 0), (-.012, .017), (.004, .015), (.008, .009), (.009, 0)], DASH_PAD, seg=20))
    cabin.append(soft('BeltTongue', (.009, .036, .052), (out * .705, -.585, .74), CHROME, r=.004, res=.1, arc=2))
    bk = (x - out * .262, -.47, FLOOR + .2)
    cabin.append(turned('BuckleStalk', (bk[0], bk[1] - .03, FLOOR + .06), bk, [(0, .012), (1, .01)], DARK, seg=12))
    cabin.append(soft('Buckle', (.02, .034, .065), (bk[0], bk[1], bk[2] + .03), DARK, r=.007, res=.1, arc=3))
    cabin.append(soft('BuckleButton', (.014, .02, .012), (bk[0], bk[1], bk[2] + .06), STRAP, r=.003, res=.1, arc=2))
# the rear bench: one leather shell, two pleated plaid seats either side of a plain middle, piped like the front
REAR_BACK_ROT = (math.radians(-10), 0, 0)
cabin.append(soft('RearSeatFrame', (1.16, .42, .08), (0, -1.14, FLOOR + .045), DARK, r=.012, res=.4, arc=2))
MB, MK = euler_m((0, -1.14, FLOOR + .13)), euler_m((0, -1.45, FLOOR + .41), REAR_BACK_ROT)
def bench_base(p):
    q = p.copy()
    if p.z > 0: q.z -= .010 * max(ease((.17 - abs(abs(p.x) - .32)) / .04), 0) + .014 * ease((p.y / .24 - .45) / .55)
    return q
ps = [soft('RearBase', (1.19, .48, .13), (0, 0, 0), SEAT, r=.045, res=.025, fn=bench_base, arc=5)]
pk = [soft('RearBack', (1.19, .13, .56), (0, 0, 0), SEAT, r=.045, res=.03, arc=5)]
for sc in (-.32, .32):
    ps.append(soft('RearCentre', (.38, .40, .05), (sc, -.01, .047), INSERT, r=.018, res=(.0065, .03, .03), fn=pleated(.38, 6, .015, (2, 1)), arc=3))
    ps.append(cord('RearPiping', .389, .409, .03, lambda a, b, sc=sc: (sc + a, b - .01, .0625)))
    pk.append(soft('RearBackCentre', (.38, .04, .38), (sc, .056, -.015), INSERT, r=.016, res=(.0065, .03, .03), fn=pleated(.38, 6, .014, (1, 1)), arc=3))
    pk.append(cord('RearBackPiping', .389, .389, .03, lambda a, b, sc=sc: (sc + a, .0665, b - .015)))
pk.append(tube('RearTopPiping', [(-.555, .045, .267), (.555, .045, .267)], .0042, PIPING, seg=8))
pk.append(stitch('RearBackStitchTop', [(-.54, .065, .212), (.54, .065, .212)], (0, 1, 0), lift=.003, w=.002))
cabin.extend(placed(ps, MB)); cabin.extend(placed(pk, MK))
# two belt buckles poking up between the cushion and the back
for bx in (-.05, .05):
    cabin.append(strap('RearBeltStub', (bx, -1.36, FLOOR + .16), (bx, -1.33, FLOOR + .245), .03, .004, WEB, (0, 1, 0)))
    cabin.append(soft('RearBuckle', (.028, .016, .05), (bx, -1.33, FLOOR + .27), CHROME, r=.005, res=.1, arc=2))
# a folded wool blanket: three layers with round folds, a cream stripe and a fringe
BLANKET = textured(mat('CarBlanket', 0x3E6B55, .95), 'cloth', .1, .8, col=0x49654F)
wob = lambda s, x0=0: (lambda p: Vector((p.x, p.y, p.z + .004 * math.sin((p.x + x0) * 13 + s) * math.cos(p.y * 11 + s) - .010 * ease((abs(p.x + x0) / .25 - .6) / .4))))
bl = [soft('Blanket', (.48 - k * .012, .34 - k * .01, .019), (0, k * .003, k * .0165), BLANKET, r=.0085, res=.03, fn=wob(k), arc=3) for k in range(3)]
bl += [soft('BlanketStripe', (.022, .325, .0195), (sx, .006, .0342), PIPING, r=.0085, res=.03, fn=wob(2, sx), arc=3) for sx in (-.15, -.11)]
bl += [tube('BlanketFringe', [(-.228 + k * .0152, -.158, .034), (-.228 + k * .0152 + .002 * math.sin(k * 5), -.185, .026)], .0022, PIPING, seg=5) for k in range(31)]
cabin.extend(placed(bl, euler_m((.28, -1.12, FLOOR + .203), (0, 0, .25))))

# ---------------------------------------------------------------- centre console: gear lever, handbrake, cups, armrest box
GL0 = (0, .14, FLOOR + .1)
cabin.append(soft('GearBezel', (.135, .135, .012), (0, .14, FLOOR + .106), CHROME, r=.005, res=.2, arc=3))
cabin.append(turned('GearBoot', GL0, (.004, .13, FLOOR + .2), [(0, .058), (.1, .055), (.18, .046), (.25, .048), (.32, .05), (.4, .042), (.48, .036), (.55, .038), (.62, .04), (.7, .031), (.8, .024), (.9, .02), (1, .011)], DASH_PAD, seg=28))
cabin.append(turned('GearLever', GL0, (.015, .02, .86), [(0, .009), (1, .0065)], CHROME, seg=12))
GK = Vector((.016, .015, .875))
cabin.append(lathe('GearKnob', GK, (.01, -.12, 1), [(-.03, 0), (-.03, .011), (-.022, .014), (-.008, .025), (.006, .0285), (.018, .025), (.0265, .0165), (.0285, 0)], WALNUT, seg=28))
cabin.append(lathe('GearCollar', GK, (.01, -.12, 1), [(-.034, 0), (-.034, .012), (-.028, .0125), (-.027, 0)], CHROME, seg=20))
cabin.append(lathe('GearInlay', GK, (.01, -.12, 1), [(.026, 0), (.026, .0145), (.0292, .0125), (.0298, 0)], BAKELITE, seg=24))
sh = [box('ShiftMark', (.0016, .013, .0008), (dx, 0, 0), TICK) for dx in (-.0065, 0, .0065)] + [box('ShiftGate', (.0146, .0016, .0008), (0, 0, 0), TICK)]
cabin.extend(placed(sh, frame_at(GK, GK + Vector((.01, -.12, 1))) @ Matrix.Translation((0, 0, .0298))))
# the handbrake is an umbrella pull under the dash, right of the column, as on cars of her age: a floor lever between the
# seats came up through the seated keeper's coat and ran into the console
HBX, HBZ = -.13, .705
cabin.append(box('HandbrakeMount', (.06, .04, .036), (HBX, .285, .717), INT, bevel=.006))   # hung from the dash lip's underside
cabin.append(turned('HandbrakeBezel', (HBX, .27, HBZ), (HBX, .248, HBZ), [(0, .022), (.5, .02), (1, .012)], CHROME, seg=20))
cabin.append(turned('Handbrake', (HBX, .255, HBZ), (HBX, .19, HBZ), [(0, .007), (1, .007)], CHROME, seg=12))
cabin.append(tube('HandbrakeGrip', [(HBX - .042, .182, HBZ), (HBX, .182, HBZ), (HBX + .042, .182, HBZ)], .0145, DASH_PAD, seg=16))
cabin.append(turned('HandbrakeCap', (HBX, .19, HBZ), (HBX, .166, HBZ), [(0, .012), (.8, .011), (1, .007)], CHROME, seg=16))
con = soft('Console', (.2, .46, .17), (0, -.43, FLOOR + .175), VINYL, r=.022, res=.06, arc=4)
ctop = plate('ConsoleTop', (.178, .012, .15), (0, -.275, FLOOR + .262), WALNUT, r=.022, rot=(-PI2, 0, 0), bev=.002)
for cx in (-.048, .048):
    well = turned('CupCut', (cx, -.27, FLOOR + .2), (cx, -.27, FLOOR + .3), [(0, .0365), (1, .0365)], None, seg=32)
    boolean(con, well); boolean(ctop, well); kill(well)
    # a real well: a dark cup with a floor, and a rolled chrome lip
    cabin.append(lathe('CupWell', (cx, -.27, FLOOR), (0, 0, 1), [(.196, 0), (.196, .037), (.267, .037), (.267, .035), (.2, .033), (.2, 0)], TICK, seg=32))
    cabin.append(torus('CupRing', .037, .0032, (cx, -.27, FLOOR + .269), CHROME, seg=32, ring=8))
cabin += [con, ctop]
# the cup wells stay empty in the model: the game sets the thermos cup (left) and its flask (right) in them (car_thermos.gd)
empty('CupSpotL', (-.048, -.27, FLOOR + .2), root)
empty('CupSpotR', (.048, -.27, FLOOR + .2), root)
cabin.append(soft('ConsoleLid', (.208, .285, .05), (0, -.505, FLOOR + .283), SEAT, r=.02, res=.025, fn=lambda p: Vector((p.x, p.y, p.z + (.008 * (1 - (p.x / .104) ** 2) if p.z > 0 else 0))), arc=5))
cabin.append(tube('LidWelt', [(a, b - .505, FLOOR + .272) for (a, b) in rounded_dense(.211, .288, .022)], .0032, PIPING, seg=6, closed=True))
cabin.append(stitch('LidStitch', [(a, b - .505, FLOOR + .308 + .008 * (1 - (a / .104) ** 2)) for (a, b) in rounded_dense(.155, .232, .02) + rounded_dense(.155, .232, .02)[:1]], (0, 0, 1), w=.002))
cabin.append(soft('LidLatch', (.036, .01, .014), (0, -.363, FLOOR + .278), CHROME, r=.004, res=.1, arc=2))

# ---------------------------------------------------------------- pedals: ribbed rubber pads on chrome arms, a dead pedal
# Close enough under the dash that the keeper's legs (car_cockpit.gd) reach them with a bend at the knee.
PED_Y = .24
for k, x in enumerate((DRV - .12, DRV + .01, DRV + .15)):
    gas = k == 2
    w, h = (.05, .15) if gas else (.078, .072)
    c = (x, PED_Y + (.04 if gas else 0), FLOOR + (.1 if gas else .14))
    M = euler_m(c, (math.radians(-62 if gas else -22), 0, 0))
    ps = [plate('Pedal', (w, .012, h), (0, .003, 0), CHROME, r=.012, bev=.003), plate('PedalPad', (w - .008, .01, h - .008), (0, -.006, 0), RUBBER, r=.01, bev=.002)]
    n = 8 if gas else 5
    for r in range(n):
        ps.append(tube('PedalRib', [(-w * .36, -.0115, -h / 2 + .008 + (h - .016) * (r + .5) / n), (w * .36, -.0115, -h / 2 + .008 + (h - .016) * (r + .5) / n)], .0026, DARK, seg=6))
    cabin.extend(placed(ps, M))
    if gas:
        cabin.append(turned('GasHinge', (x - .02, PED_Y + .1, FLOOR + .03), (x + .02, PED_Y + .1, FLOOR + .03), [(0, .008), (1, .008)], CHROME, seg=12))
        cabin.append(tube('PedalArm', flow([(x, PED_Y + .07, FLOOR + .16), (x, PED_Y + .11, FLOOR + .22), (x, PED_Y + .12, .73)], 6), .006, CHROME, seg=8))
    else:
        cabin.append(tube('PedalArm', flow([(x, PED_Y + .012, FLOOR + .15), (x, PED_Y + .05, FLOOR + .19), (x, PED_Y + .09, .73)], 6), .007, CHROME, seg=8))
M = euler_m((DRV - .27, PED_Y - .02, FLOOR + .07), (math.radians(-50), 0, 0))
cabin.extend(placed([plate('DeadPedal', (.07, .015, .16), (0, 0, 0), DARK, r=.012, bev=.003)] +
                    [tube('PedalRib', [(-.026, -.008, -.063 + .018 * r), (.026, -.008, -.063 + .018 * r)], .0026, RUBBER, seg=6) for r in range(8)], M))

# ---------------------------------------------------------------- doors: leather cards with a padded rail, a walnut strip, a
# pleated plaid insert, a shaped armrest, a map pocket, the crank, the handle and a speaker. Forward of y .235 and above z .72
# the dash's end sits against the card, so nothing stands proud there.
for side, nm in ((-1, 'DoorL'), (1, 'DoorR')):
    xi = lambda d: side * (.755 - d)                 # d metres in from the door's inner skin
    n_in = (-side, 0, 0); RZ_ = (0, 0, -side * PI2)  # a plate()'s face turned into the cabin
    dp = [plate('DoorCard', (.79, .01, .53), (xi(.004), .02, .705), VINYL, r=.05, rot=RZ_, bev=.003),
          soft('DoorRail', (.05, .60, .07), (xi(.018), -.07, .955), DASH_PAD, r=.024, res=.04, arc=5),
          plate('DoorWood', (.585, .01, .034), (xi(.012), -.07, .892), WALNUT, r=.012, rot=RZ_, bev=.002),
          soft('DoorInsert', (.026, .575, .155), (xi(.010), -.07, .783), INSERT, r=.012, res=(.03, .0065, .03),
               fn=lambda p: Vector((p.x - side * .010 * (pillow((p.y + .2875) / .575 * 10) - .4) if p.x * side < 0 else p.x, p.y, p.z)), arc=3),
          tube('InsertPiping', [(xi(.0195), a - .07, b + .783) for (a, b) in rounded_dense(.582, .162, .016)], .0036, PIPING, seg=6, closed=True)]
    for z in (.873, .911):
        dp.append(tube('DoorBead', [(xi(.016), -.36, z), (xi(.016), .22, z)], .003, CHROME, seg=8))
    # the armrest swells toward the elbow and tucks in to a grip at the front
    dp.append(soft('Armrest', (.062, .36, .05), (xi(.034), -.14, .745), DASH_PAD, r=.022, res=.022, arc=5,
                   fn=lambda p: Vector((p.x + side * .022 * ease((p.y - .02) / .16) * (1 if p.x * side < 0 else 0), p.y, p.z + .02 * ease((p.y - .03) / .15) - (.004 * (1 - (p.y / .18) ** 2) if p.z > 0 else 0)))))
    dp.append(stitch('ArmrestStitch', [(xi(.034), -.29 + .02 * k, .7687 - .004 * (1 - ((-.15 + .02 * k) / .18) ** 2)) for k in range(9)], (0, 0, 1), w=.002, lift=.003))
    # the crank: a chrome boss, a cranked arm, a cream knob
    H = Vector((xi(.008), .16, .672)); T_ = Vector((xi(.034), .105, .622))
    dp += [lathe('CrankHub', H, n_in, [(0, 0), (0, .022), (.006, .021), (.01, .013), (.022, .012), (.025, .008), (.026, 0)], CHROME, seg=24),
           tube('CrankArm', flow([H + Vector((-side * .02, 0, 0)), H.lerp(T_, .3) + Vector((-side * .014, 0, 0)), T_], 6), lambda t: .0068 - .0018 * t, CHROME, seg=10),
           lathe('CrankKnob', T_, n_in, [(-.004, 0), (-.004, .009), (.004, .011), (.018, .0125), (.024, .010), (.027, 0)], BAKELITE, seg=20)]
    # the inside handle: a lever on an oval plate at the front of the insert
    A = Vector((xi(.022), .165, .80))
    dp += [plate('HandlePlate', (.05, .008, .036), A, CHROME, r=.0175, rot=RZ_, bev=.002),
           tube('HandleLever', flow([A + Vector((-side * .004, 0, 0)), A + Vector((-side * .02, -.008, 0)), A + Vector((-side * .021, -.05, .002)), A + Vector((-side * .014, -.095, .004))], 6), lambda t: .0065 - .001 * t, CHROME, seg=10),
           turned('LockKnob', (side * .80, -.33, .985), (side * .80, -.33, 1.03), [(0, .007), (.8, .007), (1, .004)], CHROME, seg=12)]
    # a gathered map pocket
    dp += [soft('DoorPocket', (.03, .42, .165), (xi(.012), -.14, .555), VINYL, r=.012, res=.02, arc=3,
                fn=lambda p: Vector((p.x - side * (.016 * ease((p.z + .06) / .12) * (1 - (p.y / .21) ** 4) + .0015 * math.sin(p.y * 150) * ease((p.z - .01) / .06)) * (1 if p.x * side < 0 else 0), p.y, p.z))),
           tube('PocketWelt', flow([(xi(.030), -.342, .632), (xi(.044), -.24, .636), (xi(.0455), -.14, .636), (xi(.044), -.04, .636), (xi(.030), .062, .632)], 6), .0048, PIPING, seg=8)]
    # the speaker: a chrome ring over a dark cone, concentric bars
    S_ = Vector((xi(.008), .285, .60))
    dp += [lathe('Speaker', S_, n_in, [(0, 0), (0, .066), (.005, .0655), (.008, .061), (.006, .056), (.002, .055), (.002, 0)], CHROME, seg=36),
           lathe('SpeakerCone', S_, n_in, [(.0021, 0), (.0021, .055), (.0032, .055), (.003, 0)], TICK, seg=36)]
    dp += [torus('SpeakerRib', r_, .0016, S_ + Vector((-side * .005, 0, 0)), CHROME, rot=(0, PI2, 0), seg=30, ring=5) for r_ in (.013, .023, .033, .043)]
    dp += [box('SpeakerBar', (.0025, .11, .003), S_ + Vector((-side * .0045, 0, 0)), CHROME, rot=(a, 0, 0)) for a in (0, PI2)]
    dp.append(stitch('CardStitch', [(xi(.009), .02 + a, .705 + b) for (a, b) in rounded_dense(.755, .495, .04) + rounded_dense(.755, .495, .04)[:1]], n_in, w=.002))
    o = join(nm + 'Card', dp); smooth_by_angle(o, 38); cabin_uv(o); parent_keep(o, doors[nm])

# the sides behind the doors: leather quarter panels with a plaid insert, padded sills under the windows
for sx in (-1, 1):
    RQ = (0, 0, -sx * PI2)
    cabin.append(plate('Quarter', (.94, .012, .55), (sx * .612, -1.19, .705), VINYL, r=.02, rot=RQ, bev=.003))
    cabin.append(plate('PillarLow', (.27, .012, .55), (sx * .770, -.555, .705), VINYL, r=.012, rot=RQ, bev=.003))
    cabin.append(plate('QuarterEnd', (.15, .012, .55), (sx * .698, -.692, .705), VINYL, r=.008, rot=(0, 0, math.pi), bev=.002))
    cabin.append(soft('QuarterSill', (.14, .97, .035), (sx * .672, -1.185, .992), DASH_PAD, r=.015, res=.08, arc=4))
    cabin.append(tube('QuarterBead', [(sx * .604, -1.62, .945), (sx * .604, -.73, .945)], .003, CHROME, seg=8))

# a rubber weatherstrip round each front door's opening, on the body: it closes the shut line, which let daylight in
def strip_x(z): return .757 if z < BELT else g_side(z) - t - .001
for sx in (-1, 1):
    zt_ = GH_ZT + .002; ring = [(-.396, .445), (-.396, .7), (-.396, .985), (-.396, 1.03), (-.396, 1.2), (-.396, zt_ - .02), (-.376, zt_), (-.2, zt_), (gh_front(zt_) - .02, zt_), (gh_front(zt_ - .02), zt_ - .02),
                                (gh_front(1.2), 1.2), (gh_front(1.03), 1.03)]
    cabin.append(tube('DoorStrip', [(sx * strip_x(z), y, z) for (y, z) in ring], .0095, SEAL, seg=10))

# ---------------------------------------------------------------- roof: rear-view mirror, sun visors, dome light
ROOF_IN = TOP - .045                   # the lining's underside
MROT = (math.radians(-6), 0, -.28)
cabin.append(soft('MirrorFoot', (.044, .034, .012), (0, -.05, ROOF_IN - .005), CHROME, r=.005, res=.1, arc=3))
cabin.append(tube('MirrorStem', [(0, -.05, ROOF_IN - .008), (0, -.052, ROOF_IN - .025), (0, -.06, ROOF_IN - .04)], .0055, CHROME, seg=10))
cabin.append(soft('RearMirror', (.232, .03, .068), (0, -.0705, ROOF_IN - .055), DASH_PAD, r=.0145, res=.03, rot=MROT, arc=5))
cabin.append(plate('RearMirrorGlass', (.208, .004, .051), (-.0055, -.087, ROOF_IN - .055), CHROME, r=.008, rot=MROT, bev=.001))
mv = empty('MirrorView', (-.0055, -.0895, ROOF_IN - .055), root)   # the game's live mirror picture sits here, facing the driver (local -Y)
mv.rotation_euler = MROT
for x in (DRV, -DRV):
    out = -1 if x < 0 else 1
    # padded visors: a soft pad with a piped edge and a seam, on a chrome rod that turns up into a bracket at the door end
    # and clips into a little hook by the mirror
    vz = ROOF_IN - .021
    cabin.append(soft('Visor', (.40, .165, .024), (x, -.095, vz), VISOR, r=.0115, res=.04, arc=4))
    cabin.append(tube('VisorPiping', [(x + a, b - .095, vz) for (a, b) in rounded_dense(.402, .167, .016)], .0026, DASH_PAD, seg=6, closed=True))
    cabin.append(stitch('VisorStitch', [(x + a, b - .095, vz - .012) for (a, b) in rounded_dense(.365, .13, .015) + rounded_dense(.365, .13, .015)[:1]], (0, 0, -1), m=mat('CarVisorStitch', 0x9C8E72, .9), step=.012, lift=.001))
    cabin.append(turned('VisorRod', (x - .205, -.012, vz), (x + .205, -.012, vz), [(0, .0045), (1, .0045)], CHROME, seg=10))
    cabin.append(turned('VisorRodUp', (x + out * .205, -.012, vz), (x + out * .212, -.012, ROOF_IN - .004), [(0, .0045), (1, .006)], CHROME, seg=10))
    cabin.append(soft('VisorBracket', (.034, .028, .008), (x + out * .212, -.012, ROOF_IN - .003), CHROME, r=.0035, res=.1, arc=2))
    cabin.append(soft('VisorClip', (.016, .02, .016), (x - out * .215, -.012, ROOF_IN - .007), DASH_PAD, r=.004, res=.1, arc=2))
# a road map tucked under the driver's visor strap
cabin.append(box('VisorStrap', (.022, .172, .003), (DRV + .1, -.095, ROOF_IN - .0395), mat('CarVisorStrap', 0x6E5A44, .8), bevel=.001))
for k in range(3):   # its folds
    cabin.append(box('VisorMap', (.15 - k * .004, .1, .0014), (DRV + .07, -.1 + k * .002, ROOF_IN - .0345 - k * .0015), mat('CarMap', 0xE9DDBE, .9), rot=(0, 0, .08)))
cabin.append(box('VisorMapRoad', (.004, .1, .0008), (DRV + .05, -.1, ROOF_IN - .0386), mat('CarMapRoad', 0xB0452E, .8), rot=(0, 0, .3)))
cabin.append(lathe('DomeRim', (0, -.62, ROOF_IN + .002), (0, 0, -1), [(0, 0), (0, .066), (.006, .065), (.01, .058), (.008, .054), (.004, 0)], CHROME, seg=36))
cabin.append(lathe('DomeLight', (0, -.62, ROOF_IN + .002), (0, 0, -1), [(.004, 0), (.004, .0535), (.012, .05), (.019, .036), (.0225, .018), (.0232, 0)], DOME, seg=36))
# the headliner's bows: a rolled seam across the cloth over each hoop, and leather grab handles over the doors
for y in (-.21, -.45, -.80, -1.15, -1.45):
    cabin.append(tube('LiningBow', [(-.6, y, ROOF_IN + .0005), (.6, y, ROOF_IN + .0005)], .0034, LINING, seg=8))
    cabin.append(stitch('LiningSeam', [(-.6, y + .009, ROOF_IN - .0005), (.6, y + .009, ROOF_IN - .0005)], (0, 0, -1), m=mat('CarLiningSeam', 0xA89A80, .9), step=.014, w=.002))
for sx in (-1, 1):
    gx = sx * .585
    cabin.append(tube('GrabHandle', flow([(gx, -.325, ROOF_IN - .012), (gx, -.29, ROOF_IN - .040), (gx, -.225, ROOF_IN - .047), (gx, -.16, ROOF_IN - .040), (gx, -.125, ROOF_IN - .012)], 6), lambda t: .0085 + .004 * math.sin(t * math.pi), DASH_PAD, seg=12))
    for gy in (-.33, -.12):
        cabin.append(soft('GrabPost', (.026, .036, .018), (gx, gy, ROOF_IN - .007), CHROME, r=.007, res=.1, arc=3))
# a little pine-tree air freshener on a string from the mirror's stem; the game swings it on its pivot (Freshener)
FR = pivot('Freshener', Matrix.Translation((.012, -.045, ROOF_IN - .055)), root)
tree = [(0, 0), (.016, -.018), (.007, -.018), (.022, -.036), (.009, -.036), (.027, -.054), (.004, -.054), (.004, -.062),
        (-.004, -.062), (-.004, -.054), (-.027, -.054), (-.009, -.036), (-.022, -.036), (-.007, -.018), (-.016, -.018)]
fr = [prism('FreshTree', [(y, z - .07) for (y, z) in tree], -.001, .001, mat('CarFreshener', 0x3E7A4A, .8)),
      turned('FreshString', (0, 0, 0), (0, 0, -.07), [(0, .0008), (1, .0008)], mat('CarString', 0xE0D2B0, .9), seg=4)]
fr[0].matrix_world = Matrix.Rotation(math.pi / 2, 4, 'Z') @ fr[0].matrix_world   # the tree faces the driver
hang(join('FreshenerMesh', fr), FR)

# ---------------------------------------------------------------- tell-tales: the turn arrows between the dials, the beam light over them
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
TX = (SPEED_C[0] + SPEED_R + FUEL_C[0] - FUEL_R) / 2   # in the gap between the dials, above the wheel's boss
tell('TellL', (TX - .0135, face_y(.922) - .023, .922), TURN_TELL[-1], arrow=1)
tell('TellR', (TX + .0135, face_y(.922) - .023, .922), TURN_TELL[1], arrow=-1)
tell('TellBeam', (TX, face_y(.95) - .023, .95), BEAM_TELL)

# ---------------------------------------------------------------- the cargo bay behind the rear bench (the trunk)
# Carpeted floor and side trims, a chrome scuff plate on the sill, four tie-down rings, and the keeper's snow brush lying
# along the back. TrunkSlot0..3 are where the game lays what you put in (long things lie across the car, +X).
BAYC = textured(mat('CarBayCarpet', 0x4A3A2E, .95), 'carpet', .22, 1.4, col=0x4A3A2E)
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
CHROME = BODY_CHROME   # the rest of the car's
