"""Biscuit (and her kittens) from the Tripo Studio export, kept as Tripo made it and skinned to one armature.

  blender -b --factory-startup --python cabin-keeper/blender/build_cat_rigged.py -- <cat|kitten> [preview_dir]
      reads blender/tripo/<name>_full.glb (the Studio download: mesh, colour, roughness and normal maps)
      writes godot/assets/models/<name>_tripo.glb

Biscuit's lips are cut open along her painted mouth line (fit_mouth): a `jaw` bone drops the chin, MouthPocket lines the
opening and Tongue lies in it. Two holes Tripo left in her throat and cheek are patched there too.

Apart from that the mesh, its custom normals and all three maps go through untouched: the normal map is what paints her fur, and
smoothing, decimating or cutting the mesh is what made the old builds look shredded. The only change to the shape is
turning her head to face forward. One armature, CatSkel, under Body: bones torso, head, earL/R, legFL/FR/BL/BR, their
elbows and hocks legFLLow..., and tail0..6 (lower case: Godot renames bones that clash with node names), all roots. Beside it, the empties cat_rig.gd
animates as before (Cat > Body > Head > EarL..., LegFL > LegFLLow, LegFLFoot, Tail0 > Tail1 > ..., Belly, EyesOpen/EyesShut >
PupilL/R, Jaw > Tongue), and the rig moves each bone as its empty moves. The tail stays the shape Tripo made it: its bones
lie along it, and the rig measures each link's motion from that resting curve rather than from a level chain.

Closed eyes are a second copy of the colour map with each eye painted over in the fur round it and a lash line drawn
across: material FurShut, carried by a hidden triangle ShutSkin under EyesShut; the rig swaps it in for blinks and sleep.
"""
import bpy, bmesh, math, os, sys, heapq
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_cat_tripo import MODELS, SRC, OUT, clear, base_image, empty, texel, find_eyes, sample_faces, color_mat, srgb_to_lin

NT = 7   # tail links
JOINT = {'F': .5, 'B': .45}   # elbow / hock height, as a share of the visible leg (paw to body underside)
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


def seg_d(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-12, ab.length_squared)))
    return (p - (a + ab * t)).length


def paint_shut(mat, img, me, faces, eyes, nrms, sc, samples, rk=1.4):
    """Copies of the colour, roughness and normal maps with each eye shut: the colour painted over in the fur round it
    with a soft lash line across, the roughness matte and the normals flat (else a glossy ringed bulge shows through).
    The eye is its own island in Tripo's atlas (no fur beside it in the texture), so the fill comes from the surface
    round it: the colour just outside the rim at each angle (a median over neighbouring angles), easing to the rim's
    middle colour inward. Distances are taken flat across the face (the eyeball bulges out of it)."""
    W, H = img.size
    px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
    out = px.copy()
    uvd = me.uv_layers.active.data; V = me.vertices
    ink = np.array((.12, .08, .07), np.float32)
    lum = lambda c: .3 * c[0] + .6 * c[1] + .1 * c[2]
    allmask = np.zeros((H, W), bool)
    # UV islands of the faces round the eyes: Tripo gives each eyeball an island of its own
    key = {}
    for f in faces:
        li = list(f.loop_indices)
        for a, b in zip(li, li[1:] + li[:1]):
            va, vb = me.loops[a].vertex_index, me.loops[b].vertex_index
            k = frozenset(((va, tuple(round(x, 5) for x in uvd[a].uv)), (vb, tuple(round(x, 5) for x in uvd[b].uv))))
            key.setdefault(k, []).append(f)
    nbr = {}
    for fs in key.values():
        for f in fs: nbr.setdefault(f.index, set()).update(g.index for g in fs if g != f)
    fidx = {f.index: f for f in faces}
    eyes2, nrms2 = [], []
    for (m, r), nrm in zip(eyes, nrms):
        f0 = min(faces, key=lambda f: (f.center - m).length)
        isl, todo = {f0.index}, [f0.index]
        while todo:
            for j in nbr.get(todo.pop(), ()):
                if j not in isl: isl.add(j); todo.append(j)
        fs = [fidx[i] for i in isl]; ar = sum(f.area for f in fs)
        mi = sum((f.center * f.area for f in fs), Vector()) / ar
        ri = max((V[v].co - mi).length for f in fs for v in f.vertices) * .8
        if ri < r * 1.5:   # its own island, about eye-sized: the eye is exactly it
            m, r = mi, ri
            print('  eye island', len(isl), 'faces, centre', [round(a, 3) for a in m], 'r', round(r, 3))
        eyes2.append((m, r)); nrms2.append(nrm)
    for (m, r), nrm in zip(eyes2, nrms2):
        R = r * rk   # rk: the painted circle over the eye's radius
        side = nrm.cross(Vector((0, 0, 1))).normalized(); up = side.cross(nrm).normalized()
        flat = lambda q: q - nrm * (q - m).dot(nrm)
        NA = 36; bins = [[] for _ in range(NA)]
        ang = lambda q: int((math.atan2((q - m).dot(up), (q - m).dot(side)) / (2 * math.pi) % 1) * NA) % NA
        for q, col, _ in samples:
            if R * 1.1 < (flat(q) - m).length < R * 1.6 and lum(col) > .25: bins[ang(q)].append(col)
        allc = sorted((c for b in bins for c in b), key=lum)
        mid_c = np.array(allc[len(allc) // 2], np.float32)
        rim = [np.array(sorted(b, key=lum)[len(b) // 2], np.float32) if b else mid_c for b in bins]
        rim = [np.median(np.stack([rim[(a + d) % NA] for d in range(-3, 4)]), axis=0) for a in range(NA)]
        lash = [m + side * t * r * .85 - up * (1 - t * t) * r * .3 + up * r * .05 for t in [k / 14 * 2 - 1 for k in range(15)]]
        near = [f for f in faces if (f.center - m).length < R * 2]
        fill = np.zeros((H, W, 3), np.float32)
        mask = np.zeros((H, W), bool); valid = np.zeros((H, W), bool); dark = np.zeros((H, W), np.float32)
        for f in near:
            for tri in [(f.loop_indices[0], f.loop_indices[k], f.loop_indices[k + 1]) for k in range(1, len(f.loop_indices) - 1)]:
                uv = [uvd[l].uv * Vector((W, H)) for l in tri]
                ps = [V[me.loops[l].vertex_index].co for l in tri]
                x0, x1 = int(max(0, min(u.x for u in uv))), int(min(W - 1, max(u.x for u in uv) + 1))
                y0, y1 = int(max(0, min(u.y for u in uv))), int(min(H - 1, max(u.y for u in uv) + 1))
                (ax, ay), (bx, by), (cx, cy) = uv
                den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
                if abs(den) < 1e-9: continue
                for y in range(y0, y1 + 1):
                    for x in range(x0, x1 + 1):
                        X, Y = x + .5, y + .5
                        w0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / den
                        w1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / den
                        w2 = 1 - w0 - w1
                        if min(w0, w1, w2) < -.02: continue
                        q = flat(ps[0] * w0 + ps[1] * w1 + ps[2] * w2)
                        dq = (q - m).length
                        valid[y, x] = True
                        # the eye, and any of its dark outline a little further out
                        if dq < R or (dq < R * 1.3 and lum(px[y, x]) < .3):
                            mask[y, x] = True
                            fill[y, x] = mid_c + (rim[ang(q)] - mid_c) * smooth(0, R, min(dq, R))
                        dl = min(seg_d(q, a, b) for a, b in zip(lash, lash[1:]))
                        dark[y, x] = max(dark[y, x], smooth(r * .08, r * .04, dl))
        ys, xs = np.nonzero(valid | mask)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        mk = mask[y0:y1, x0:x1]
        reg = out[y0:y1, x0:x1, :3]
        reg[mk] = fill[y0:y1, x0:x1][mk]
        d = dark[y0:y1, x0:x1][..., None]
        reg[:] = reg * (1 - d) + ink * d
        allmask |= mask
        print('  shut eye painted: %d texels' % mk.sum())

    def copy(im, edit):
        w, h = im.size
        a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4)
        mk = allmask[(np.arange(h) * H // h)[:, None], (np.arange(w) * W // w)[None, :]]
        edit(a, mk)
        c = bpy.data.images.new(im.name + '_shut', w, h, alpha=True)
        c.colorspace_settings.name = im.colorspace_settings.name
        c.pixels.foreach_set(a.ravel()); c.pack()
        return c
    def set_base(a, mk): a[...] = out if a.shape == out.shape else a
    imgs = {n: n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}
    for node, im in imgs.items():
        if im == img: node.image = copy(im, set_base)
        elif any(l.to_node.type == 'NORMAL_MAP' for l in node.outputs['Color'].links):
            node.image = copy(im, lambda a, mk: a.__setitem__(mk, (.5, .5, 1, 1)))
        else:   # glTF metallic-roughness: G roughness, B metal
            def mr(a, mk): a[mk, 1] = .85; a[mk, 2] = 0
            node.image = copy(im, mr)


def biscuit_details(bvh, eyes, head, eyes_open):
    """Adult Biscuit. Fit whiskers and catchlights to the forward-facing mesh in metres."""
    def surface(y, z):
        hit = bvh.ray_cast(Vector((1, y, z)), Vector((-1, 0, 0)))[0]
        if hit is None:
            raise ValueError('Biscuit face landmark missed the mesh')
        return hit

    def attach(name, vertices, faces, parent, rgb):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, [], faces)
        mesh.materials.append(color_mat(name, srgb_to_lin(rgb), .45))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = parent
        obj.matrix_world = Matrix.Identity(4)

    # One mesh for both fans. Start just under the fur and taper to fine tips.
    verts, faces = [], []
    center = (eyes[0][0] + eyes[1][0]) / 2
    for side in (-1, 1):
        for k, length in [(-1, .132), (0, .158), (1, .145)]:
            root = surface(center.y + side * .029, center.z - .053 + k * .006 - side * .002)
            for i in range(11):
                t = i / 10
                p = root + Vector((-.004 + .045*t - .095*t*t, side*length*t, (.018 + k*.029)*t - .024*t*t))
                r = .00135 * (1 - .86*t)
                start = len(verts)
                for j in range(6):
                    a = math.tau*j/6
                    verts.append(p + Vector((r*math.cos(a), 0, side*r*math.sin(a))))
                if i:
                    for j in range(6):
                        a, b = start+j, start+(j+1)%6
                        faces.append((a-6, a, b, b-6))
    attach('Whiskers', verts, faces, head, (1, .935, .80))

    # The blink group hides both glints when the rig swaps to FurShut.
    verts, faces = [], []
    for m, radius in eyes:
        p = surface(m.y + .22*radius, m.z + .32*radius)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.16*radius)
        bm.verts.index_update()
        off = len(verts)
        verts.extend(p + v.co for v in bm.verts)
        faces.extend(tuple(off + v.index for v in f.verts) for f in bm.faces)
        bm.free()
    attach('Catchlights', verts, faces, eyes_open, (1, .99, .95))


# ---- Biscuit's mouth. Her painted lip line as (y, z) in output metres, seen from straight ahead, corner to corner.
LIPS = [(-.0449, .3672), (-.0356, .3703), (-.0290, .3744), (-.0227, .3820), (-.0196, .3842), (-.0162, .3780),
        (-.0088, .3719), (-.0014, .3674), (.0059, .3647)]
LIP_TILT = .5        # the lip line is followed along (1, 0, -LIP_TILT): from a little below, where the muzzle hides nothing
JAW = (.245, -.0195, .372)   # the hinge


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
    return (1 - k * k) ** .55 * smooth(.085, .02, down) * smooth(.255, .30, c.x)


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
    o = import_full(os.path.join(SRC, name + '_full.glb'))
    me = o.data; V = me.vertices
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
    front = [f for f in me.polygons if hs(f.center) > 0 and f.center.x > hp.x]
    (ca, _), (cb, _) = find_eyes(sample_faces(me, front, px, W, H, 3), sc)
    yaw = math.atan2(ca.x - cb.x, ca.y - cb.y)
    # The raised tip crosses the neck plane. Keep it in its own rest pose.
    rots = [Matrix.Rotation(0.0 if name == 'cat' and v.index in tail else yaw * hw(v.co), 3, 'Z') for v in V]
    nrm = [rots[l.vertex_index] @ me.corner_normals[l.index].vector for l in me.loops]
    for v in V:
        v.co = hp + rots[v.index] @ (v.co - hp)
    me.normals_split_custom_set(nrm)
    me.update()
    print('  head turned by', round(math.degrees(yaw), 1), 'deg')
    samples = sample_faces(me, [f for f in me.polygons if hs(f.center) > 0 and f.center.x > hp.x], px, W, H)
    eyes = find_eyes(samples, sc)   # before the mouth is cut: its small dark faces would pass for eyes
    lips = None
    if name == 'cat':   # original verts keep their indices (`tail`); new ones follow
        lips, ends, lip_edge, under, level = fit_mouth(me, hs)
        V = me.vertices

    # ---- empties the rig animates
    pz = P['pivot_z'] * sc
    cat = empty('Cat', (0, 0, 0)); body = empty('Body', (0, 0, pz), cat)
    empty('Belly', (0, 0, P['belly'] * sc), body)
    head = empty('Head', hp, body)
    L = P['legs']; fx0, fx1 = S(*L['front']); bx0, bx1 = S(*L['back']); ltop, hip = S(L['top'], L['hip'])
    def leg_w(c):   # upper legs; the elbow / hock bones take the lower part of each (low_w)
        wz = smooth(ltop + .02, ltop - .04, c.z); out = {}
        for nm, (a, b) in (('legF', (fx0, fx1)), ('legB', (bx0, bx1))):
            wx = smooth(a - .015, a, c.x) * smooth(b + .015, b, c.x)
            out[nm + 'L'] = wz * wx * smooth(-.012, .012, c.y)
            out[nm + 'R'] = wz * wx * smooth(.012, -.012, c.y)
        return out
    piv = {'head': hp}; jz = {}
    for lg in ('LegFL', 'LegFR', 'LegBL', 'LegBR'):
        vs = [v.co for v in V if v.index not in tail and leg_w(v.co)['l' + lg[1:]] > .9]
        m = sum(vs, Vector()) / len(vs)
        e = empty(lg, Vector((m.x, m.y, hip)), body)
        fz = min(p.z for p in vs)
        empty(lg + 'Foot', Vector((m.x, m.y, fz)), e)
        piv['l' + lg[1:]] = e.matrix_world.translation.copy()
        jz[lg] = fz + JOINT[lg[3]] * (ltop - fz)   # elbow (front) / hock (back), on the hip-paw line
        j = empty(lg + 'Low', Vector((m.x, m.y, jz[lg])), e)
        piv['l' + lg[1:] + 'Low'] = j.matrix_world.translation.copy()
    ear_z = P['ear_z'] * sc; ear_y = .02 * sc / .64
    def ear_w(c):
        if hs(c) <= 0 or abs(c.y) < ear_y: return {}
        w = smooth(ear_z - .005, ear_z + .015, c.z)
        return {('earL' if c.y > 0 else 'earR'): w} if w > 0 else {}
    for sd in 'LR':
        vs = [v.co for v in V if ear_w(v.co).get('ear' + sd, 0) > .5]
        foot = [p for p in vs if p.z < min(q.z for q in vs) + .02]
        e = empty('Ear' + sd, sum(foot, Vector()) / len(foot), head)
        piv['ear' + sd] = e.matrix_world.translation.copy()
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
        else:
            k = hw(c)
            ws = {'head': k}
            for n, w in leg_w(c).items():
                lo = w * smooth(jz['L' + n[1:]] + JB, jz['L' + n[1:]] - JB, c.z)
                ws[n] = w - lo; ws[n + 'Low'] = lo
            ew = ear_w(c)
            if ew: ws = {**ws, **{n: w * k for n, w in ew.items()}}; ws['head'] = k * (1 - sum(ew.values()))
            if lips and v.index in under and hs(c) > 0:
                jw = jaw_w(lips, c) * ws['head']; ws['jaw'] = jw; ws['head'] -= jw
            tr = (c - root).length   # the tail's root bends a little of the rump with it
            if tr < .035: ws['tail0'] = .5 * smooth(.035, 0, tr)
        tot = sum(ws.values())
        if tot > 1: ws = {n: w / tot for n, w in ws.items()}; tot = 1
        ws['torso'] = 1 - tot
        for n, w in ws.items():
            if w > 1e-4: vg[n].add([v.index], w, 'REPLACE')
    o.modifiers.new('skin', 'ARMATURE').object = ao

    # ---- face: pupil and eye empties for the rig, closed eyes painted into a second colour map, the mouth
    eo = empty('EyesOpen', hp, head); es = empty('EyesShut', hp, head)
    hf = [f for f in me.polygons if hs(f.center) > 0]
    mid_y = sum(e[0].y for e in eyes) / 2
    nrms = [Vector((1, (m.y - mid_y) / max(1e-6, r) * .25, .15)).normalized() for m, r in eyes]
    for (m, r), sfx in zip(eyes, ('L', 'R')):
        empty('Pupil' + sfx, m, eo); print('  eye', sfx, [round(a, 3) for a in m], 'r', round(r, 3))
    shut = o.data.materials[0].copy(); shut.name = 'FurShut'
    paint_shut(shut, img, me, hf, eyes, nrms, sc, samples, P.get('shut_r', 1.4))
    tme = bpy.data.meshes.new('ShutSkin'); tme.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
    tme.materials.append(shut)
    to = bpy.data.objects.new('ShutSkin', tme); bpy.context.scene.collection.objects.link(to)
    to.parent = es; to.matrix_world = Matrix.Translation(hp)
    bvh = BVHTree.FromPolygons([v.co for v in V], [tuple(f.vertices) for f in hf])
    if name == 'cat':
        biscuit_details(bvh, eyes, head, eo)
    if lips:
        mouth_parts(lips, ends, [(V[i].co.copy(), level.get(i, V[i].co).copy()) for i in lip_edge], head, ao)
        level_key(o, level)

    out = os.path.join(OUT, name + '_tripo.glb')
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True,
                              export_image_format='AUTO', export_apply=False, export_skins=True, export_morph=True)
    print('wrote', out)
    if preview:
        from build_cat_tripo import render_previews
        render_previews(name, preview)


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    build(a[0], a[1] if len(a) > 1 else None)
