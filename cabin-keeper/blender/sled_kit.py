"""
Shapes and colours for build_sledcourse.py: logs with cut ends, bevelled boards, bulbs on a wire, spruce garlands, icicles, carved
figures, and snow that lies by itself on whatever looks up at the sky (`cap`). Works in the scene `SC` it is given.
"""
import bpy, bmesh, math, random
import numpy as np
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree
R = random.Random(12)
SC = None
OBJ = []
MATS = {}


def mat(name, rgb, rough=.85, glow=0, metal=0):
    name = 'SR_' + name   # its own names: never a material of the file it runs in
    if name not in MATS:
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); lin = [c ** 2.2 for c in rgb]
        b.inputs['Base Color'].default_value = (*lin, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
        b.inputs['Emission Color'].default_value = (*lin, 1); b.inputs['Emission Strength'].default_value = glow
        m.diffuse_color = (*lin, 1); m['paint'] = glow == 0 and metal == 0 and rough >= .6 and name != 'SR_Snow'; MATS[name] = m
    return MATS[name]


SNOW = mat('Snow', (.93, .95, .99), .95)
BARK = [mat('BarkA', (.36, .25, .18)), mat('BarkB', (.42, .29, .20)), mat('BarkC', (.31, .22, .17))]
CUT, RING = mat('Cut', (.80, .62, .41)), mat('CutRing', (.62, .44, .27))
PLANK = [mat('PlankA', (.52, .36, .23)), mat('PlankB', (.58, .41, .27)), mat('PlankC', (.46, .31, .20))]
RED = [mat('RedA', (.62, .17, .14), .75), mat('RedB', (.68, .20, .16), .75), mat('RedC', (.56, .14, .13), .75)]
WHITE = mat('White', (.93, .89, .80), .7)
SHINGLE = [mat('ShingleA', (.33, .27, .25)), mat('ShingleB', (.39, .31, .28)), mat('ShingleC', (.28, .24, .24))]
STONE = [mat('StoneA', (.47, .48, .52)), mat('StoneB', (.40, .41, .46)), mat('StoneC', (.54, .53, .55))]
ICE, ICE2, ICICLE = mat('Ice', (.55, .82, .97), .22, .16), mat('IceDeep', (.33, .64, .92), .22, .22), mat('Icicle', (.78, .91, .98), .12, .12)
BULBS = [mat('BulbWarm', (1, .74, .36), .4, 3.0), mat('BulbRed', (1, .32, .24), .4, 2.4), mat('BulbGreen', (.42, .90, .46), .4, 2.0), mat('BulbBlue', (.42, .70, 1), .4, 2.4)]
WIRE, ROPE, IRON = mat('Wire', (.12, .14, .12)), mat('Rope', (.82, .73, .55), .95), mat('Iron', (.20, .20, .23), .5, 0, .6)
SPRUCE = [mat('SpruceA', (.13, .28, .17)), mat('SpruceB', (.19, .36, .21))]
STRAW = [mat('StrawA', (.86, .70, .37), .95), mat('StrawB', (.76, .58, .28), .95)]
COAL, CARROT = mat('Coal', (.09, .08, .10), .6), mat('Carrot', (.93, .48, .15), .7)
CLOTH = [mat('ClothRed', (.76, .19, .17), .95), mat('ClothGreen', (.22, .45, .30), .95), mat('ClothGold', (.90, .66, .24), .95), mat('ClothBlue', (.25, .42, .66), .95), mat('ClothPlum', (.50, .25, .42), .95)]
CARVE, CARVE2 = mat('Carved', (.62, .42, .26), .7), mat('CarvedPale', (.80, .61, .41), .7)
MOSS, SHROOM = mat('Moss', (.35, .47, .22), .95), mat('Shroom', (1, .58, .26), .6, 1.1)
FLAME, EMBER, CREAM = mat('Flame', (1, .62, .20), .6, 3.5), mat('Ember', (1, .30, .10), .8, 2.5), mat('Letter', (.99, .92, .77), .7)
Z = Vector((0, 0, 1))
PAINT = bpy.data.materials.get('SR_Paint') or bpy.data.materials.new('SR_Paint'); PAINT.use_nodes = True   # every plain colour in one, off the vertices: one draw for a whole hut
if not any(n.type == 'VERTEX_COLOR' for n in PAINT.node_tree.nodes):
    _b = next(n for n in PAINT.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); _b.inputs['Roughness'].default_value = .85
    _c = PAINT.node_tree.nodes.new('ShaderNodeVertexColor'); _c.layer_name = 'Col'; PAINT.node_tree.links.new(_c.outputs[0], _b.inputs['Base Color'])


class B:
    """Gathers shapes, a material a face, in one local frame, then sets them down as one object."""
    def __init__(s): s.v, s.f, s.m, s.t = [], [], [], Matrix()

    def add(s, vs, fs, m):
        k = len(s.v); s.v += [s.t @ Vector(q) for q in vs]; s.f += [tuple(i + k for i in q) for q in fs]; s.m += list(m) if isinstance(m, list) else [m] * len(fs)

    def box(s, c, size, m, rot=(0, 0, 0), bev=.012):
        x, y, z = (a / 2 for a in size)
        if not bev:
            M = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4(); s.add([M @ Vector((x * a, y * e, z * g)) for a in (-1, 1) for e in (-1, 1) for g in (-1, 1)], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m); return
        b = min(bev, x * .6, y * .6, z * .6); vs, ix = [], {}
        for a in (-1, 1):
            for e in (-1, 1):
                for g in (-1, 1):
                    for k, q in enumerate(((x, y - b, z - b), (x - b, y, z - b), (x - b, y - b, z))): ix[a, e, g, k] = len(vs); vs.append((q[0] * a, q[1] * e, q[2] * g))
        fs = []; loop = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        for a in (-1, 1):
            fs += [[ix[a, p, q, 0] for p, q in loop], [ix[p, a, q, 1] for p, q in loop], [ix[p, q, a, 2] for p, q in loop]]
            for e in (-1, 1):
                fs += [[ix[-1, a, e, 1], ix[1, a, e, 1], ix[1, a, e, 2], ix[-1, a, e, 2]], [ix[a, -1, e, 2], ix[a, 1, e, 2], ix[a, 1, e, 0], ix[a, -1, e, 0]], [ix[a, e, -1, 0], ix[a, e, 1, 0], ix[a, e, 1, 1], ix[a, e, -1, 1]]]
                for g in (-1, 1): fs.append([ix[a, e, g, k] for k in range(3)])
        M = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4(); s.add([M @ Vector(q) for q in vs], fs, m)

    def tube(s, pts, r, m, n=10, ends=None, wob=0, seed=0):
        """A round bar along `pts`; `ends` gives its cut ends another look, `wob` makes it a real log."""
        P = [Vector(p) for p in pts]; r = list(r) if isinstance(r, (list, tuple)) else [r] * len(P); vs, fs, ms, side = [], [], [], None
        if len(r) != len(P): r = [r[0] + (r[-1] - r[0]) * i / (len(P) - 1) for i in range(len(P))]
        for i, p in enumerate(P):
            d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
            side = ((side - d * side.dot(d)) if side else d.cross(Z if abs(d.z) < .9 else Vector((1, 0, 0)))).normalized(); up = side.cross(d)
            for k in range(n):
                a = 2 * math.pi * k / n; q = r[i] * (1 + (wob * noise.noise(Vector((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, i * .55 + seed))) if wob else 0)); vs.append(p + (side * math.cos(a) + up * math.sin(a)) * q)
        for i in range(len(P) - 1):
            for k in range(n): fs.append((i * n + k, (i + 1) * n + k, (i + 1) * n + (k + 1) % n, i * n + (k + 1) % n)); ms.append(m)
        for i in (0, len(P) - 1):   # the ends: a paler face with a ring in it
            c, base, k0 = P[i], i * n, len(vs)
            if ends:
                for f in (.72, .60): vs += [c + (vs[base + k] - c) * f for k in range(n)]
                for a, b, mm in ((base, k0, ends[0]), (k0, k0 + n, ends[1])):
                    for k in range(n): fs.append((a + k, a + (k + 1) % n, b + (k + 1) % n, b + k)); ms.append(mm)
                fs.append(tuple(range(k0 + n, k0 + 2 * n))); ms.append(ends[0])
            else: fs.append(tuple(range(base, base + n))); ms.append(m)
        s.add(vs, fs, ms)

    def ring(s, c, rx, ry, r, m, n=18, k=8, a0=0, a1=2 * math.pi, up=False):
        """A hoop lying flat (or standing, `up`)."""
        s.tube([(c[0] + math.cos(a) * rx, c[1] + (0 if up else math.sin(a) * ry), c[2] + (math.sin(a) * ry if up else 0)) for a in np.linspace(a0, a1, n)], r, m, k)

    def log(s, a, b, r, k=0, n=12):
        a, b = Vector(a), Vector(b); q = max(2, int((b - a).length / .8) + 1); s.tube([a.lerp(b, i / (q - 1)) for i in range(q)], [r * (1.04 - .08 * i / (q - 1)) for i in range(q)], BARK[k % 3], n, (CUT, RING), .14, k * 3.7)

    def drift(s, a, b, r, thick=.06, seed=0):
        """Snow along the top of a log: a soft loaf that thins out before the ends."""
        a, b = Vector(a), Vector(b); n = max(4, int((b - a).length / .22)); d = (b - a).normalized(); side = d.cross(Z).normalized(); up = side.cross(d); vs = []
        for i in range(n + 1):
            t = i / n; e = min(1, min(t, 1 - t) * (b - a).length / .16 + .12) ** .5; q = a.lerp(b, .02 + .96 * t); h = thick * e * (1 + .7 * noise.noise(Vector((t * (b - a).length * 1.6, seed, 1))))
            for k in range(7): w = -1.05 + 2.1 * k / 6; vs.append(q + side * math.sin(w) * (r + .006 + h * .35) * (.6 + .4 * e) + up * (math.cos(w) * (r - .012) + h * math.cos(w * 1.45)))
        s.add(vs, [(i * 7 + k, (i + 1) * 7 + k, (i + 1) * 7 + k + 1, i * 7 + k + 1) for i in range(n) for k in range(6)], SNOW)

    def hat(s, p, r, h=.07):
        """A dab of snow on a post."""
        s.ball(Vector(p) - Z * .015, (r * 1.10, r * 1.10, h + .015), SNOW, .25, p[0], 10, 7, -.01)

    def ball(s, c, r, m, rough=0, seed=0, seg=14, rings=9, flat=None):
        r = r if isinstance(r, (list, tuple)) else (r, r, r); vs, c = [], Vector(c)
        for i in range(rings + 1):
            for k in range(seg if 0 < i < rings else 1):
                a, b = math.pi * i / rings, 2 * math.pi * k / seg; q = Vector((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a))); w = 1 + (rough * noise.noise(q * 1.6 + Vector((seed, seed * 2, 0))) if rough else 0)
                z = q.z * r[2] * w; vs.append(c + Vector((q.x * r[0] * w, q.y * r[1] * w, max(z, flat) if flat is not None else z)))
        at = lambda i, k: 0 if i == 0 else len(vs) - 1 if i == rings else 1 + (i - 1) * seg + k % seg
        fs = [tuple(dict.fromkeys((at(i, k), at(i + 1, k), at(i + 1, k + 1), at(i, k + 1)))) for i in range(rings) for k in range(seg)]; s.add(vs, fs, m)

    def rock(s, c, r, k=0, seed=0): s.ball(c, r, STONE[k % 3], .55, seed + 3.3, 9, 6)

    def cone(s, a, b, r, m, n=7): a, b = Vector(a), Vector(b); s.tube([a, a.lerp(b, .55), b], [r, r * .55, .004], m, n)

    def text(s, word, c, size, m, rot=(math.pi / 2, 0, 0)):   # flat on the board: c a few mm in front of it
        cu = bpy.data.curves.new('t', 'FONT'); cu.body = word; cu.size = size; cu.extrude = .0005; cu.align_x = cu.align_y = 'CENTER'; cu.space_character = 1.06; cu.offset = .04 * size; cu.resolution_u = 4
        o = bpy.data.objects.new('t', cu); SC.collection.objects.link(o); bpy.context.view_layer.update(); me = o.to_mesh(); M = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()
        s.add([M @ v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons], m); o.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.curves.remove(cu)

    def bulbs(s, a, b, sag=.35, gap=.42, r=.045, k0=0, colours=None):
        a, b = Vector(a), Vector(b); n = max(3, int((b - a).length / gap)); at = lambda t: a.lerp(b, t) - Z * (sag * 4 * t * (1 - t)); col = colours or BULBS; s.tube([at(i / 12) for i in range(13)], .008, WIRE, 4)
        for i in range(1, n): p = at(i / n); s.tube([p, p - Z * .05], .016, WIRE, 5); s.ball(p - Z * (.05 + r), (r, r, r * 1.35), col[(i + k0) % len(col)], seg=8, rings=5)

    def garland(s, a, b, sag=.3, r=.11):
        a, b = Vector(a), Vector(b); n = int((b - a).length / .055); at = lambda t: a.lerp(b, t) - Z * (sag * 4 * t * (1 - t))
        for i in range(n):
            p = at(i / n)
            for k in range(5): q = R.uniform(0, 6.28); s.tube([p, p + Vector((R.uniform(-.5, .5), math.cos(q), math.sin(q))) * r], [.020, .006], SPRUCE[(i + k) % 2], 3)
            if i % 9 == 4: s.ball(p + Vector((0, -r * .7, 0)), .035, CLOTH[0], seg=8, rings=5); s.ball(p + Vector((0, r * .7, 0)), .035, CLOTH[0], seg=8, rings=5)

    def remesh(s, m, voxel=.035, rounds=6, keep=.22):
        """Melts what is gathered into one carved piece."""
        me = bpy.data.meshes.new('r'); me.from_pydata(s.v, [], s.f); o = bpy.data.objects.new('r', me); SC.collection.objects.link(o)
        q = o.modifiers.new('r', 'REMESH'); q.mode = 'VOXEL'; q.voxel_size = voxel; q = o.modifiers.new('s', 'SMOOTH'); q.iterations = rounds; q = o.modifiers.new('d', 'DECIMATE'); q.ratio = keep
        bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); d = e.to_mesh(); s.v = [v.co.copy() for v in d.vertices]; s.f = [tuple(p.vertices) for p in d.polygons]; s.m = [m] * len(s.f)
        e.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(me)

    def cap(s, thick=.10, cell=.09, steep=.55, zmin=-9, skip=()):
        """Snow on whatever looks up at the sky: a height field of the piece from above, fat in the middle of a ledge, thin at its edge."""
        t = BVHTree.FromPolygons(s.v, s.f); lo = [min(v[i] for v in s.v) - cell * 2 for i in (0, 1)]; hi = [max(v[i] for v in s.v) + cell * 2 for i in (0, 1)]; top = max(v.z for v in s.v) + 1
        nx, ny = (int((hi[i] - lo[i]) / cell) + 2 for i in (0, 1)); H = np.full((nx, ny), np.nan)
        for i in range(nx):
            for j in range(ny):
                h, nrm, f, _ = t.ray_cast(Vector((lo[0] + i * cell, lo[1] + j * cell, top)), Vector((0, 0, -1)))
                if h and abs(nrm.z) > steep and h.z > zmin and s.m[f] not in skip: H[i, j] = h.z
        D = np.full(H.shape, 9.0)   # cells to the nearest edge; a step down is an edge too
        for ax in (0, 1):
            for sh in (1, -1): q = np.roll(H, sh, ax); D[np.isnan(q) | (np.nan_to_num(H - q) > cell * 1.6)] = .5
        for _ in range(5):
            for ax in (0, 1):
                for sh in (1, -1): D = np.minimum(D, np.roll(D, sh, ax) + 1)
        vs, fs, ix = [], [], {}
        for i, j in zip(*np.nonzero(~np.isnan(H))):
            d = D[i, j]; x, y = lo[0] + i * cell, lo[1] + j * cell; ix[i, j] = len(vs)
            vs.append((x, y, H[i, j] + (thick * min(1, d / 3.2) ** .5 * (.85 + .5 * noise.noise(Vector((x * 1.3, y * 1.3, 4)))) if d >= 1 else -.015)))
        for i, j in ix:
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            if all(a in ix for a in q) and max(H[a] for a in q) - min(H[a] for a in q) < cell * 2.2: fs.append(tuple(ix[a] for a in q))
        if fs: inv = s.t.inverted(); s.add([inv @ Vector(v) for v in vs], fs, SNOW)

    def done(s, name, M=None, solid=True, crease=.7):
        """One object in the world; `Set_` ones are solid in the game."""
        me = bpy.data.meshes.new(name); o0 = M.translation.copy() if M else Vector(); me.from_pydata([M @ v - o0 for v in s.v] if M else s.v, [], s.f); own = [PAINT if m['paint'] else m for m in s.m]; ms = list(dict.fromkeys(own))
        for m in ms: me.materials.append(m)
        me.polygons.foreach_set('material_index', [ms.index(m) for m in own]); col = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER'); me.color_attributes.active_color = col
        for p in me.polygons:
            for k in p.loop_indices: col.data[k].color = s.m[p.index].diffuse_color if own[p.index] is PAINT else (1, 1, 1, 1)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); k = ms.index(SNOW) if SNOW in ms else -1
        for f in bm.faces:
            f.smooth = True
            if f.material_index == k and f.normal.z < 0 and any(e.is_boundary for e in f.edges): f.normal_flip()
        for f in [f for f in bm.faces if f.material_index == k and f.normal.z < -.5 and len(f.verts) == 4 and all(not e.is_boundary for e in f.edges) and name.startswith('snowfolk') is False]: f.normal_flip()
        for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
        bm.to_mesh(me); bm.free(); me.set_sharp_from_angle(angle=crease); o = bpy.data.objects.new(('Set_' if solid else 'Air_') + name, me); SC.collection.objects.link(o); OBJ.append(o); o.location = o0
        return o
