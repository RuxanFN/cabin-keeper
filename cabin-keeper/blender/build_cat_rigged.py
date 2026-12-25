"""Biscuit (and her kittens) from the Tripo Studio export, kept as Tripo made it and skinned to one armature.

  blender -b --factory-startup --python cabin-keeper/blender/build_cat_rigged.py -- <cat|kitten> [preview_dir]
      reads blender/tripo/kitten_full.glb (the Studio download: mesh, colour, roughness and normal maps) or cat_refined.glb
      (grown-up Biscuit: her download made whole, even and cuter by refine_cat.py)
      writes godot/assets/models/<name>_tripo.glb

Biscuit's lips are cut open along her painted mouth line (fit_mouth): a `jaw` bone drops the chin, MouthPocket lines the
opening and Tongue lies in it.

Apart from that the mesh, its custom normals and all three maps go through untouched: the normal map is what paints the fur, and
smoothing, decimating or cutting the mesh without baking new maps is what made the old builds look shredded. The kitten's
head is turned to face forward here, Biscuit's in refine_cat.py. One armature, CatSkel, under Body: bones torso, head, earL/R, legFL/FR/BL/BR, their
elbows and hocks legFLLow..., tail0..6, and for Biscuit waist, chest and her wrists legFLPaw... (lower case: Godot renames bones that clash with node names), all roots. Beside it, the empties cat_rig.gd
animates as before (Cat > Body > Head > EarL..., LegFL > LegFLLow, LegFLFoot, Tail0 > Tail1 > ..., Belly,
Jaw > Tongue), and the rig moves each bone as its empty moves. The tail stays the shape Tripo made it: its bones
lie along it, and the rig measures each link's motion from that resting curve rather than from a level chain.

Her lids are part of her fur: a second colour map (material FurShut, carried by the hidden triangle ShutSkin) has the eyes
covered in the fur round them, and in its alpha how far the lids must close to cover each texel (paint_lids).
"""
import bpy, bmesh, math, os, sys, heapq
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_cat_tripo import MODELS, SRC, OUT, clear, base_image, empty, texel, find_eyes, sample_faces, color_mat, srgb_to_lin

NT = 7   # tail links
JOINT = {'F': .5, 'B': .45}   # elbow / hock height, as a share of the visible leg (paw to body underside)
ANKLE = .045                   # Biscuit's wrists and ankles: height over the floor, metres
SPINE = [('Waist', -.05), ('Chest', .05)]   # her two spine joints: how far forward of the middle (x), halfway up her back
JB = .012                      # half the blend across the joint, metres


def smooth(a, b, x):
    k = min(1.0, max(0.0, (x - a) / (b - a)))
    return k * k * (3 - 2 * k)


def import_full(path):
    bpy.ops.import_scene.gltf(filepath=path)
    ms = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    o = ms[0]
    o.data.transform(o.matrix_world); o.matrix_world = Matrix()
    for e in [x for x in bpy.context.scene.objects if x != o]: bpy.data.objects.remove(e)
    return o


def pos_graph(me, verts):
    """Adjacency over `verts` with UV-seam copies merged (Tripo splits verts along seams): {i: [(j, d)]}."""
    key = lambda i: tuple(round(c * 1e5) for c in me.vertices[i].co)
    rep = {}
    for i in range(len(me.vertices)): rep.setdefault(key(i), []).append(i)
    adj = {i: [] for i in verts}
    for e in me.edges:
        a, b = e.vertices
        if a in adj and b in adj:
            d = (me.vertices[a].co - me.vertices[b].co).length; adj[a].append((b, d)); adj[b].append((a, d))
    for same in rep.values():   # seam twins: zero-length links
        same = [i for i in same if i in adj]
        for i in same:
            for j in same:
                if i != j: adj[i].append((j, 0.0))
    return adj


def tail_line(me, tail, P, sc):
    """Geodesic distance of each tail vert from the root (the tail verts touching the body), and the smoothed centre
    line [(point, arc length)] of the tail."""
    V = me.vertices
    allv = set(range(len(V)))
    g = pos_graph(me, allv)
    ring = [i for i in tail if any(j not in tail for j, _ in g[i])]
    tg = {i: [(j, d) for j, d in g[i] if j in tail] for i in tail}
    dist = {i: 0.0 for i in ring}; hq = [(0.0, i) for i in ring]; heapq.heapify(hq)
    while hq:
        d, i = heapq.heappop(hq)
        if d > dist.get(i, 9e9): continue
        for j, w in tg[i]:
            if d + w < dist.get(j, 9e9): dist[j] = d + w; heapq.heappush(hq, (d + w, j))
    L = max(dist.values()); B = 24
    bands = [[] for _ in range(B)]
    for i, d in dist.items(): bands[min(B - 1, int(d / L * B))].append(V[i].co)
    cs = [sum(b, Vector()) / len(b) for b in bands if b]
    for _ in range(3):
        cs = [cs[0]] + [(cs[k - 1] + cs[k] * 2 + cs[k + 1]) / 4 for k in range(1, len(cs) - 1)] + [cs[-1]]
    cs[0] = sum((V[i].co for i in ring), Vector()) / len(ring)   # starts at the root ring's middle
    return dist, cs


def along(cs, s):
    acc = 0.0
    for a, b in zip(cs, cs[1:]):
        l = (b - a).length
        if acc + l >= s: return a.lerp(b, (s - acc) / max(1e-9, l))
        acc += l
    return cs[-1] + (cs[-1] - cs[-2]).normalized() * (s - acc)


def biscuit_details(bvh, eyes, head):
    """Adult Biscuit. Fit whiskers to the forward-facing mesh in metres."""
    def surface(y, z):
        hit = bvh.ray_cast(Vector((1, y, z)), Vector((-1, 0, 0)))[0]
        if hit is None:
            raise ValueError('Biscuit face landmark missed the mesh')
        return hit

    def attach(name, vertices, faces, parent, rgb):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, [], faces)
        mesh.materials.append(color_mat(name, srgb_to_lin(rgb), .45))
        uv = mesh.uv_layers.new()   # which whisker (0-5, + .5) / 6 and how far along it: biscuit_whiskers.gdshader bends them by it
        for l in mesh.loops: uv.data[l.index].uv = ((l.vertex_index // 66 + .5) / 6, 1 - l.vertex_index % 66 // 6 / 10)   # glTF turns v over
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = parent
        obj.matrix_world = Matrix.Identity(4)

    # One mesh for both fans (11 rings of 6 a whisker). Start just under the fur and taper to fine tips.
    verts, faces = [], []
    center = (eyes[0][0] + eyes[1][0]) / 2
    for side in (-1, 1):
        for k, length in [(-1, .132), (0, .158), (1, .145)]:
            root = surface(center.y + side * .034, center.z - .052 + k * .0065 - side * .002)
            for i in range(11):
                t = i / 10
                p = root + Vector((-.004 + .045*t - .095*t*t, side*length*t, (.018 + k*.029)*t - .024*t*t))
                r = .00105 * (1 - .86*t)
                start = len(verts)
                for j in range(6):
                    a = math.tau*j/6
                    verts.append(p + Vector((r*math.cos(a), 0, side*r*math.sin(a))))
                if i:
                    for j in range(6):
                        a, b = start+j, start+(j+1)%6
                        faces.append((a-6, a, b, b-6))
    attach('Whiskers', verts, faces, head, (1, .935, .80))


# The eyes, L then R, on the turned head: middle, the way the socket faces. Metres.
EYES = {'cat': [(Vector((.3279, .0274, .4380)), Vector((.974, .196, -.112)).normalized()),
                (Vector((.3279, -.0770, .4380)), Vector((.974, -.196, -.112)).normalized())],
        'kitten': [(Vector((.2880, .0270, .3130)), Vector((.93, .36, .05)).normalized()),
                   (Vector((.2925, -.1178, .3258)), Vector((.95, -.31, .05)).normalized())]}
EYE_SIZE = {'cat': .0286, 'kitten': .030}
LID_FILL = .03   # the deepest a shut lid can fill, metres (biscuit_fur.gdshader has it too)
LID_PAD = .07   # the lids start this far past the dark outline Tripo painted, in eye radii


def paint_lids(name, shut, mat, img, me, faces, bvh, samples, refined=False):
    """Lids that are part of her fur: `shut` gets the colour map with each eye covered by the fur round it, mirrored in over
    the socket's edge, and in its alpha how far her lids must close to cover that texel (.2 at the socket's edge to 1 where
    they meet; 0: not an eye). The vertex colour holds the normal a shut lid is lit with (glTF axes). `biscuit_fur.gdshader` slides the lids with it. `mat`'s own eyes get a round glint each."""
    EYE_R = EYE_SIZE[name]; W, H = img.size
    px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
    lid, glint = px.copy(), px.copy(); lid[..., 3] = 0
    mask = np.zeros((H, W), bool)
    uvd = me.uv_layers.active.data; V = me.vertices
    normals = [c.vector.copy() for c in me.corner_normals]
    fur_n = me.color_attributes.new('FurNormal', 'FLOAT_COLOR', 'CORNER')
    me.color_attributes.active_color = fur_n
    for l, q in enumerate(normals): fur_n.data[l].color = (q.x * .5 + .5, q.z * .5 + .5, -q.y * .5 + .5, 1)
    from mathutils.geometry import barycentric_transform
    for m, n in EYES[name]:
        side = n.cross(Vector((0, 0, 1))).normalized(); up = side.cross(n).normalized()
        # the painted outline: the furthest dark paint at each angle, and the ellipse round it
        ring = {}
        for q, col, _ in samples:
            d = q - m; x, y = d.dot(side) / EYE_R, d.dot(up) / EYE_R; rho = math.hypot(x, y)
            if .7 < rho < 1.35 and abs(d.dot(n)) < EYE_R and .3 * col[0] + .6 * col[1] + .1 * col[2] < .27:
                a = int(math.atan2(y, x) / math.tau % 1 * 48); ring[a] = max(ring.get(a, (0,)), (rho, x, y))
        pts = np.array([(x, y) for _, x, y in ring.values()])
        for _ in range(3):   # A x2 + B y2 + C x + D y = 1, dropping stray dark fur
            k, *_ = np.linalg.lstsq(np.column_stack((pts ** 2, pts)), np.ones(len(pts)), rcond=None)
            cx, cy = -k[2] / (2 * k[0]), -k[3] / (2 * k[1]); g = 1 + k[0] * cx * cx + k[1] * cy * cy
            rx, ry = math.sqrt(g / k[0]), math.sqrt(g / k[1])
            off = np.abs(np.hypot((pts[:, 0] - cx) / rx, (pts[:, 1] - cy) / ry) - 1)
            pts = pts[off < max(.06, np.quantile(off, .85))]
        print('  eye outline', [round(float(v), 3) for v in (cx, cy, rx, ry)], len(pts), 'points')
        m = m + (side * cx + up * cy) * EYE_R; rx += LID_PAD; ry += LID_PAD
        # shut lids are shaded as the fur round them, not as the ball under them
        near = []
        for f in faces:
            for l in f.loop_indices:
                d = V[me.loops[l].vertex_index].co - m; x, y = d.dot(side) / EYE_R, d.dot(up) / EYE_R
                rho = math.hypot(x / rx, y / ry)
                if rho < 1.7 and abs(d.dot(n)) < EYE_R: near.append((l, x, y, rho, f.area))
        # the painted eye lies in a hollow: how deep under the fur round it, for the shut lid to fill (in the alpha, 1 - depth / LID_FILL)
        lift = lambda l: (V[me.loops[l].vertex_index].co - m).dot(n)
        Q = lambda x, y: (1, x, y, x * x, y * y, x * y)
        brim = [(Q(x, y), lift(l)) for l, x, y, rho, _ in near if 1.1 < rho < 1.6]
        bulge = np.linalg.lstsq(np.array([q for q, _ in brim]), np.array([h for _, h in brim]), rcond=None)[0]
        rim = [(x, y, normals[l], a) for l, x, y, rho, a in near if rho > 1.08 and normals[l].dot(n) > .3]
        deepest = 0
        for l, x, y, rho, _ in near:
            q = sum((k * (a / ((x - u) ** 2 + (y - v) ** 2 + .12) ** 1.5) for u, v, k, a in rim), Vector()).normalized()
            q = normals[l].lerp(q, smooth(1.35, 1.0, rho)).normalized()
            deep = max(0, float(np.dot(Q(x, y), bulge)) + .003 - lift(l)) * smooth(1.15, .8, rho) if refined else 0
            deepest = max(deepest, deep)
            fur_n.data[l].color = (q.x * .5 + .5, q.z * .5 + .5, -q.y * .5 + .5, 1 - min(1, deep / LID_FILL))
        print('  socket', round(deepest * 1000, 1), 'mm deep')
        strands = np.random.default_rng(5).uniform(-1, 1, (3, 64))
        def fur_at(x, y):
            hit, _, fi, _ = bvh.ray_cast(m + (side * x + up * y) * EYE_R + n * .06, -n, .12)
            if hit is None: return None
            li = list(faces[fi].loop_indices)[:3]
            uv = barycentric_transform(hit, *[V[me.loops[l].vertex_index].co for l in li], *[uvd[l].uv.to_3d() for l in li])
            i, j = int(uv.x * W), int(uv.y * H)
            return px[max(0, j - 1):j + 2, max(0, i - 1):i + 2, :3].mean((0, 1))
        def lid_fur(x, y, top, meet):
            soft = .12 + .45 * smooth(.5, 1.0, abs(x) / rx)   # upper and lower lid melt together under the crease
            k = smooth(-soft, soft, y - meet); c, got = 0, 0
            for sg, w in ((1, k), (-1, 1 - k)):
                q = fur_at(x, sg * (top + .03 + (top - sg * y) * .55)) if w > 0 else None
                if q is not None: c = c + q * w; got += w
            if not got: return None
            # short soft hairs fanning down the lid, as Tripo painted between her eyes; none at the edge, where her own fur goes on
            s = 0
            for o, (nx, ny) in enumerate(((11, 3.4), (19, 5.2), (31, 8.0))):
                u, v = (x * (1 - .18 * y) + 3) * nx, (y + 3) * ny + o * 7.3
                h = lambda a, b: strands[o, (a * 17 + b * 31) % 64]
                a, b = int(u), int(v); fu, fv = smooth(0, 1, u - a), smooth(0, 1, v - b)
                s += ((h(a, b) * (1 - fu) + h(a + 1, b) * fu) * (1 - fv) + (h(a, b + 1) * (1 - fu) + h(a + 1, b + 1) * fu) * fv) / 2
            s *= smooth(1.0, .82, math.hypot(x / rx, y / ry))
            crease = 1 - np.array((.16, .26, .34)) * smooth(.5, 1.0, y / top) * smooth(1.0, .5, abs(x) / rx)   # tucked under the brow
            return np.clip(c / got * (1 + s * np.array((.03, .055, .075))) * crease, 0, 1)
        count = 0
        for f in faces:
            if (f.center - m).length > EYE_R * 2.2 or abs((f.center - m).dot(n)) > EYE_R: continue
            li = list(f.loop_indices)[:3]
            a, b, c = [np.array(uvd[l].uv) * (W, H) for l in li]
            P = np.array([V[me.loops[l].vertex_index].co for l in li])
            den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(den) < 1e-9: continue
            lo = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 3; hi = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 3
            for j in range(max(0, lo[1]), min(H, hi[1])):
                for i in range(max(0, lo[0]), min(W, hi[0])):
                    X, Y = i + .5, j + .5
                    w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
                    w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
                    ws = np.array((w0, w1, 1 - w0 - w1)); inside = ws.min() >= -1e-6
                    if not inside:   # a gutter of a couple of texels, for the filter and the mips
                        ws = np.clip(ws, 0, None); ws /= ws.sum()
                        if mask[j, i] or np.hypot(*(ws @ np.stack((a, b, c)) - (X, Y))) > 2.5: continue
                    d = Vector(ws @ P) - m; x, y = d.dot(side) / EYE_R, d.dot(up) / EYE_R
                    if math.hypot(x / rx, y / ry) >= 1: continue
                    top = ry * math.sqrt(1 - (x / rx) ** 2); meet = -.36 * (1 - (x / rx) ** 2)
                    col = lid_fur(x, y, top, meet)
                    if col is None: continue
                    lid[j, i, :3] = col
                    lid[j, i, 3] = .2 + .8 * ((top - y) / (top - meet) if y > meet else (top + y) / (top + meet))
                    mask[j, i] |= inside; count += 1
                    gx, gy = x + cx + .22, y + cy - .32
                    g = smooth(.185, .145, math.hypot(gx, gy))
                    if name == 'cat': g = max(g, .7 * smooth(.125, .045, math.hypot(x + cx - .20, y + cy + .30)))   # a small second one across from it
                    glint[j, i, :3] = glint[j, i, :3] * (1 - g) + np.array((1, .985, .95)) * g
        print('  lids painted: %d texels' % count)

    def copy(im, a):
        c = bpy.data.images.new(im.name + '_lids', *im.size, alpha=True); c.alpha_mode = 'CHANNEL_PACKED'
        c.colorspace_settings.name = im.colorspace_settings.name
        c.pixels.foreach_set(a.ravel()); c.pack()
        return c
    for mt, a in ((shut, lid), (mat, glint)):
        for node in mt.node_tree.nodes:
            if node.type == 'TEX_IMAGE' and node.image == img: node.image = copy(img, a)


MID = -.02483   # the middle of Biscuit's face
LIPS = [(MID + y, z) for y, z in ((-.0280, .3678), (-.0224, .3685), (-.0140, .3705), (-.0084, .3737), (-.0042, .3800), (0, .3836),
                                  (.0042, .3800), (.0084, .3737), (.0140, .3705), (.0224, .3685), (.0280, .3678))]
LIP_TILT = .5        # the lip line is followed along (1, 0, -LIP_TILT): from a little below, where the muzzle hides nothing
JAW = (.262, MID, .374)   # the hinge


def lip_v(c):
    return c.z + LIP_TILT * c.x


def lip_at(line, y):
    """Height of the lip line at y, in lip_v's measure; level past the corners."""
    if y <= line[0][0]: return line[0][1]
    for (a, va), (b, vb) in zip(line, line[1:]):
        if y <= b: return va + (vb - va) * (y - a) / (b - a)
    return line[-1][1]


def fit_mouth(me, hs):
    """Close the holes Tripo left in her throat and cheek, and cut her lips open along the painted line. The texture
    and normals of every new corner are read off the original face it lies in. Returns the lip line, its two ends, the verts of the
    lower lip's edge, all verts under the line, and where some of those go to level the lip as it opens."""
    uv0 = [l.uv.copy() for l in me.uv_layers.active.data]
    n0 = [l.vector.copy() for l in me.corner_normals]
    tris = [(tuple(f.loop_indices), [me.vertices[v].co.copy() for v in f.vertices]) for f in me.polygons]
    skin = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(f.vertices) for f in me.polygons])
    line, ends = [], []
    for y, z in LIPS:
        hit = skin.ray_cast(Vector((1, y, z)), Vector((-1, 0, 0)))[0]
        line.append((y, lip_v(hit)))
        if y in (LIPS[0][0], LIPS[-1][0]): ends.append(hit)
        print('  lip', [round(a, 4) for a in hit])
    mid = Vector((.325, JAW[1], .368))

    bm = bmesh.new(); bm.from_mesh(me)
    src = bm.faces.layers.int.new('src')
    for f in bm.faces: f[src] = f.index
    key = lambda v: tuple(round(c * 1e5) for c in v.co)

    # holes: loops of edges with one face, UV seams counted as joined
    use = {}
    for e in bm.edges:
        k = frozenset(key(v) for v in e.verts)
        use.setdefault(k, []).append(e)
    nxt = {}
    for es in use.values():
        if sum(len(e.link_faces) for e in es) == 1:
            a, b = es[0].verts
            nxt.setdefault(key(a), {})[key(b)] = b; nxt.setdefault(key(b), {})[key(a)] = a
    at = {}   # the light on each spot of her skin, over every face that meets there
    for li, ps in tris:
        for i, q in zip(li, ps): at.setdefault(tuple(round(a * 1e5) for a in q), []).append(n0[i])
    rims = {}
    done = set()
    for k0 in list(nxt):
        if k0 in done: continue
        ring, todo = [], [k0]
        while todo:
            k = todo.pop()
            if k in done: continue
            done.add(k); ring.append(k); todo.extend(nxt[k])
        pts = [Vector(k) / 1e5 for k in ring]
        c = sum(pts, Vector()) / len(pts)
        size = max((q - c).length for q in pts)
        if not in_hole(c, size): continue
        # walk it into simple loops (two holes may touch at a corner)
        left = {k: list(nxt[k]) for k in ring}; path, loops = [next((k for k in ring if len(nxt[k]) == 1), ring[0])], []
        while path:
            if not left[path[-1]]:   # a rim that stops short (a tuft crosses it there) is closed straight across
                loops.append(path[:]); break
            k = left[path[-1]].pop(); left[k].remove(path[-1])
            if k in path:
                i = path.index(k); loops.append(path[i:]); del path[i + 1:]
            else: path.append(k)
        print('  open rim', len(ring), [round(a, 3) for a in c], [len(l) for l in loops])
        for order in (l for l in loops if len(l) > 2):
            # the patch wears the fur of one face beside it, spread flat over the hole
            c = sum((Vector(k) / 1e5 for k in order), Vector()) / len(order)
            near = min(bm.faces, key=lambda f: (f.calc_center_median() - c).length + (9 if f.normal.dot(c - Vector(JAW)) < 0 else 0))
            f = bm.faces.new([bm.verts.new(Vector(k) / 1e5) for k in order]); f.normal_update()
            if f.normal.dot(near.normal) < 0: f.normal_flip()
            f[src] = -1 - near[src]
            mean = sum((sum(at[k], Vector()) for k in order), Vector()).normalized()
            for k in order: rims[k] = (sum(at[k], Vector()).normalized() + mean).normalized()
            bmesh.ops.triangulate(bm, faces=[f])
            print('  patched a hole of', len(order))

    # finer round the mouth, so the lips curve
    for _ in range(2):
        es = [e for e in bm.edges if all((v.co - mid).length < .05 and v.co.x > .27 for v in e.verts)]
        bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=False)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])

    # lay a row of verts along the lip line, then part the mesh there. Slicing at each bend first leaves the line straight
    # across every triangle.
    y0, y1 = line[0][0], line[-1][0]
    for y, _ in line:
        geo = [f for f in bm.faces if f.calc_center_median().x > .28 and (f.calc_center_median() - mid).length < .06]
        geo += list({e for f in geo for e in f.edges}) + list({v for f in geo for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geo, dist=1e-6, plane_co=(0, y, 0), plane_no=(0, 1, 0))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    g = lambda c: lip_v(c) - lip_at(line, c.y)
    near = lambda c: y0 <= c.y <= y1 and c.x > .29 and (c - mid).length < .05
    for v in bm.verts:   # verts that nearly touch the line move onto it
        if near(v.co) and abs(g(v.co)) < .0007: v.co.z -= g(v.co)
    on = {v for v in bm.verts if near(v.co) and abs(g(v.co)) < 1e-6}
    for e in list(bm.edges):
        a, b = e.verts
        if a in on or b in on or g(a.co) * g(b.co) >= 0 or not (near(a.co) and near(b.co)): continue
        lo, hi = 0.0, 1.0
        for _ in range(30):
            t = (lo + hi) / 2
            if g(a.co.lerp(b.co, t)) * g(a.co) > 0: lo = t
            else: hi = t
        p = a.co.lerp(b.co, lo)
        nv = bmesh.utils.edge_split(e, a, lo)[1]; nv.co = p; on.add(nv)
    for f in [f for f in bm.faces if len(f.verts) > 3]:
        vs = [v for v in f.verts if v in on]
        if len(vs) == 2 and not bm.edges.get(vs): bmesh.utils.face_split(f, vs[0], vs[1])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    cut = [e for e in bm.edges if all(v in on for v in e.verts) and len(e.link_faces) == 2
           and (g(e.link_faces[0].calc_center_median()) > 0) != (g(e.link_faces[1].calc_center_median()) > 0)]
    bmesh.ops.split_edges(bm, edges=cut)
    bm.verts.index_update()
    lower = {v.index for v in bm.verts if v.link_faces and all(g(f.calc_center_median()) < 0 for f in v.link_faces)}
    edge = [v.index for v in bm.verts if v.index in lower and abs(g(v.co)) < 1e-5 and near(v.co)]
    print('  lips cut along', len(cut), 'edges')

    # texture and normals from the face each corner came from
    bm.faces.index_update()
    uvs, nrm = [], []
    for f in bm.faces:
        patch = f[src] < 0
        li, ps = tris[-1 - f[src] if patch else f[src]]
        fc = sum(ps, Vector()) / 3
        for l in f.loops:
            q = l.vert.co
            if patch: q = fc + (q - f.calc_center_median()) * .25
            a, b, c = ps
            q = q - (q - a).dot((b - a).cross(c - a).normalized()) * (b - a).cross(c - a).normalized()
            ar = (b - a).cross(c - a)
            w1 = (q - a).cross(c - a).dot(ar) / ar.length_squared
            w2 = (b - a).cross(q - a).dot(ar) / ar.length_squared
            ws = [min(1.0, max(0.0, w)) for w in (1 - w1 - w2, w1, w2)]
            ws = [w / sum(ws) for w in ws]
            uvs.append(sum((uv0[i] * w for i, w in zip(li, ws)), Vector((0, 0))))
            nrm.append(rims.get(key(l.vert)) or sum((n0[i] * w for i, w in zip(li, ws)), Vector()).normalized())
    bm.to_mesh(me); bm.free()
    for i, u in enumerate(uvs): me.uv_layers.active.data[i].uv = u
    me.attributes.remove(me.attributes['src'])
    for f in me.polygons: f.use_smooth = True
    me.normals_split_custom_set(nrm); me.update()
    # Open, the peak of her lower lip (it fills the notch under her nose) would stand up like a tooth: where each vert goes
    # to level it, sliding down the chin
    y0, y1 = line[0][0], line[-1][0]
    z0, z1 = LIPS[0][1], LIPS[-1][1]
    level = {}
    for i in lower:
        c = me.vertices[i].co
        if not (y0 < c.y < y1 and c.x > .3): continue
        t = (c.y - y0) / (y1 - y0)
        want = z0 + (z1 - z0) * t - .003 * math.sin(math.pi * t)
        lip = next(a + (b - a) * (c.y - ya) / (yb - ya) for (ya, a), (yb, b) in zip(LIPS, LIPS[1:]) if c.y <= yb)
        k = smooth(.034, 0, lip - c.z) * max(0.0, lip - want)
        if k < 1e-5: continue
        hit = skin.ray_cast(Vector((1, c.y, c.z - k)), Vector((-1, 0, 0)))[0]
        level[i] = Vector((min(c.x, hit.x) if hit else c.x, c.y, c.z - k))
    return line, ends, edge, lower, level


def in_hole(c, size):
    """Her two holes: the throat, and the cheek by her left whiskers."""
    return size < .04 and c.x > .2 and ((abs(c.y + .018) < .012 and c.z < .35) or (abs(c.y - .022) < .02 and .36 < c.z < .4))


def jaw_w(line, c):
    """How much of the jaw's swing a vert under the lip line takes: all of the chin's middle, none at the lips' corners,
    the cheeks or the throat."""
    down = max(0.0, lip_at(line, c.y) - lip_v(c))
    y0, y1 = line[0][0], line[-1][0]
    half = (y1 - y0) / 2 + .35 * down
    k = min(1.0, abs(c.y - (y0 + y1) / 2) / half)
    return (1 - k * k) ** .55 * smooth(.085, .02, down) * smooth(.272, .317, c.x)


def level_key(o, to):
    """Shape key Level: the lower lip without its peak, on her skin and on the mouth's lining."""
    o.shape_key_add(name='Basis'); sk = o.shape_key_add(name='Level')
    for i, q in to.items(): sk.data[i].co = q


def mouth_parts(line, ends, lips, head, ao):   # lips: (vert, the same once levelled)
    """The mouth's lining, a pouch from the upper lip back and round to the lower one, and her tongue lying in it.
    Lining, tongue and teeth only show while her mouth is open. The tongue's shape key Out slides it over the lower lip, tip down."""
    def attach(name, verts, faces, rgb, parent, rough):
        mesh = bpy.data.meshes.new(name); mesh.from_pydata(verts, [], faces)
        for f in mesh.polygons: f.use_smooth = True
        mesh.uv_layers.new()   # unused, but Godot wants one to import a mesh with shape keys
        mesh.materials.append(color_mat(name, srgb_to_lin(rgb), rough))
        ob = bpy.data.objects.new(name, mesh); bpy.context.scene.collection.objects.link(ob)
        ob.parent = parent; ob.matrix_world = Matrix.Identity(4)
        return ob
    row = []
    lips = lips + [(p, p) for p in ends]   # the corners, where the lips still meet
    for p, q in sorted(lips, key=lambda p: p[0].y):
        if not row or p.y - row[-1][0].y > .0004: row.append((p, q))
    M = 12
    cy = (line[0][0] + line[-1][0]) / 2; half = (line[-1][0] - line[0][0]) / 2
    verts, faces, wj, lev = [], [], [], []
    for i, (p, pl) in enumerate(row):
        k = min(1.0, abs(p.y - cy) / half); deep = .055 * math.sqrt(max(0.0, 1 - k * k))
        for j in range(M + 1):
            t = j / M; d = math.sin(math.pi * t) ** .6 if 0 < t < 1 else 0.0
            q = p.lerp(Vector((.334, p.y, ends[0].z + (ends[1].z - ends[0].z) * (p.y - line[0][0]) / (2 * half) + .005)), min(1.0, d * 1.3))
            verts.append(q + Vector((-deep * d, (cy - p.y) * .25 * d, .008 * d - .020 * d * smooth(.4, .8, t))))
            wj.append(jaw_w(line, p) * smooth(0, 1, t))
            lev.append(verts[-1] + (pl - p) * smooth(.3, 1, t))
            if i and j:
                a = (i - 1) * (M + 1) + j - 1; b = i * (M + 1) + j - 1
                faces.append((a, a + 1, b + 1, b))
    o = attach('MouthPocket', verts, faces, (.36, .11, .12), ao, .8)
    vh, vj = o.vertex_groups.new(name='head'), o.vertex_groups.new(name='jaw')
    for i, w in enumerate(wj): vh.add([i], 1 - w, 'REPLACE'); vj.add([i], w, 'REPLACE')
    o.modifiers.new('skin', 'ARMATURE').object = ao
    level_key(o, dict(enumerate(lev)))

    jaw = empty('Jaw', Vector(JAW), head)
    low = min((q for _, q in row), key=lambda q: abs(q.y - cy))
    # little teeth: two fangs behind the upper lip, two smaller ones behind the lower, a touch curved and round at the tip
    def teeth(name, parent, side, off, long, wide, k):
        vs, fs = [], []
        for sg in (-1, 1):
            at = min((pq[k] for pq in row), key=lambda q: abs(q.y - cy - sg * off)) + Vector((-.0045, 0, -side * .003))
            b = len(vs)
            for i in range(7):
                t = i / 6; rad = wide * math.sqrt(max(0.0, 1 - t ** 1.7)) + .00008
                q = at + Vector((-.0015 * t * t, -sg * .0008 * t, side * long * t))
                vs += [q + Vector((rad * math.cos(math.tau * j / 8), rad * math.sin(math.tau * j / 8), 0)) for j in range(8)]
                if i: fs += [(b + (i - 1) * 8 + j, b + (i - 1) * 8 + (j + 1) % 8, b + i * 8 + (j + 1) % 8, b + i * 8 + j)[::side] for j in range(8)]
            fs.append(tuple(b + 48 + j for j in range(8))[::side])
        attach(name, vs, fs, (1, .97, .90), parent, .3)
    teeth('TeethUp', head, -1, .0125, .0115, .0022, 0)
    teeth('TeethLow', jaw, 1, .0118, .0092, .0016, 1)
    N, R = 14, 12
    def tongue(path, wide):
        vs = []
        for i in range(N + 1):
            t = i / N; q, d = path(t)
            w = wide * (.8 + .2 * math.sin(math.pi * min(1, t * 1.2))) * math.sqrt(max(.0, 1 - max(0, (t - .7) / .3) ** 2)) + .0004
            h = .0032 * math.sqrt(max(.02, 1 - max(0, (t - .6) / .4) ** 2))
            up = Vector((-d.z, 0, d.x))
            for j in range(R):
                a = math.tau * j / R
                groove = -.0012 * math.exp(-(math.cos(a) / .3) ** 2) * (1 - t) if math.sin(a) > 0 else 0
                vs.append(q + Vector((0, w * math.cos(a), 0)) + up * (h * math.sin(a) + groove))
        return vs
    back = Vector((low.x - .058, cy, low.z - .0055))
    def rest(t): return back + Vector((.046 * t, 0, .003 * math.sin(math.pi * t))), Vector((1, 0, 0))
    def out(t):   # flat over the lower lip, then a round bend down in front of the chin
        s = .080 * t; flat = .054; r = .013
        if s < flat: return back + Vector((s, 0, .0085 * smooth(0, .8 * flat, s))), Vector((1, 0, 0))
        a = (s - flat) / r * .8
        return back + Vector((flat + r / .8 * math.sin(a), 0, .0085 - r / .8 * (1 - math.cos(a)))), Vector((math.cos(a), 0, -math.sin(a)))
    fs = [(i * R + j, i * R + (j + 1) % R, (i + 1) * R + (j + 1) % R, (i + 1) * R + j) for i in range(N) for j in range(R)]
    fs += [tuple(range(R))[::-1], tuple(N * R + j for j in range(R))]
    to = attach('Tongue', tongue(rest, .0105), fs, (.93, .47, .50), jaw, .45)
    to.shape_key_add(name='Basis'); sk = to.shape_key_add(name='Out')
    for d, q in zip(sk.data, tongue(out, .0105)): d.co = q


def build(name, preview=None):
    P = MODELS[name]
    clear()
    refined = name == 'cat'   # already in metres and facing forward (refine_cat.py)
    o = import_full(os.path.join(SRC, name + ('_refined.glb' if refined else '_full.glb')))
    me = o.data; V = me.vertices
    if refined:
        sc = P['refined_scale']
        for i in bpy.data.images: i.name = i.name.split('.jpg')[0].split('.png')[0] + ('.jpg' if 'basecolor' in i.name else '')   # the game's texture files are named after these
    else:
        me.transform(Matrix.Rotation(math.radians(P['rot']), 4, 'Z'))
        sc = P['height'] / max(v.co.z for v in V)
        me.transform(Matrix.Scale(sc, 4))
    S = lambda *a: [x * sc for x in a]
    img = base_image(o); W, H = img.size; px = img.pixels[:]
    print(name, len(me.polygons), 'faces, texture', W, H)

    # ---- landmarks (raw units in MODELS, from build_cat_tripo's preview grid)
    (nx0, nz0), (nx1, nz1) = [S(*p) for p in P.get('rig_neck', P['neck'])]
    ndir = Vector((nx1 - nx0, nz1 - nz0)).normalized()
    nside0 = lambda c: (c.x - nx0) * ndir.y - (c.z - nz0) * ndir.x
    ns = -1 if nside0(Vector((10, 0, nz0))) < 0 else 1
    hs = lambda c: nside0(c) * ns   # metres in front of the neck line (head side > 0)
    hp = Vector((P.get('rig_head', P['head_pivot'])[0] * sc, 0, P.get('rig_head', P['head_pivot'])[1] * sc))
    hw = lambda c: smooth(-.035, .02, hs(c))   # how much of the head's motion a vert takes: the whole skull, fading over the nape and throat
    boxes = [P['tail']] + P.get('tail_more', [])
    tail = {v.index for v in V if any(v.co.x < b['x'] * sc and v.co.z > b['z'] * sc and v.co.y > b.get('y', -9) * sc for b in boxes)}

    # ---- face her head forward (Tripo turned it): the eyes give the yaw; the skull turns whole and the neck twists.
    # Her custom normals turn with it, or the light falls on the side of her head it used to face.
    front = lambda: [f for f in me.polygons if hs(f.center) > 0 and f.center.x > hp.x]
    if not refined:
        (ca, _), (cb, _) = find_eyes(sample_faces(me, front(), px, W, H, 3), sc)
        yaw = math.atan2(ca.x - cb.x, ca.y - cb.y)
        rots = [Matrix.Rotation(yaw * hw(v.co), 3, 'Z') for v in V]
        nrm = [rots[l.vertex_index] @ me.corner_normals[l.index].vector for l in me.loops]
        for v in V:
            v.co = hp + rots[v.index] @ (v.co - hp)
        me.normals_split_custom_set(nrm)
        me.update()
        print('  head turned by', round(math.degrees(yaw), 1), 'deg')
    samples = sample_faces(me, front(), px, W, H, 10 if refined else 5)
    eyes = [(m, EYE_SIZE[name]) for m, _ in EYES[name]] if refined else find_eyes(samples, sc)
    lips = None
    if refined:   # original verts keep their indices (`tail`); new ones follow
        lips, ends, lip_edge, under, level = fit_mouth(me, hs)
        V = me.vertices

    # ---- empties the rig animates
    pz = P['pivot_z'] * sc
    cat = empty('Cat', (0, 0, 0)); body = empty('Body', (0, 0, pz), cat)
    empty('Belly', (0, 0, P['belly'] * sc), body)
    chest = body; piv = {}
    if refined:   # the hips are Body; her waist and chest bend from there, carrying the head and front legs
        for nm, x in SPINE:
            chest = empty(nm, Vector((x, MID, .29)), chest); piv[nm.lower()] = chest.matrix_world.translation.copy()
    head = empty('Head', hp, chest)
    L = P['legs']; fx0, fx1 = S(*L['front']); bx0, bx1 = S(*L['back']); ltop, hip = S(L['top'], L['hip'])
    def leg_w(c):   # upper legs; the elbow / hock bones take the lower part of each (low_w)
        wz = smooth(ltop + .02, ltop - .04, c.z); out = {}
        for nm, (a, b) in (('legF', (fx0, fx1)), ('legB', (bx0, bx1))):
            wx = smooth(a - .015, a, c.x) * smooth(b + .015, b, c.x)
            out[nm + 'L'] = wz * wx * smooth(-.012, .012, c.y)
            out[nm + 'R'] = wz * wx * smooth(.012, -.012, c.y)
        return out
    piv['head'] = hp; jz = {}
    for lg in ('LegFL', 'LegFR', 'LegBL', 'LegBR'):
        vs = [v.co for v in V if v.index not in tail and leg_w(v.co)['l' + lg[1:]] > .9]
        m = sum(vs, Vector()) / len(vs)
        e = empty(lg, Vector((m.x, m.y, hip)), chest if lg[3] == 'F' else body)
        fz = min(p.z for p in vs)
        empty(lg + 'Foot', Vector((m.x, m.y, fz)), e)
        piv['l' + lg[1:]] = e.matrix_world.translation.copy()
        jz[lg] = fz + JOINT[lg[3]] * (ltop - fz)   # elbow (front) / hock (back), on the hip-paw line
        j = empty(lg + 'Low', Vector((m.x, m.y, jz[lg])), e)
        piv['l' + lg[1:] + 'Low'] = j.matrix_world.translation.copy()
        if refined: piv['l' + lg[1:] + 'Paw'] = empty(lg + 'Paw', Vector((m.x, m.y, ANKLE)), j).matrix_world.translation.copy()
    ear_z = P.get('rig_ear_z', P['ear_z']) * sc; ear_y = .02 * sc / .64
    def ear_w(c):
        if hs(c) <= 0 or abs(c.y) < ear_y: return {}
        w = smooth(ear_z - .005, ear_z + .015, c.z)
        if refined: w = smooth(ear_z - .012, ear_z + .034, c.z) * smooth(ear_y, ear_y + .022, abs(c.y))   # the crown between them stays put
        return {('earL' if c.y > 0 else 'earR'): w} if w > 0 else {}
    ear_mid = {}
    for sd in 'LR':
        vs = [v.co for v in V if ear_w(v.co).get('ear' + sd, 0) > .5]
        foot = [p for p in vs if p.z < min(q.z for q in vs) + .02]
        e = empty('Ear' + sd, sum(foot, Vector()) / len(foot), head)
        piv['ear' + sd] = e.matrix_world.translation.copy()
        if refined:   # the upper half bends on its own, to whip after a flick
            top = max(vs, key=lambda q: q.z); mid = e.matrix_world.translation.lerp(top, .42); ear_mid[sd] = mid.z
            piv['ear%sTip' % sd] = empty('Ear%sTip' % sd, mid, e).matrix_world.translation.copy()
    dist, cs = tail_line(me, tail, P, sc)
    if lips: piv['jaw'] = Vector(JAW)
    total = sum((b - a).length for a, b in zip(cs, cs[1:]))
    seg = total / NT
    parent = body; root = cs[0]
    for n in range(NT):   # the chain level behind her, as 1.0's (the rig poses it); the bones lie along the real tail
        e = empty('Tail%d' % n, root + Vector((-n * seg, 0, 0)), parent); parent = e
        piv['tail%d' % n] = along(cs, n * seg)
    print('  tail', len(tail), 'verts, length', round(total, 3))

    # ---- armature + weights
    arm = bpy.data.armatures.new('CatSkel'); ao = bpy.data.objects.new('CatSkel', arm)
    bpy.context.scene.collection.objects.link(ao)
    ao.parent = body; ao.matrix_world = Matrix.Translation((0, 0, pz))
    bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
    for nm, at in [('torso', Vector((0, 0, pz)))] + list(piv.items()):
        eb = arm.edit_bones.new(nm); eb.head = at - Vector((0, 0, pz)); eb.tail = eb.head + Vector((0, 0, .03))
    bpy.ops.object.mode_set(mode='OBJECT')
    o.name = me.name = 'CatTorso'
    o.parent = ao; o.matrix_parent_inverse = ao.matrix_world.inverted()
    vg = {nm: o.vertex_groups.new(name=nm) for nm in ['torso'] + list(piv)}
    for v in V:
        c = v.co
        if v.index in tail:
            u = min(NT - 1.0, dist[v.index] / seg)
            i = int(u); f = u - i
            ws = {'tail%d' % i: 1 - f}
            if i + 1 < NT: ws['tail%d' % (i + 1)] = f
            if refined: ws = {n: w * (.5 + .5 * smooth(0, .045, dist[v.index])) for n, w in ws.items()}   # the root shares the bend with the rump
        else:
            k = hw(c)
            ws = {'head': k}
            for n, w in leg_w(c).items():
                lo = w * smooth(jz['L' + n[1:]] + JB, jz['L' + n[1:]] - JB, c.z)
                pw = lo * smooth(ANKLE + .014, ANKLE - .008, c.z) if refined else 0.0
                ws[n] = w - lo; ws[n + 'Low'] = lo - pw
                if pw: ws[n + 'Paw'] = pw
            ew = ear_w(c)
            if ew: ws = {**ws, **{n: w * k for n, w in ew.items()}}; ws['head'] = k * (1 - sum(ew.values()))
            if refined:
                for n in ew:
                    tip = ws[n] * smooth(ear_mid[n[3]] - .014, ear_mid[n[3]] + .022, c.z); ws[n] -= tip; ws[n + 'Tip'] = tip
            if lips and v.index in under and hs(c) > 0:
                jw = jaw_w(lips, c) * ws['head']; ws['jaw'] = jw; ws['head'] -= jw
            tr = (c - root).length   # the tail's root bends a little of the rump with it
            reach = .07 if refined else .035
            if tr < reach: ws['tail0'] = .5 * smooth(reach, 0, tr)
        tot = sum(ws.values())
        if tot > 1: ws = {n: w / tot for n, w in ws.items()}; tot = 1
        ws['torso'] = 1 - tot
        if refined and v.index not in tail:   # what is left of the trunk bends evenly over the two spine joints
            a, b = [smooth(x - .06, x + .06, c.x) for _, x in SPINE]
            t = ws['torso']; ws['torso'] = t * (1 - a); ws['waist'] = t * (a - b); ws['chest'] = t * b
        for n, w in ws.items():
            if w > 1e-4: vg[n].add([v.index], w, 'REPLACE')
    o.modifiers.new('skin', 'ARMATURE').object = ao

    # ---- face: the lids painted into a second colour map, the mouth
    hf = [f for f in me.polygons if hs(f.center) > 0]
    for m, r in eyes: print('  eye', [round(a, 3) for a in m], 'r', round(r, 3))
    shut = o.data.materials[0].copy(); shut.name = 'FurShut'
    tme = bpy.data.meshes.new('ShutSkin'); tme.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
    tme.materials.append(shut)
    to = bpy.data.objects.new('ShutSkin', tme); bpy.context.scene.collection.objects.link(to)
    to.parent = head; to.matrix_world = Matrix.Translation(hp)
    bvh = BVHTree.FromPolygons([v.co for v in V], [tuple(f.vertices) for f in hf])
    if name == 'cat':
        biscuit_details(bvh, eyes, head)
    paint_lids(name, shut, o.data.materials[0], img, me, hf, bvh, samples, refined)
    if lips:
        mouth_parts(lips, ends, [(V[i].co.copy(), level.get(i, V[i].co).copy()) for i in lip_edge], head, ao)
        level_key(o, level)

    out = os.path.join(OUT, name + '_tripo.glb')
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True,
                              export_image_format='AUTO', export_apply=False, export_skins=True, export_morph=True,
                              export_vertex_color='ACTIVE')
    print('wrote', out)
    if preview:
        from build_cat_tripo import render_previews
        render_previews(name, preview)


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    build(a[0], a[1] if len(a) > 1 else None)
