"""
The soup kitchen for the Godot 2.0 game: the hearth cauldron on its crane, the ladle, and what floats in the soup.

  blender.exe -b --factory-startup --python build_kitchen.py -- <out_dir>

<out_dir> is normally godot/assets/models. Writes kitchen.glb. Metres, Blender Z up (Godot +Y after export), the room at -Y.
The iron and the ladle are low-poly with flat faces and a thin bevel; the colour map is baked (part colours, a little different on every
face, darker in the corners). The floating pieces are soft little lumps, vertex coloured.
Run in a live Blender (the MCP) it clears the open scene and builds there: exec it with OUT_DIR set (None: don't export).

  Item_cauldron  the pot (after Kevin's picture, 2026-12-25): sixteen flat sides of charcoal iron, a heavy lip, copper ears, a copper
                 band with rivets, a bail with a notch for the hook; and its chain and fireplace crane. Origin at the pot's middle;
                 the soup surface moves between z .01 and .07, where the pot is `INNER` wide inside (soup_pot.gd WALL has the same).
  Kitchen_ladle  the carved wooden ladle. Origin at the middle of the cup's rim, the handle rising along +Z on the -X side.
                 cooking.gd leans it out over the lip; the bail is square-shouldered so the handle clears it all the way round.
  Hearth_logs    the wood on the fire: a round log, two split ones and a branch, charred in the middle, a few faces glowing
                 (material HearthEmber, which fire.gd breathes). Origin at the middle of the two lower logs. The top one keeps to the
                 left: the cauldron hangs over the right end.
  Hearth_coals   the ash and coals under them, the same origin.
  Kitchen_block  the butcher's block by the hearth: chunky legs, a slatted shelf with two bowls, an end-grain top at z .80. Origin on the floor.
  Kitchen_board  the chopping board, held or on the block: 0.34 long down X (the handle at -X), its underside at z 0.
  Kitchen_knife  the cook's knife, lying on its side, the point at +X.
  Bit_*          one of each thing that floats, vertex coloured, origin at its middle, lying flat, about life size.
"""
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, noise
LIVE = not bpy.app.background
if LIVE:
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    OUT = globals().get('OUT_DIR')
else:
    ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    OUT = ARGS[0] if ARGS else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'models')
    bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(4)
tau = math.tau
SC = bpy.context.scene


# ---------------------------------------------------------------- mesh helpers
def obj(name, verts, faces, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me); SC.collection.objects.link(o); return o


def spline(pts, n):
    """n points along a Catmull-Rom curve through pts."""
    P = [Vector(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; out = []
    for i in range(n):
        t = i / (n - 1) * (len(P) - 3); k = min(int(t), len(P) - 4); t -= k; a, b, c, d = P[k:k + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def lathe(name, prof, seg=96, wob=0.0):
    """prof: (r, z) from the outside bottom, over the lip, to the inside bottom. wob: metres of hand-cast unevenness."""
    V, F = [], []
    for r, z in prof:
        for k in range(seg):
            a = k / seg * tau; w = wob * noise.noise(Vector((math.cos(a) * r * 9, math.sin(a) * r * 9, z * 9)))
            V.append(((r + w) * math.cos(a), (r + w) * math.sin(a), z))
    for i in range(len(prof) - 1):
        for k in range(seg): F.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    return obj(name, V, F)


def sweep(name, path, r, sides=10, square=0.0, twist=lambda t: 0.0, flat=1.0, closed=False):
    """A forged bar along path. r: radius or f(t). square 0 round .. 1 square with soft corners. twist: turns by t. flat: height over width."""
    P = [Vector(p) for p in path]; n = len(P); V, F = [], []; rf = r if callable(r) else (lambda t: r)
    T = [((P[(i + 1) % n] - P[i - 1]) if closed else (P[min(i + 1, n - 1)] - P[max(i - 1, 0)])).normalized() for i in range(n)]
    up = Vector((0, 1, 0)) if abs(T[0].y) < .9 else Vector((1, 0, 0)); N = (up - T[0] * up.dot(T[0])).normalized()
    for i in range(n):
        if i: N = (T[i - 1].rotation_difference(T[i]) @ N); N = (N - T[i] * N.dot(T[i])).normalized()
        B = T[i].cross(N); t = i / (n if closed else n - 1); tw = twist(t) * tau
        for k in range(sides):
            a = k / sides * tau; c, s = math.cos(a), math.sin(a); q = (abs(c) ** 9 + abs(s) ** 9) ** (-1 / 9)
            m = rf(t) * (1 + square * (q * .90 - 1)); u, w = c * m, s * m * flat; u, w = u * math.cos(tw) - w * math.sin(tw), u * math.sin(tw) + w * math.cos(tw)
            V.append(P[i] + N * u + B * w)
    for i in range(n if closed else n - 1):
        for k in range(sides): F.append((i * sides + k, i * sides + (k + 1) % sides, ((i + 1) % n) * sides + (k + 1) % sides, ((i + 1) % n) * sides + k))
    if not closed: F += [tuple(range(sides))[::-1], tuple((n - 1) * sides + k for k in range(sides))]
    o = obj(name, V, F); return o


def ball(name, at, r, scale=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r); bmesh.ops.scale(bm, vec=scale, verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); SC.collection.objects.link(o); return o


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.active_object; o.name = o.data.name = name; return o


IRON, COPPER, WOOD = 0x2B2733, 0x8F5E50, 0xA87848


def flat(o, h, bevel=.0016, vary=.07):
    """Flat faces, each a touch lighter or darker, with a thin bevel to catch the light."""
    me = o.data; lay = me.color_attributes.new('Tone', 'FLOAT_COLOR', 'CORNER'); c = rgb(h)
    for p in me.polygons:
        p.use_smooth = False; k = 1 + vary * random.uniform(-1, 1)
        for i in p.loop_indices: lay.data[i].color = (c[0] * k, c[1] * k, c[2] * k, 1)
    bpy.context.view_layer.objects.active = o; m = o.modifiers.new('b', 'BEVEL'); m.width = bevel; m.segments = 1; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(14)
    bpy.ops.object.modifier_apply(modifier='b')
    for p in me.polygons: p.use_smooth = False
    return o


def slab(name, outline, x0, x1):
    """A plate: an outline in y, z, pulled from x0 to x1."""
    n = len(outline); return obj(name, [(x0, y, z) for y, z in outline] + [(x1, y, z) for y, z in outline], [tuple(range(n)), tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], False)


def stud(at, to, r, h):
    """An eight-sided rivet head at `at`, facing along `to`."""
    q = Vector((0, 0, 1)).rotation_difference(Vector(to).normalized()); V, F = [], []
    for k, z in ((1, -.35), (1, .35), (.62, 1)):
        for i in range(8): a = (i + .5) / 8 * tau; V.append(Vector(at) + q @ Vector((r * k * math.cos(a), r * k * math.sin(a), h * z)))
    F = [(j * 8 + i, j * 8 + (i + 1) % 8, j * 8 + 8 + (i + 1) % 8, j * 8 + 8 + i) for j in range(2) for i in range(8)] + [tuple(range(16, 24)), tuple(range(8))]
    return obj('Stud', V, F, False)


# ---------------------------------------------------------------- the cauldron
SIDES = 16
OUTER = [(.0, -.238), (.150, -.238), (.215, -.185), (.247, -.105), (.250, -.045), (.233, .028), (.2115, .078), (.2070, .098)]
LIP = [(.2270, .104), (.2320, .128), (.2260, .155), (.1900, .157)]
INNER = [(.1865, .112), (.194, .078), (.2065, .030), (.2085, -.030), (.205, -.100), (.165, -.175), (.110, -.205), (.0, -.205)]


def cauldron():
    out = [flat(lathe('Pot', [(max(r, .0004), z) for r, z in OUTER + LIP + INNER], SIDES), IRON, .0022)]
    def rad(z): return next(r0 + (r1 - r0) * (z - z0) / (z1 - z0) for (r0, z0), (r1, z1) in zip(OUTER[1:], OUTER[2:]) if z0 <= z <= z1)
    lo, hi = -.140, -.092; band = [(rad(lo) - .004, lo), (rad(lo) + .0055, lo), (rad(-.105) + .0055, -.105), (rad(hi) + .0050, hi), (rad(hi) - .004, hi)]
    out.append(flat(lathe('Band', band, SIDES), COPPER, .0012))
    f = math.cos(math.pi / SIDES); zm = (lo + hi) / 2
    for k in range(8):   # a rivet on every other flat
        a = -math.pi / 2 + k / 8 * tau + math.pi / SIDES; d = (math.cos(a), math.sin(a), -.45); R = (rad(zm) + .0055) * f
        out.append(flat(stud((R * d[0], R * d[1], zm), d, .0155, .0110), COPPER, .0008))
    for s in (1, -1):   # copper ears over the lip, the bail's flat ends outside them, a pin through both
        out.append(flat(slab('Ear', [(-.022, .152), (.022, .152), (.027, .142), (.027, .074), (.014, .046), (-.014, .046), (-.027, .074), (-.027, .142)], s * .206, s * .2385), COPPER, .0018))
        out.append(flat(stud((s * .2590, 0, .092), (s, 0, 0), .0180, .0100), COPPER, .0010))
    arch = [(.2485, .076), (.2485, .165), (.227, .234), (.181, .286), (.115, .319), (.050, .333), (.030, .340), (.0155, .3625)]
    out.append(flat(sweep('Bail', [(x, 0, z) for x, z in arch] + [(-x, 0, z) for x, z in arch[::-1]], .0116, 8, square=.8), IRON, .0014))
    # the hook goes under the notch, across it; then two links, the upper one round the crane arm
    hook = [(0, .015, .368), (0, .014, .354), (0, .0, .345), (0, -.014, .354), (0, -.013, .372), (0, .0, .392), (0, .014, .412), (0, .013, .432), (0, .0, .4425), (0, -.014, .432), (0, -.015, .419)]
    out.append(flat(sweep('SHook', hook, .0068, 6), IRON, .0008))
    def chain(z, turned, h, w, r):
        P = [(w / 2 - r, h / 4), (w / 5, h / 2 - r), (-w / 5, h / 2 - r), (-w / 2 + r, h / 4), (-w / 2 + r, -h / 4), (-w / 5, -h / 2 + r), (w / 5, -h / 2 + r), (w / 2 - r, -h / 4)]
        return flat(sweep('Link', [(0, u, z + v) if turned else (u, 0, z + v) for u, v in P], r, 6, closed=True), IRON, .0008)
    out += [chain(.4494, False, .054, .040, .0066), chain(.4930, True, .086, .064, .0068)]
    # the crane: a square post in two wall eyes, an arm with a turned-up end, a brace
    X = .299
    def square(n, a, b, w):   # a square bar from a to b in the x-z plane
        a, b = Vector(a), Vector(b); t = (b - a).normalized(); u = Vector((-t.z, 0, t.x)) * w; v = Vector((0, w, 0)); c = [u + v, u - v, -u - v, -u + v]
        return flat(obj(n, [a + q for q in c] + [b + q for q in c], [(0, 1, 2, 3), (4, 5, 6, 7)] + [(k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k) for k in range(4)], False), IRON, .0026)
    out += [square('Post', (X, 0, -.37), (X, 0, .575), .0175), square('Arm', (X, 0, .505), (-.040, 0, .505), .0140), square('ArmTip', (-.030, 0, .498), (-.058, 0, .545), .0120), square('Brace', (X, 0, .200), (.075, 0, .500), .0115)]
    for z in (-.25, .455): out += [flat(slab('WallEye', [(y * .029, z + .022 * k) for y, k in ((-1, -.7), (-.7, -1), (.7, -1), (1, -.7), (1, .7), (.7, 1), (-.7, 1), (-1, .7))], X - .029, X + .029), COPPER, .0018), square('WallPin', (X, 0, z), (.345, 0, z), .0140)]
    out.append(flat(stud((X, 0, .582), (0, 0, 1), .0260, .0210), COPPER, .0016))
    return join(out, 'Item_cauldron')


# ---------------------------------------------------------------- the ladle
def ladle():
    R, W = .040, .0075; prof = [(.0004, -.034), (.020, -.031), (.034, -.018), (R, .0), (R - .001, .004), (R - W, .004), (.027, -.013), (.015, -.024), (.0004, -.026)]
    cup = flat(lathe('Cup', prof, 10), WOOD, .0010, .09)
    path = [(-.026, 0, -.016), (-.0335, 0, .012), (-.0325, 0, .060), (-.030, 0, .150), (-.030, 0, .262), (-.030, 0, .270), (-.030, 0, .282)]
    k = {0: .0165, 1: .0150, 2: .0135, 3: .0142, 4: .0160, 5: .0176, 6: .0120}
    return join([cup, flat(sweep('Handle', path, lambda t: k[round(t * 6)], 8), WOOD, .0012, .09)], 'Kitchen_ladle')


# ---------------------------------------------------------------- the wood on the fire
def material(name, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = rough
    c = m.node_tree.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; m.node_tree.links.new(c.outputs[0], b.inputs['Base Color']); return m


def tinted(name, V, F, cols, slots, mats):
    """Flat faces, one colour and one material each."""
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F); me.update(); lay = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    for m in mats: me.materials.append(m)
    for p, c, k in zip(me.polygons, cols, slots):
        p.material_index = k; p.use_smooth = False
        for i in p.loop_indices: lay.data[i].color = tuple(c[:3]) + (1.0,)
    me.color_attributes.active_color = lay; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); SC.collection.objects.link(o); return o


def painted_mesh(name, V, F, C, slots, mats, M=Matrix()):
    """Smooth, a colour at every vertex (its alpha how hot it glows: shaders/hearth.gdshader), a material each face."""
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(M @ v) for v in V], [], F); me.update(); lay = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    for m in mats: me.materials.append(m)
    for p, k in zip(me.polygons, slots):
        p.material_index = k; p.use_smooth = True
        for i in p.loop_indices: c = tuple(C[me.loops[i].vertex_index]); lay.data[i].color = c[:3] + (c[4] if len(c) > 4 else 0.0,)
    me.color_attributes.active_color = lay; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for e in bm.edges: e.smooth = not e.is_manifold or e.calc_face_angle(0) < math.radians(42)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); SC.collection.objects.link(o); return o


def billet(at, length, r, yaw, tilt, roll, seed, mats, split=0.0, burn=(0.0, .16), bend=.012):
    """Firewood along X: a round in its bark, or (`split`, the angle left of the round) a split piece with two pale, fibrous faces. The bark is
    long plates with furrows between; it chars where the fire has it (`burn`: where along it, how wide), and glows in the cracks there."""
    N, R, o = 72, 60, seed * 7.31
    pith = Vector((0, 0)) if not split else Vector((0, -r * .52)); half = split / 2
    def rim(a):   # out from the middle at `a`: how far, and is it bark
        d = Vector((math.cos(a), math.sin(a)))
        b = d.dot(-pith); q = r * (1.0 if not split else 1.12); far = b * -1 + math.sqrt(max(0, b * b - pith.length_squared + q * q))
        if not split: return far, 1.0
        best = far
        for sgn in (-1, 1):   # the two split faces run from the pith
            n = Vector((math.cos(half), -math.sin(half) )) if sgn > 0 else Vector((-math.cos(half), -math.sin(half)))
            k = d.dot(n)
            if k > 1e-4: best = min(best, (pith.dot(n)) / k if pith.dot(n) > 0 else 1e-3)
        return best, 1.0 if best >= far - 1e-6 else 0.0
    BARK, LIT, FUR = rgb(0x5B3F2D), rgb(0x8A6548), rgb(0x2C1D15); PALE, WARM, FIB = rgb(0xDDB47C), rgb(0xC08D52), rgb(0x9A693A); CHAR, GREY = rgb(0x17110F), rgb(0x5A524D)
    V, F, C, slots, heat = [], [], [], [], []
    def shade(c, x, v):   # charred where it burns, ash-grey on the edges
        t = math.exp(-((x / length - burn[0]) / burn[1]) ** 2) * 1.5 + nz(v, 14, o) * .55 - .18; t = min(1, max(0, t))
        g = max(0, nz(v, 46, o + 5)) * .9 * t; return mixc(mixc(c, CHAR, t ** .8), GREY, g), t
    for i in range(R + 1):
        f = i / R; x = (f - .5) * length; end = min(f, 1 - f) * R; trim = 1 - .05 * max(0, 1 - end) ** 2
        for k in range(N):
            a = k / N * tau; far, skin = rim(a); d = Vector((math.cos(a), math.sin(a))); u = Vector((x, d.x * far, d.y * far))
            if skin:
                w = a * 18 / tau + nz(Vector((x * 2.2, math.cos(a), math.sin(a))), 1.6, o) * 2.6; pl = abs((w + math.floor(x * 9 + nz(u, 3, o) + (math.floor(w) % 3) * .4) * .37) % 1.0 - .5) * 2   # plates, staggered along it
                ridge = min(1, max(0, (1 - pl) * 2.6)); q = 1 + (ridge - .75) * .10 + nz(u, 22, o) * .035
                c = mixc(FUR, mixc(BARK, LIT, .5 + nz(u, 30, o) * 1.1), ridge)
            else:
                q = 1 + nz(Vector((x * .12, u.y, u.z)), 60, o) * .05; c = mixc(mixc(PALE, WARM, .45 + nz(Vector((x * .10, u.y, u.z)), 70, o) * 1.3), FIB, max(0, nz(Vector((x * .05, u.y, u.z)), 130, o)) * .9)
            sag = math.sin(f * math.pi) * bend; v = Vector((x, d.x * far * q * trim, d.y * far * q * trim + sag)); c, t = shade(c, x, v); V.append(v); heat.append(t)
            crack = abs(nz(Vector((x * .55, v.y, v.z)), 24, o + 9)); glow = max(0, 1 - crack / .10) ** 1.5 * min(1, max(0, (t - .55) / .35)); C.append(tuple(mixc(c, rgb(0x6B1E0C), glow)) [:3] + (1.0, glow))
    for i in range(R):
        for k in range(N):
            j = (k + 1) % N; q = (i * N + k, i * N + j, (i + 1) * N + j, (i + 1) * N + k); F.append(q); slots.append(0)
    for i, s in ((0, -1), (R, 1)):   # sawn ends: a lip of bark, the growth rings, a drying crack or two
        last = [i * N + k for k in range(N)]; x = V[last[0]].x; ca = [random.Random(seed + s).uniform(0, tau) + 2.3 * n for n in range(2)]
        for q in (.965, .93, .92, .84, .76, .68, .60, .52, .44, .36, .28, .20, .12):
            row = []
            for k in range(N):
                e = V[i * N + k]; v = Vector((x + s * (.0035 if q < .925 else .001), e.y * q, e.z * q)); rr = (Vector((v.y, v.z)) - pith).length / r; row.append(len(V))
                ring = .5 + .5 * math.sin(rr * 44 + nz(v, 20, o) * 1.6); c = mixc(PALE, WARM, .15 + ring * .75) if q < .925 else FUR
                if any(abs(((k / N * tau - z + math.pi) % tau) - math.pi) < .07 for z in ca) and .15 < q < .8: c = FUR
                c, t = shade(c, x * .93, v); V.append(v); C.append(c); heat.append(0)
            for k in range(N): F.append((last[k], last[(k + 1) % N], row[(k + 1) % N], row[k])); slots.append(0)
            last = row
        F.append(tuple(last)); slots.append(0)
    M = Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(tilt, 4, 'Y') @ Matrix.Rotation(roll, 4, 'X')
    return painted_mesh('Billet', V, F, C, slots, mats, M)


def grate(mats):
    """Two wrought-iron firedogs, a ball on each front post, with a bar between."""
    parts, iron = [], [rgb(h) for h in (0x2E2A2C, 0x3A3537, 0x262224)]
    def bar(path, r):
        o = sweep('bar', spline(path, 14), r, 8); q = bmesh.new(); q.from_mesh(o.data); V = [v.co.copy() for v in q.verts]; F = [tuple(v.index for v in f.verts) for f in q.faces]; q.free(); bpy.data.objects.remove(o)
        parts.append(painted_mesh('bar', V, F, [mixc(iron[0], iron[1], .5 + nz(v, 40)) for v in V], [0] * len(F), mats))
    for x in (-.165, .165):
        bar([(x, .175, -.082), (x, .172, -.045), (x, .14, -.030), (x, -.12, -.030), (x, -.185, -.030)], .0085)
        bar([(x, -.185, -.084), (x, -.186, -.02), (x, -.185, .045)], .0095); o = ball('knob', (x, -.185, .060), .019)
        V = [o.matrix_world @ v.co for v in o.data.vertices]; F = [tuple(p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o); parts.append(painted_mesh('knob', V, F, [iron[1]] * len(V), [0] * len(F), mats))
    bar([(-.165, -.185, -.004), (0, -.187, -.004), (.165, -.185, -.004)], .006)
    return parts


def hearth():
    wood, ember, ash = material('HearthWood', .92), material('HearthEmber', .9), material('HearthAsh', 1.0); W = [wood, ember]; rnd = random.Random(5)
    logs = join([billet((.015, .098, .050), .50, .069, .05, .0, .4, 1, W, burn=(.0, .22)), billet((-.02, -.095, .040), .47, .060, -.05, .0, 2.1, 2, W, burn=(.04, .17)),
                 billet((.0, .003, .030), .43, .062, .03, .0, .1, 3, W, split=2.1, burn=(.0, .26)), billet((-.012, .012, .148), .45, .066, .42, -.03, 1.95, 4, W, split=2.4, burn=(-.02, .17)),
                 billet((.055, -.005, .215), .40, .050, -.50, .06, -2.0, 5, W, split=2.2, burn=(.02, .15))], 'Hearth_logs')
    parts = []
    V, F, cols = [(0, 0, -.052)], [], []   # a low heap of ash
    for j, (k, z) in enumerate(((.35, -.054), (.7, -.064), (1, -.082))): V += [(math.cos(a) * .43 * k * rnd.uniform(.92, 1.08), math.sin(a) * .20 * k * rnd.uniform(.92, 1.08), z + rnd.uniform(-.004, .004)) for a in np.linspace(0, tau, 18, endpoint=False)]
    F += [(0, 1 + k, 1 + (k + 1) % 18) for k in range(18)] + [(1 + j * 18 + k, 1 + (j + 1) * 18 + k, 1 + (j + 1) * 18 + (k + 1) % 18, 1 + j * 18 + (k + 1) % 18) for j in range(2) for k in range(18)]
    parts.append(tinted('Ash', V, F, [mixc(rgb(0x6B625C), rgb(0x3A332F), rnd.random()) for _ in F], [0] * len(F), [ash, ember]))
    for i in range(46):   # knobbly coals, hot in the middle of the bed
        a, q = rnd.uniform(0, tau), math.sqrt(rnd.random()); x, y = math.cos(a) * q * .37, math.sin(a) * q * .165; r = rnd.uniform(.016, .032)
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r); P = [Vector((v.co.x * rnd.uniform(.8, 1.2) + x, v.co.y * rnd.uniform(.8, 1.2) + y, v.co.z * rnd.uniform(.55, .85) - .058)) for v in bm.verts]; T = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
        hot = q < rnd.uniform(.35, 1.1); parts.append(tinted('Coal', P, T, [rgb(0x241B19) if rnd.random() < .7 else rgb(0x3A2E2A) for _ in T], [1 if hot and rnd.random() < .7 else 0 for _ in T], [ash, ember]))
    parts += grate([ash, ember])
    return [logs, join(parts, 'Hearth_coals')]


# ---------------------------------------------------------------- the prep corner
def tint(o, h, vary=.05, bevel=.0022):
    """`flat`, for the parts that keep their colours in the corners (material PrepWood / PrepIron) rather than a baked map."""
    flat(o, h, bevel, vary); o.data.color_attributes['Tone'].name = 'Col'; o.data.color_attributes.active_color = o.data.color_attributes['Col']; return o


def box(at, size, h, vary=.05, bevel=.003, yaw=0):
    x, y, z = (v / 2 for v in size); V = [Vector((a * x, b * y, c * z)) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]; M = Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, 'Z')
    return tint(obj('Box', [M @ v for v in V], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], False), h, vary, bevel)


def plate(outline, z0, z1, h, bevel=.003, vary=.04):
    n = len(outline); return tint(obj('Plate', [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline], [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], False), h, vary, bevel)


def dress(parts, mat):
    for o in parts: o.data.materials.clear(); o.data.materials.append(mat)
    return parts


def prep():
    wood, iron = material('PrepWood', .75), material('PrepIron', .42); rnd = random.Random(9)
    # the board: three staves glued side by side, a neck and a round grip with a hole through it
    staves = []
    for i, h in enumerate((0xC08A52, 0xD6A468, 0xB67E48)):
        y0, y1 = -.105 + i * .07, -.035 + i * .07; c = .018
        if i == 0: out = [(-.17 + c, y0), (.17 - c, y0), (.17, y0 + c), (.17, y1), (-.17, y1), (-.17, y0 + c)]
        elif i == 2: out = [(-.17, y0), (.17, y0), (.17, y1 - c), (.17 - c, y1), (-.17 + c, y1), (-.17, y1 - c)]
        else: out = [(-.17, y0), (.17, y0), (.17, y1), (-.17, y1)]
        staves.append(plate(out, 0, .020, h, .0022))
    V, F = [], []; n = 14; ring = [(-.262 + math.cos(a) * .031, math.sin(a) * .031) for a in np.linspace(math.radians(38), math.radians(322), n)]; hole = [(-.262 + math.cos(a) * .011, math.sin(a) * .011) for a in np.linspace(math.radians(38), math.radians(322), n)]
    neck = [(-.17, .036), (-.205, .021)] + ring + [(-.205, -.021), (-.17, -.036)]; inner = [(-.17, .006), (-.225, .006)] + hole + [(-.225, -.006), (-.17, -.006)]
    m = len(neck)
    for z in (0, .020): V += [(x, y, z) for x, y in neck] + [(x, y, z) for x, y in inner]
    for k in range(m - 1): F += [(k, m + k, m + k + 1, k + 1), (2 * m + k, 2 * m + k + 1, 3 * m + k + 1, 3 * m + k), (k, k + 1, 2 * m + k + 1, 2 * m + k), (m + k, 3 * m + k, 3 * m + k + 1, m + k + 1)]
    grip = tint(obj('Grip', V, F, False), 0xC4905A, .05, .002); fill = box((-.200, 0, .010), (.062, .0125, .0196), 0xC4905A, .02, .0004)
    board = join(dress(staves + [grip, fill], wood), 'Kitchen_board')
    # the knife, on its side
    blade = plate([(-.005, .020), (.090, .019), (.135, .010), (.158, -.010), (.120, -.0185), (-.005, -.020)], .0045, .0070, 0xC9CDD6, .0011, .03); edge = plate([(-.004, -.0195), (.119, -.018), (.157, -.0098), (.154, -.007), (.117, -.0135), (-.004, -.0145)], .0050, .0066, 0xEEF1F6, .0004, .01)
    bolster = box((-.012, .002, .0058), (.014, .030, .013), 0x8E8790, .03, .002); haft = plate([(-.018, .015), (-.070, .013), (-.118, .017), (-.128, .008), (-.124, -.010), (-.110, -.013), (-.070, -.007), (-.018, -.011)], 0, .0125, 0x5A3524, .003, .06)
    pins = [stud((x, .002, .0122), (0, 0, 1), .0032, .0012) for x in (-.040, -.072, -.104)]
    for p in pins: tint(p, 0xC9A05E, .02, .0002)
    knife = join(dress([blade, edge, bolster] + pins, iron) + dress([haft], wood), 'Kitchen_knife')
    # the block
    P = []; W, D, T = .52, .44, .80
    for i in range(8):   # an end-grain top, little blocks in two woods
        for j in range(7): P.append(box((-W / 2 + (i + .5) * W / 8, -D / 2 + (j + .5) * D / 7, T - .045), (W / 8 - .0008, D / 7 - .0008, .090), (0xC9965C, 0xB07A46, 0xD6A86E, 0xBC8850)[(i * 2 + j + (i * j) % 3) % 4], .04, .0016))
    for sx in (-1, 1):
        for sy in (-1, 1): P.append(box((sx * (W / 2 - .045), sy * (D / 2 - .045), .355), (.062, .062, .710), 0x7A4E34, .06, .006))
        P.append(box((sx * (W / 2 - .045), 0, .655), (.030, D - .15, .070), 0x6A422C, .05, .003)); P.append(box((sx * (W / 2 - .045), 0, .200), (.030, D - .15, .050), 0x6A422C, .05, .003))
    for sy in (-1, 1): P.append(box((0, sy * (D / 2 - .045), .655), (W - .15, .030, .070), 0x6A422C, .05, .003))
    for k in range(5): P.append(box((0, -.146 + k * .073, .232), (W - .062, .062, .016), 0x8A5C3C, .08, .003))
    def bowl(at, r, h, c):
        o = lathe('Bowl', [(0, 0), (r * .5, 0), (r * .86, h * .45), (r, h), (r * .92, h), (r * .78, h * .5), (r * .4, h * .14), (0, h * .14)], 12); o.data.transform(Matrix.Translation(at)); return tint(o, c, .04, .0015)
    P += [bowl((-.09, .02, .240), .105, .075, 0x8FA3A6), bowl((-.09, .02, .262), .098, .075, 0xE6DCC8), bowl((.125, -.03, .240), .075, .062, 0xB4553F)]
    rail = sweep('Rail', [(W / 2 + .035, -.13, .735), (W / 2 + .035, .13, .735)], .007, 8); hooks = [box((W / 2 + .018, y, .735), (.040, .014, .014), 0x4A4048, .03, .002) for y in (-.12, .12)]
    cloth = [box((W / 2 + .046, .02, .640), (.008, .135, .190), 0xE9DFCB, .02, .002), box((W / 2 + .024, .02, .665), (.008, .135, .140), 0xE9DFCB, .02, .002), box((W / 2 + .035, .02, .741), (.030, .135, .010), 0xE9DFCB, .02, .003)]
    stripes = [box((W / 2 + .0465, .02, z), (.0082, .1356, .012), 0xB4473C, .02, .0006) for z in (.565, .588)]
    block = join(dress(P + cloth + stripes, wood) + dress([tint(rail, 0x4A4048, .03, .0004)] + hooks, iron), 'Kitchen_block')
    return [block, board, knife]


# ---------------------------------------------------------------- baked surfaces
def nodes(name, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = 0.0
    return m, nt, b


class G:
    """Short hand for shader maths."""
    def __init__(s, nt): s.nt = nt; s.co = nt.nodes.new('ShaderNodeTexCoord').outputs['Object']; s.sep = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(s.co, s.sep.inputs[0]); s.x, s.y, s.z = s.sep.outputs
    def put(s, sock, v):
        if isinstance(v, bpy.types.NodeSocket): s.nt.links.new(v, sock)
        else: sock.default_value = v
    def m(s, op, a, b=0.0, c=0.0):
        n = s.nt.nodes.new('ShaderNodeMath'); n.operation = op
        for i, v in enumerate((a, b, c)): s.put(n.inputs[i], v)
        return n.outputs[0]
    def step(s, v, lo, hi):   # smoothstep; lo may be above hi
        n = s.nt.nodes.new('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'
        flip = lo > hi
        for i, k in zip((0, 1, 2, 3, 4), (v, min(lo, hi), max(lo, hi), 1.0 if flip else 0.0, 0.0 if flip else 1.0)): s.put(n.inputs[i], k)
        return n.outputs[0]
    def noise(s, scale, detail=3.0, stretch=(1, 1, 1), at=0.0):
        mp = s.nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = stretch; mp.inputs['Location'].default_value = (at, at, at); s.nt.links.new(s.co, mp.inputs[0])
        n = s.nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; s.nt.links.new(mp.outputs[0], n.inputs['Vector']); return n.outputs[0]
    def ao(s, d):
        n = s.nt.nodes.new('ShaderNodeAmbientOcclusion'); n.inputs['Distance'].default_value = d; n.samples = 16; return next(o for o in n.outputs if o.type != 'RGBA')


def rgb(h): c = [((h >> k) & 255) / 255 for k in (16, 8, 0)]; return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1.0,)


def painted(name, rough, near):
    """The parts' own colours, a faint cloudiness, and shade where they meet."""
    m, nt, b = nodes(name, rough); g = G(nt); c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Tone'
    cloud = g.step(g.noise(16, 2), .3, .7); shade = g.m('MULTIPLY', g.m('ADD', .42, g.m('MULTIPLY', g.ao(near), .58)), g.m('ADD', .94, g.m('MULTIPLY', cloud, .12)))
    v = nt.nodes.new('ShaderNodeVectorMath'); v.operation = 'SCALE'; nt.links.new(c.outputs[0], v.inputs[0]); nt.links.new(shade, next(i for i in v.inputs if i.type == 'VALUE' and i.enabled)); nt.links.new(v.outputs[0], b.inputs['Base Color']); return m


def bake(o, mat, size, rough):
    """Unwrap o and turn its shader into a colour map."""
    o.data.materials.clear(); o.data.materials.append(mat); bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.003, area_weight=.2); bpy.ops.object.mode_set(mode='OBJECT')
    SC.render.engine = 'CYCLES'; SC.cycles.samples = 24; SC.cycles.use_denoising = False; SC.render.bake.margin = 12
    nt = mat.node_tree; maps = {}
    for kind in ('DIFFUSE',):
        im = bpy.data.images.new(mat.name + '_' + kind.title(), size, size, alpha=False); im.colorspace_settings.name = 'Non-Color' if kind == 'NORMAL' else 'sRGB'
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.nodes.active = t
        bpy.ops.object.bake(type=kind, **({'pass_filter': {'COLOR'}} if kind == 'DIFFUSE' else {})); im.pack(); maps[kind] = im
    nt.nodes.clear(); out = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], out.inputs[0])
    b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = 0.0
    c = nt.nodes.new('ShaderNodeTexImage'); c.image = maps['DIFFUSE']; nt.links.new(c.outputs[0], b.inputs['Base Color'])
    o.data.color_attributes.remove(o.data.color_attributes['Tone'])


# ---------------------------------------------------------------- what floats
def mixc(a, b, t): t = min(1, max(0, t)); return tuple(x + (y - x) * t for x, y in zip(a, b))
def nz(v, s, o=0.0): return noise.noise(Vector((v.x * s + o, v.y * s + o, v.z * s - o)))


def bit(name, o, paint):
    """Vertex colours from paint(co, normal); centred on its own middle."""
    me = o.data; o.name = me.name = 'Bit_' + name; lo = [min(v.co[i] for v in me.vertices) for i in range(3)]; hi = [max(v.co[i] for v in me.vertices) for i in range(3)]
    me.transform(Matrix.Translation([-(a + b) / 2 for a, b in zip(lo, hi)])); me.update(); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for v in me.vertices: a.data[v.index].color = tuple(paint(v.co, v.normal)[:3]) + (1.0,)
    me.color_attributes.active_color = a; me.materials.clear(); me.materials.append(BITS); return o


def chunk(size, soft, wob, seed, cuts=6):
    """A knife-cut lump: a box with worn corners, no two sides quite square."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        c = v.co * 2; n = c.normalized(); box = Vector([math.copysign(min(abs(k), 1 - soft), k) for k in c]); d = c - box
        q = box + (d.normalized() * soft if d.length > 1e-6 else d); q.x += .16 * q.y + .10 * q.z; q.y -= .12 * q.x * q.z
        v.co = Vector((q.x * size[0], q.y * size[1], q.z * size[2])) * .5; v.co += n * wob * nz(v.co, 90, seed)
    me = bpy.data.meshes.new('c'); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new('c', me); SC.collection.objects.link(o); return o


def bits():
    out = []
    R = .0175; prof = [(.0004, .0064), (.004, .0066), (.0064, .0061), (.0076, .0056), (.0100, .0062), (.0140, .0060), (.0166, .0044), (R, .0016), (R, -.0018), (.0166, -.0046), (.0138, -.0060), (.0075, -.0062), (.0004, -.0062)]
    o = lathe('c', prof, 36, .0016); OR, OD, CORE = rgb(0xF07A1C), rgb(0xC9540F), rgb(0xFFB347)
    def carrot(c, n):
        r = math.hypot(c.x, c.y); ray = .5 + .5 * math.cos(math.atan2(c.y, c.x) * 9 + nz(c, 60) * 2); k = mixc(CORE, OR, (r - .0055) / .0022)
        return mixc(mixc(k, rgb(0xFF9A3A), ray * .4 * (.008 < r < .015)), OD, (r - .0155) / .0018)
    out.append(bit('carrot', o, carrot))
    P, SKIN = rgb(0xF2D489), rgb(0x9A6A3A)
    out.append(bit('potato', chunk((.032, .029, .023), .62, .0024, 1), lambda c, n: mixc(mixc(P, rgb(0xE2B75E), .5 + nz(c, 120)), SKIN, (c.x + .0035 * nz(c, 200) - .0125) / .0018)))
    out.append(bit('turnip', chunk((.031, .028, .022), .64, .0024, 5), lambda c, n: mixc(mixc(rgb(0xF6EBDD), rgb(0xE6D3BE), .5 + nz(c, 110)), rgb(0x9A4E86), (c.y - .0085) / .0025)))
    def onion_mesh(R, W, H, span):   # a curved petal, thin at its edges
        V, F = [], []; n, m = 22, 7
        for side in (1, -1):
            for i in range(n):
                for j in range(m):
                    a = (i / (n - 1) - .5) * span; t = j / (m - 1) * 2 - 1; e = (1 - (abs(i / (n - 1) * 2 - 1)) ** 4) * (1 - t ** 4); r = R + side * W * .5 * (e + .12); h = H * t * (.35 + .65 * math.cos((i / (n - 1) - .5) * 2.6))
                    V.append((r * math.cos(a), r * math.sin(a), h + .10 * R * t * t))
        k = n * m
        for s in (0, k): F += [(s + i * m + j, s + i * m + j + 1, s + (i + 1) * m + j + 1, s + (i + 1) * m + j) for i in range(n - 1) for j in range(m - 1)]
        F += [(i * m, (i + 1) * m, k + (i + 1) * m, k + i * m) for i in range(n - 1)] + [(i * m + m - 1, k + i * m + m - 1, k + (i + 1) * m + m - 1, (i + 1) * m + m - 1) for i in range(n - 1)]
        F += [(j, k + j, k + j + 1, j + 1) for j in range(m - 1)] + [((n - 1) * m + j, (n - 1) * m + j + 1, k + (n - 1) * m + j + 1, k + (n - 1) * m + j) for j in range(m - 1)]
        return obj('c', V, F)
    out.append(bit('onion', onion_mesh(.0165, .0056, .0068, 2.6), lambda c, n: mixc(rgb(0xFFF3D2), rgb(0xD9C27A), .45 + .5 * math.sin(math.atan2(c.y, c.x + .012) * 16) * .5 + nz(c, 150) * .4)))
    # a slice down through a mushroom: cap, gills, stalk
    half = [(0, .0145), (.006, .0138), (.0115, .0108), (.0150, .0055), (.0155, .0012), (.0130, -.0014), (.0088, -.0006), (.0048, -.0012), (.0044, -.0080), (.0055, -.0135), (.0030, -.0152), (0, -.0154)]
    half = [(max(0, v.x), v.y) for v in spline([(a, b, 0) for a, b in half], 34)]; ring = half + [(-a, b) for a, b in half[-2:0:-1]]; V, F = [], []; n = len(ring)
    for z, k in ((-.0048, .86), (-.0032, 1), (.0032, 1), (.0048, .86)): V += [(x * k, (y + .001) * k, z) for x, y in ring]
    for j in range(3): F += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    for j, z, fl in ((0, -.0051, True), (3, .0051, False)):   # a ring inside each face, so the painted gills have vertices to sit on
        rows = [[j * n + i for i in range(n)]]
        for k in (.72, .45, .2): rows.append([len(V) + i for i in range(n)]); V += [(x * k, (y - .002) * k + .002, z) for x, y in ring]
        for a, b in zip(rows, rows[1:]): F += [(a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]) for i in range(n)]
        F.append(tuple(rows[-1]))
    def mush(c, n):
        rim = abs(n.z) < .6; gill = c.y < .0055 and c.y > -.0015 and abs(c.x) > .0045
        return rgb(0x8A5A38) if rim and c.y > -.001 else (mixc(rgb(0xA87850), rgb(0x7A5030), .5 + .5 * math.sin(c.x * 1500)) if gill else mixc(rgb(0xEBD6B4), rgb(0xD2B48A), .5 + nz(c, 160)))
    out.append(bit('mushroom', obj('c', V, F), mush))
    def grain(L, W, H, crease):
        o = ball('c', (0, 0, 0), 1.0)
        for v in o.data.vertices: x, y, z = v.co; k = 1 - .35 * abs(x) ** 2.5; v.co = (x * L, y * W * k, z * H * k - crease * H * math.exp(-(y / .22) ** 2) * max(0, z))
        return o
    out.append(bit('barley', grain(.0076, .0052, .0044, .45), lambda c, n: mixc(rgb(0xEBCF98), rgb(0xA87A44), math.exp(-(c.y / .0011) ** 2) * (c.z > 0) * .8 + nz(c, 200) * .3)))
    out.append(bit('oats', grain(.0094, .0072, .0028, .5), lambda c, n: mixc(rgb(0xF2DFB6), rgb(0xBF9558), math.exp(-(c.y / .0014) ** 2) * (c.z > 0) * .6 + .3 * nz(c, 260))))
    o = ball('c', (0, 0, 0), 1.0)
    for v in o.data.vertices: x, y, z = v.co; k = .62 + .38 * min(1, (x + 1) / 1.1); v.co = (x * .0074, y * .0056 * k, z * .0042 * k - .0010 * math.exp(-((x - .5) / .35) ** 2 - (y / .35) ** 2) * (z > 0))   # a kernel: fat crown, dimpled, a pale pointed root
    out.append(bit('corn', o, lambda c, n: mixc(rgb(0xFFF0B8), mixc(rgb(0xFFC928), rgb(0xF0A010), .4 + nz(c, 220)), (c.x + .0062) / .0035)))
    o = chunk((.036, .028, .019), .60, .0018, 9, 9)
    for v in o.data.vertices: v.co.z += .0011 * math.sin(v.co.x * 520 + 4 * nz(v.co, 60)) * (v.co.z > 0)   # flakes
    out.append(bit('fish', o, lambda c, n: mixc(mixc(rgb(0xFFF1E4), rgb(0xF0BFA6), .5 - .5 * math.sin(c.x * 520 + 4 * nz(c, 60))), rgb(0x8C98A0), (-c.z - .0064) / .0014)))
    # a parsley leaf: three lobed leaflets, cupped, with a stalk
    V, F = [(0, 0, 0)], []
    def lobe(a): return .0048 + .0066 * abs(math.cos(1.5 * a)) ** .6 * (1 if abs(a) < 2.3 else .35)
    n = 72
    for k in (.33, .66, 1.0): V += [(lobe((i / n - .5) * tau) * k * math.cos((i / n - .5) * tau), lobe((i / n - .5) * tau) * k * math.sin((i / n - .5) * tau), .0022 * k * k * (1 + .5 * math.sin(i / n * tau * 6)) + .0002) for i in range(n)]
    F += [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + j * n + i, 1 + (j + 1) * n + i, 1 + (j + 1) * n + (i + 1) % n, 1 + j * n + (i + 1) % n) for j in range(2) for i in range(n)]
    leaf = obj('c', V, F); only = leaf.modifiers.new('t', 'SOLIDIFY'); only.thickness = .0020; bpy.context.view_layer.objects.active = leaf; bpy.ops.object.modifier_apply(modifier='t')
    stalk = sweep('s', spline([(-.002, 0, .0003), (-.008, .0008, .0006), (-.014, .0028, .0004)], 8), .0015, 8)
    out.append(bit('herb', join([leaf, stalk], 'c'), lambda c, n: mixc(rgb(0x3E7A2A), rgb(0x86B84A), .35 + .5 * abs(math.sin(math.atan2(c.y, c.x) * 1.5 + 1.57)) * .3 + 60 * max(0, math.hypot(c.x, c.y) - .004))))
    # a bubble: a dome with a flat skirt
    out.append(bit('bubble', lathe('c', [(1.16, -.10), (1.06, .0), (1.0, .10)] + [(max(.0005, math.cos(a)), .10 + .80 * math.sin(a)) for a in np.linspace(.12, math.pi / 2, 9)], 24), lambda c, n: (1, 1, 1)))
    return out


BITS = bpy.data.materials.new('SoupBit'); BITS.use_nodes = True
_c = BITS.node_tree.nodes.new('ShaderNodeVertexColor'); _c.layer_name = 'Col'; BITS.node_tree.links.new(_c.outputs[0], next(n for n in BITS.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'])
pot, spoon, floats = cauldron(), ladle(), bits() + hearth() + prep()
bake(pot, painted('PotIron', .58, .06), 2048, .58); bake(spoon, painted('LadleWood', .72, .025), 512, .72)
print('tris', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in [pot, spoon] + floats})
if OUT:
    bpy.ops.object.select_all(action='DESELECT')
    for o in [pot, spoon] + floats: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'kitchen.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_tangents=True, export_vertex_color='ACTIVE', export_cameras=False, export_lights=False)
    print('KITCHEN_OK')
