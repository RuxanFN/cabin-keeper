"""Biscuit (and her kittens) from the Tripo Studio export, kept as Tripo made it and skinned to one armature.

  blender -b --factory-startup --python cabin-keeper/blender/build_cat_rigged.py -- <cat|kitten> [preview_dir]
      reads blender/tripo/<name>_full.glb (the Studio download: mesh, colour, roughness and normal maps)
      writes godot/assets/models/<name>_tripo.glb

The mesh, its custom normals and all three maps go through untouched: the normal map is what paints her fur, and
smoothing, decimating or cutting the mesh is what made the old builds look shredded. The only change to the shape is
turning her head to face forward. One armature, CatSkel, under Body: bones torso, head, earL/R, legFL/FR/BL/BR, their
elbows and hocks legFLLow..., and tail0..6 (lower case: Godot renames bones that clash with node names), all roots. Beside it, the empties cat_rig.gd
animates as before (Cat > Body > Head > EarL..., LegFL > LegFLLow, LegFLFoot, Tail0 > Tail1 > ..., Belly, EyesOpen/EyesShut >
PupilL/R, MouthOpen), and the rig moves each bone as its empty moves. The tail stays the shape Tripo made it: its bones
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
    samples = sample_faces(me, [f for f in hf if f.center.x > hp.x], px, W, H)
    eyes = find_eyes(samples, sc)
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
    pink = [p for p, c, u in samples if c[0] > .6 and c[0] - c[1] > .25 and c[2] > .25 and abs(p.y) < .03 * sc / .64]
    nose = max(pink, key=lambda p: p.x) if pink else max((p for p, c, u in samples if abs(p.y) < .02), key=lambda p: p.x)
    bvh = BVHTree.FromPolygons([v.co for v in V], [tuple(f.vertices) for f in hf])
    if name == 'cat':
        biscuit_details(bvh, eyes, head, eo)
    mq = nose + Vector((0, 0, -.045 * sc / .64))
    hit = bvh.ray_cast(mq + Vector((.2, 0, 0)), Vector((-1, 0, 0)))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=1)
    mo = bpy.context.active_object; mo.name = 'MouthOpen'
    rw = .016 * sc / .64
    mo.data.transform(Matrix.Diagonal((rw * .45, rw, rw * .8, 1)))
    mo.data.materials.append(color_mat('MouthIn', srgb_to_lin((.45, .16, .16)), .5))
    mo.parent = head; mo.matrix_world = Matrix.Translation(hit[0] if hit[0] else mq)

    out = os.path.join(OUT, name + '_tripo.glb')
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True,
                              export_image_format='AUTO', export_apply=False, export_skins=True)
    print('wrote', out)
    if preview:
        from build_cat_tripo import render_previews
        render_previews(name, preview)


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    build(a[0], a[1] if len(a) > 1 else None)
