"""Biscuit and her kittens from Tripo Studio models, cut into the parts CatRig moves.

  blender -b --factory-startup --python cabin-keeper/blender/build_cat_tripo.py -- prep <raw.glb> <cat|kitten>
      decimates a raw Tripo download (~5M faces) to blender/tripo/<name>_src.glb with a 2048 texture (the committed source)
  blender -b --factory-startup --python cabin-keeper/blender/build_cat_tripo.py -- build <cat|kitten> [preview_dir]
      writes godot/assets/models/<cat|kitten>_tripo.glb

The rig (godot/scripts/cat_rig.gd) wants the 1.0 node names: Cat > Body > (CatTorso, Head > (CatHead, EarL, EarR, EyesOpen >
(PupilL, PupilR), EyesShut, MouthOpen), LegFL/FR/BL/BR, Tail0 > Tail1 > ... Tail6), and Belly, an empty at the belly's
underside so the rig can scale its pose heights to these legs. Blender is Z-up and the cat faces +X; parts are rigid pieces
of the one Tripo mesh, each with a little overlap into its neighbour so no hole shows when it turns. The tail comes out of
Tripo curled up, which the rig's tail poses can't use, so it is cut off and rebuilt as a level chain of fluffy beads in
the Tripo tail's own colours, as 1.0's tail was.
"""
import bpy, bmesh, math, os, sys, heapq
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'tripo')
OUT = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')

# Landmarks in the source's units after `rot` (degrees about Z) turns its face to +X. Read them off build's preview grid.
MODELS = {
    'kitten': dict(
        rot=90, height=.52, tail_len=.30,
        pivot_z=.26,                                 # Body pivot (torso middle)
        belly=.06,                                   # underside between the legs
        neck=((.30, .20), (.00, .48)),               # (x, z) line: the head is in front of / above it
        head_pivot=(.16, .36),
        legs=dict(front=(.07, .36), back=(-.44, -.07), top=.17, hip=.22),
        tail=dict(x=-.38, z=.26, y=.10), tail_more=[dict(x=-.22, z=.45, y=.06), dict(x=-.34, z=.38, y=.06)], tail_root=(-.37, .33), tail_r=.065,                    # tail = verts behind x and above z
        ear_z=.64, eye_r=.04, eye_dz=-.008,
        despike=0,                                   # her coat is clean already; relaxing it dents her face
    ),
    'cat': dict(
        rot=180, height=.58, tail_len=.40,
        pivot_z=.36, belly=.19,
        neck=((.38, .44), (.16, .64)), head_pivot=(.25, .55),
        legs=dict(front=(.10, .42), back=(-.36, -.08), top=.22, hip=.28),
        tail=dict(x=-.30, z=.37), tail_more=[dict(x=-.24, z=.50)], tail_root=(-.29, .43), tail_r=.05,
        ear_z=.70, soften=.3,
        eye_y=((.022, -.01), (-.07, 0)), eye_r=.034,                # the turned-away eye's paint is split up; the clean one, mirrored
    ),
}
OV = .025   # overlap into the neighbouring part, in output metres


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_glb(path):
    bpy.ops.import_scene.gltf(filepath=path)
    ms = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.data.transform(o.matrix_world); o.matrix_world = Matrix()
    bpy.ops.mesh.customdata_custom_splitnormals_clear()   # Tripo's baked normals stop matching once parts move
    for e in [x for x in bpy.context.scene.objects if x != o]: bpy.data.objects.remove(e)
    return o


def base_image(o):
    """The base colour texture: the image node feeding Base Color, through any mix nodes in between."""
    for m in o.data.materials:
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED' and n.inputs['Base Color'].is_linked:
                todo = [n.inputs['Base Color'].links[0].from_node]
                while todo:
                    x = todo.pop(0)
                    if x.type == 'TEX_IMAGE' and x.image: return x.image
                    todo += [l.from_node for i in x.inputs for l in i.links]
    raise RuntimeError('no base colour texture')


def prep(raw, name):
    clear()
    o = import_glb(raw)
    if len(o.data.polygons) > 30000:   # a raw download; Tripo's own retopology output is already light
        m = o.modifiers.new('dec', 'DECIMATE'); m.ratio = 20000 / len(o.data.polygons)
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='dec')
    img = base_image(o)
    if img.size[0] > 2048: img.scale(2048, 2048)
    mat = flat_mat(img)
    o.data.materials.clear(); o.data.materials.append(mat)
    os.makedirs(SRC, exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=os.path.join(SRC, name + '_src.glb'), export_format='GLB', use_selection=True,
                              export_image_format='JPEG', export_jpeg_quality=92)
    print('prep', name, len(o.data.polygons), 'faces')


def plush(img, k):
    """Softens Tripo's painted fur strokes (dark cracks under the cabin's warm, low light) towards a blurred copy, keeping
    the pupils, eye shines and other very dark or bright paint sharp."""
    import numpy as np
    W, H = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)
    b = a[..., :3].copy()
    for _ in range(3):   # a wide box blur, separable, wrapping (UV islands sit apart, so a seam bleed stays small)
        for ax in (0, 1):
            acc = np.zeros_like(b)
            for d in range(-6, 7): acc += np.roll(b, d, axis=ax)
            b = acc / 13
    lum = a[..., :3] @ np.array([.3, .6, .1], dtype=np.float32)
    keep = np.clip((.18 - lum) / .06, 0, 1) + np.clip((lum - .8) / .1, 0, 1)
    w = (k * (1 - np.clip(keep, 0, 1)))[..., None]
    a[..., :3] = a[..., :3] * (1 - w) + b * w
    img.pixels[:] = a.ravel()
    img.update()


def despike(bm, rounds, keep=frozenset()):
    """Tripo models fur as thin spiky flaps; under the cabin's low light their backs and edges catch the light as pale and
    dark shards. Each round pulls the verts that stick out of (or into) the coat, against their neighbours' average, most of
    the way back, and leaves smooth fur alone: the shards fold into the coat, the UVs (the painted fur) stay put."""
    for _ in range(rounds):
        moves = []
        for v in bm.verts:
            if v.index in keep: continue
            nb = [e.other_vert(v) for e in v.link_edges]
            if len(nb) < 3: continue
            avg = sum((x.co for x in nb), Vector()) / len(nb)
            edge = sum((x.co - v.co).length for x in nb) / len(nb)
            off = v.co - avg
            # a spike: far off its neighbours' average for its edge length, or a fold (faces round it disagree)
            fold = min((f.normal.dot(g.normal) for f in v.link_faces for g in v.link_faces), default=1.0)
            if off.length > .3 * edge or fold < -.2:
                moves.append((v, avg + off * .15))
        for v, p in moves: v.co = p
        bm.normal_update()


def flat_mat(img, name='Fur'):
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = .9
    bsdf.inputs['Metallic'].default_value = 0
    return mat


def color_mat(name, rgb, rough=.8):
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (*rgb, 1)
    bsdf.inputs['Roughness'].default_value = rough
    return mat


def srgb_to_lin(c):
    return tuple(((x + .055) / 1.055) ** 2.4 if x > .04045 else x / 12.92 for x in c)


def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e)
    e.empty_display_size = .03
    if parent:
        e.parent = parent
        e.matrix_world = Matrix.Translation(loc)
    else:
        e.location = loc
    return e


def part(src, name, faces, parent, origin, fill=True):
    """A mesh object made of `faces` (indices into src) of src, its origin at `origin` (world), under `parent`."""
    bm = bmesh.new(); bm.from_mesh(src.data); bm.faces.ensure_lookup_table()
    keep = set(faces)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context='FACES')
    if fill:   # cap the cuts, each corner taking the UV the vert already has, so the cap is the fur round it
        uvl = bm.loops.layers.uv.active
        new = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)['faces']
        newset = set(new)
        for f in new:   # one texel for the whole cap: blending corner UVs would cross the atlas (eye paint and all)
            nb = next((x for l in f.loops for x in l.vert.link_loops if x.face not in newset), None)
            if nb:
                for l in f.loops: l[uvl].uv = nb[uvl].uv
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in src.data.materials: me.materials.append(m)
    me.transform(Matrix.Translation(-Vector(origin)))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.parent = parent; o.matrix_world = Matrix.Translation(origin)
    return o


def texel(img_px, W, H, uv):
    x = min(W - 1, int(uv.x % 1 * W)); y = min(H - 1, int(uv.y % 1 * H)); k = (y * W + x) * 4
    return img_px[k:k + 3]


def cut_tail(me, tail_v):
    """The Tripo tail (curled, so the rig can't pose it) comes off: returns (its verts joined to the body, ring centre, ring radius)."""
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    tail = set(tail_v)
    ring = [v for v in bm.verts if v.index in tail and any(e.other_vert(v).index not in tail for e in v.link_edges)]
    seen = {v.index for v in ring}; todo = list(ring)
    while todo:
        v = todo.pop()
        for e in v.link_edges:
            w = e.other_vert(v)
            if w.index in tail and w.index not in seen: seen.add(w.index); todo.append(w)
    c = sum((v.co for v in ring), Vector()) / len(ring)
    r = sum((v.co - c).length for v in ring) / len(ring)
    bm.free()
    return tail, c, r   # all of it, joined to the ring or not (bits of the curl can be cut loose)


def find_eyes(samples, sc, hint=None):
    """The two biggest blobs of dark paint, found in texture space (the eyes are separate patches of the texture):
    [(centre, radius)] in 3D. samples: (point, colour, uv)."""
    G = 96
    dark = [(p, uv) for p, c, uv in samples if .3 * c[0] + .6 * c[1] + .1 * c[2] < .16]
    cells = {}
    for p, uv in dark: cells.setdefault((int(uv.x % 1 * G), int(uv.y % 1 * G)), []).append(p)
    seen, blobs = set(), []
    for k in cells:
        if k in seen: continue
        todo, blob = [k], []; seen.add(k)
        while todo:
            a = todo.pop(); blob += cells[a]
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    b = (a[0] + dx, a[1] + dy)
                    if b in cells and b not in seen: seen.add(b); todo.append(b)
        blobs.append(blob)
    blobs.sort(key=len, reverse=True)
    for d in blobs[:5]:
        m = sum(d, Vector()) / len(d); print('    blob', len(d), [round(a, 3) for a in m])
    if hint:   # (y, z offset) of each eye (output metres, head facing +X): the clean (biggest) eye, copied level to each y
        d = blobs[0]; m = sum(d, Vector()) / len(d)
        r = sorted((p - m).length for p in d)[int(len(d) * .9)] * 1.15
        return sorted(((Vector((m.x, hy, m.z + dz)), r) for hy, dz in hint), key=lambda e: -e[0].y)
    # the biggest, then the biggest that sits level with it a sensible eye-gap away
    a = blobs[0]; ma = sum(a, Vector()) / len(a)
    def pair_ok(d):
        m = sum(d, Vector()) / len(d)
        return .035 * sc / .64 < (m - ma).length < .2 * sc / .64 and abs(m.z - ma.z) < .03 * sc / .64
    b = next((d for d in blobs[1:] if pair_ok(d)), blobs[1])
    out = []
    for d in (a, b):
        m = sum(d, Vector()) / len(d)
        r = sorted((p - m).length for p in d)[int(len(d) * .9)] * 1.15
        out.append((m, r))
    out.sort(key=lambda e: -e[0].y)   # left eye (+Y) first
    return out


def sample_faces(me, faces, px, W, H, n=5):
    uv = me.uv_layers.active.data; V = me.vertices
    bary = [(a / n, b / n, 1 - a / n - b / n) for a in range(n + 1) for b in range(n + 1 - a)]
    out = []
    for f in faces:
        if len(f.vertices) != 3: continue
        li = list(f.loop_indices)
        for w in bary:
            u = sum((uv[li[k]].uv * w[k] for k in range(3)), Vector((0, 0)))
            p = sum((V[f.vertices[k]].co * w[k] for k in range(3)), Vector())
            out.append((p, texel(px, W, H, u), u))
    return out


def build(name, preview=None):
    P = MODELS[name]
    clear()
    o = import_glb(os.path.join(SRC, name + '_src.glb'))
    me = o.data
    me.transform(Matrix.Rotation(math.radians(P['rot']), 4, 'Z'))
    # one surface: weld the verts Tripo splits along UV seams (else every shard shades on its own), then ease the
    # spiky fur geometry into a plush one
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008)
    for _ in range(P.get('smooth', 1)):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=.35, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # the eyes' dark paint (and a ring round it) keeps its shape: its edge is drawn on the mesh's own folds (raw units, face to +X)
    img0 = base_image(o); W0, H0 = img0.size; px0 = img0.pixels[:]
    uvl = bm.loops.layers.uv.active; bm.verts.ensure_lookup_table()
    dark = {v.index for v in bm.verts if any(sum(c * w for c, w in zip(texel(px0, W0, H0, l[uvl].uv), (.3, .6, .1))) < .22 for l in v.link_loops)}
    hx, hz = P['head_pivot']   # only the face's dark paint: a dark stroke on a flap elsewhere is a shard like any other
    dark = {i for i in dark if bm.verts[i].co.x > hx + .08 and hz - .07 < bm.verts[i].co.z < hz + .09}
    print('  eye verts kept', len(dark))
    ring = {e.other_vert(bm.verts[i]).index for i in dark for e in bm.verts[i].link_edges}
    despike(bm, P.get('despike', 14), frozenset(dark | ring))
    free = [v for v in bm.verts if v.index not in dark and v.index not in ring]
    for _ in range(2 if P.get('despike', 14) else 0):   # then one gentle pass over the rest, so the folded-in flaps leave no creases
        bmesh.ops.smooth_vert(bm, verts=free, factor=.3, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(me); bm.free(); me.update()
    raw_h = max(v.co.z for v in me.vertices)
    sc = P['height'] / raw_h
    me.transform(Matrix.Scale(sc, 4))
    S = lambda *a: [x * sc for x in a]
    img = base_image(o); W, H = img.size; px = img.pixels[:]
    print('  texture', img.name, W, H, img.has_data, img.packed_file is not None)
    img.name = name + '_fur'
    if P.get('soften'): plush(img, P['soften'])
    o.data.materials.clear(); fur = flat_mat(img); o.data.materials.append(fur)

    V = me.vertices
    # ---- tail: cut the Tripo one off
    boxes = [P['tail']] + P.get('tail_more', [])   # each: behind x, above z, beyond y (raw units)
    tail_v = [v.index for v in V if any(v.co.x < b['x'] * sc and v.co.z > b['z'] * sc and v.co.y > b.get('y', -9) * sc for b in boxes)]
    tailset, root, troot_r = cut_tail(me, tail_v)
    print(name, 'tail', len(tailset), 'verts cut; root', [round(a, 3) for a in root], 'r', round(troot_r, 3))
    tail_cols = []

    me.calc_loop_triangles()
    (nx0, nz0), (nx1, nz1) = [S(*p) for p in P['neck']]
    ndir = Vector((nx1 - nx0, nz1 - nz0)).normalized()
    nside = lambda c: (c.x - nx0) * ndir.y - (c.z - nz0) * ndir.x   # > 0: in front of the neck line (head side)
    if nside(Vector((10, 0, nz0))) < 0: nside_s = -1
    else: nside_s = 1
    # ---- face the head forward: Tripo poses tend to turn it. The eyes (dark paint in front of the neck) give the yaw;
    # verts in front of the neck turn by it about the head pivot, ramping in over the first few cm so the neck bends.
    hp = Vector((P['head_pivot'][0] * sc, 0, P['head_pivot'][1] * sc))
    front = [f for f in me.polygons if nside(f.center) * nside_s > 0 and f.center.x > hp.x]
    (ca, _), (cb, _) = find_eyes(sample_faces(me, front, px, W, H, 3), sc)
    yaw = math.atan2(ca.x - cb.x, ca.y - cb.y)   # 0 when the eyes sit side by side across Y
    mid = (ca + cb) / 2
    turn = Matrix.Rotation(yaw, 3, 'Z')
    for v in V:
        hs = nside(v.co) * nside_s
        if hs <= 0: continue
        k = min(1.0, hs / (.04 * sc / .64))
        v.co = hp + Matrix.Rotation(yaw * k, 3, 'Z') @ (v.co - hp)
    print('  head turned by', round(math.degrees(yaw), 1), 'deg')
    me.update()

    # ---- per-face parts
    L = P['legs']; fx0, fx1 = S(*L['front']); bx0, bx1 = S(*L['back']); ltop, hip = S(L['top'], L['hip'])
    ear_z = P['ear_z'] * sc
    NT = 7; seg = P['tail_len'] / NT
    groups = {k: [] for k in ['torso', 'head', 'EarL', 'EarR', 'LegFL', 'LegFR', 'LegBL', 'LegBR'] }
    for f in me.polygons:
        c = f.center
        if any(v in tailset for v in f.vertices):
            tail_cols.append(f.index)
            continue
        hs = nside(c) * nside_s
        if hs > 0:
            if c.z > ear_z and abs(c.y) > .02 * sc / .64:
                groups['EarL' if c.y > 0 else 'EarR'].append(f.index)
                if c.z < ear_z + OV: groups['head'].append(f.index)
            else:
                groups['head'].append(f.index)
            if hs < OV: groups['torso'].append(f.index)
            continue
        leg = None
        if c.z < ltop:
            if fx0 <= c.x <= fx1: leg = 'LegF' + ('L' if c.y > 0 else 'R')
            elif bx0 <= c.x <= bx1: leg = 'LegB' + ('L' if c.y > 0 else 'R')
        if leg:
            groups[leg].append(f.index)
            if c.z > ltop - OV: groups['torso'].append(f.index)
        else:
            groups['torso'].append(f.index)
            if ltop <= c.z < ltop + OV:
                for nm, (a, b) in (('LegF', (fx0, fx1)), ('LegB', (bx0, bx1))):
                    if a <= c.x <= b: groups[nm + ('L' if c.y > 0 else 'R')].append(f.index)
    for k, g in groups.items(): print(' ', k, len(g))

    # ---- hierarchy
    pz = P['pivot_z'] * sc
    cat = empty('Cat', (0, 0, 0))
    body = empty('Body', (0, 0, pz), cat)
    empty('Belly', (0, 0, P['belly'] * sc), body)
    part(o, 'CatTorso', groups['torso'], body, (0, 0, pz))
    head = empty('Head', hp, body)
    part(o, 'CatHead', groups['head'], head, hp)
    for e in ('EarL', 'EarR'):
        fs = groups[e]
        if not fs: continue
        base = [me.polygons[i].center for i in fs]
        zb = min(c.z for c in base)
        foot = [c for c in base if c.z < zb + .02]
        piv = sum(foot, Vector()) / len(foot)
        ep = empty(e, piv, head)
        part(o, e + 'Mesh', fs, ep, piv, fill=False)   # no cap: a flat one sticks out past the curve of the head
    for lg in ('LegFL', 'LegFR', 'LegBL', 'LegBR'):
        fs = groups[lg]
        cs = [me.polygons[i].center for i in fs]
        m = sum(cs, Vector()) / len(cs)
        piv = Vector((m.x, m.y, hip))
        lp = empty(lg, piv, body)
        part(o, lg + 'Mesh', fs, lp, piv)
    # tail: fluffy overlapping beads on the rig's chain, in the Tripo tail's own colours (stripes, cream tip)
    uvl = me.uv_layers.active.data
    cols = []
    for fi in tail_cols:
        f = me.polygons[fi]
        cols.append(texel(px, W, H, uvl[f.loop_indices[0]].uv))
    cols.sort(key=lambda c: .3 * c[0] + .6 * c[1] + .1 * c[2])
    pick = lambda q: [sum(c[k] for c in cols[int(len(cols) * q):int(len(cols) * q) + max(1, len(cols) // 10)]) / max(1, len(cols[int(len(cols) * q):int(len(cols) * q) + max(1, len(cols) // 10)])) for k in range(3)]
    fur_m, dark_m, tip_m = [color_mat(n, srgb_to_lin(pick(q)), .9) for n, q in (('TailFur', .5), ('TailDark', .15), ('TailTip', .93))]
    r0 = P['tail_r'] * sc if 'tail_r' in P else troot_r * .8
    root = Vector((P['tail_root'][0] * sc, 0, P['tail_root'][1] * sc))
    parent = body
    for i in range(NT):
        piv = root + Vector((-i * seg, 0, 0))
        tp = empty('Tail%d' % i, piv, parent)
        r = r0 * (1 - .25 * i / (NT - 1))
        m = tip_m if i == NT - 1 else (dark_m if i % 2 else fur_m)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=1)
        b = bpy.context.active_object; b.name = 'TailSeg%d' % i
        b.data.transform(Matrix.Diagonal((seg * 1.35, r, r, 1)))
        b.data.materials.append(m)
        b.parent = tp; b.matrix_world = Matrix.Translation(piv + Vector((-seg * .5, 0, 0)))
        parent = tp
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=r0 * .62)
    b = bpy.context.active_object; b.name = 'TailTip'; b.data.materials.append(tip_m)
    b.parent = parent; b.matrix_world = Matrix.Translation(root + Vector((-NT * seg + seg * .1, 0, 0)))

    # ---- face: eyes from the texture's dark paint, lids for blinks, an open mouth
    head_faces = [me.polygons[i] for i in groups['head']]
    samples = [(p, c, None) for p, c, u in sample_faces(me, [f for f in head_faces if f.center.x > hp.x], px, W, H)]
    eyes = find_eyes([(p, c, u) for p, c, u in sample_faces(me, [f for f in head_faces if f.center.x > hp.x], px, W, H)], sc, P.get('eye_y'))
    for m, r in eyes: print('  eye', [round(a, 3) for a in m], 'r', round(r, 3))
    rr = max(r for m, r in eyes) if 'eye_y' not in P else min(r for m, r in eyes)
    rr = P.get('eye_r', rr)
    eyes = [(m + Vector((0, 0, P.get('eye_dz', 0))), r) for m, r in eyes]
    eyes = [(m, rr) for m, r in eyes]   # one size for both
    eo = empty('EyesOpen', hp, head)
    es = empty('EyesShut', hp, head)
    uvl = me.uv_layers.active.data
    bvh = BVHTree.FromPolygons([v.co for v in V], [tuple(f.vertices) for f in head_faces])
    # lids: one fur colour for both, from just above the eyes
    above = sorted((c for p, c, f in samples for m, r in eyes if r * 1.3 < (p - m).length < r * 2.2 and p.z > m.z + r * .5),
                   key=lambda c: .3 * c[0] + .6 * c[1] + .1 * c[2])
    lid_m = color_mat('Lid', srgb_to_lin(above[len(above) // 2]), .9)
    INK = color_mat('Ink', srgb_to_lin((.12, .08, .07)), .5)
    for (m, r), sfx in zip(eyes, ('L', 'R')):
        empty('Pupil' + sfx, m, eo)
        # a disc of rings laid onto the head round the eye, a hair proud of it (independent of how fine the mesh is)
        # cats' eyes look forward and a little outward (the mesh round a sunken eye can point anywhere)
        mid_y = sum(e[0].y for e in eyes) / 2
        nrm = Vector((1, (m.y - mid_y) / max(1e-6, r) * .25, .15)).normalized()
        print('  lid normal', [round(a, 2) for a in nrm])
        ta = nrm.cross(Vector((0, 0, 1))).normalized(); tb = ta.cross(nrm).normalized()
        RN, SG = 5, 18
        def surf(q):   # ray onto the head along -nrm, else the nearest point
            h = bvh.ray_cast(q + nrm * .1, -nrm)
            return (h[0], h[2]) if h[0] else bvh.find_nearest(q)[0:3:2]
        def uv_at(pt, fi):
            f = head_faces[fi]; cs = [V[i].co for i in f.vertices]
            w = poly_3d_calc(cs, pt)
            return sum((uvl[f.loop_indices[k]].uv * w[k] for k in range(len(cs))), Vector((0, 0)))
        vs, uvs = [], []
        R = r * 1.3
        for ri in range(RN + 1):
            for k in range(SG if ri else 1):
                g = k / SG * 2 * math.pi; rho = R * ri / RN
                dirv = ta * math.cos(g) + tb * math.sin(g)
                pnt, _ = surf(m + dirv * rho)
                vs.append(pnt + nrm * .007 * sc / .64 - m)
                # the fur just outside the eye, folded in over it: seamless at the rim
                fp, fi = surf(m + dirv * (R * 1.2 + (R - rho) * .8))
                uvs.append(uv_at(fp, fi))
        fs = [(0, 1 + k, 1 + (k + 1) % SG) for k in range(SG)]
        for ri in range(1, RN):
            o0, o1 = 1 + (ri - 1) * SG, 1 + ri * SG
            fs += [(o0 + k, o1 + k, o1 + (k + 1) % SG, o0 + (k + 1) % SG) for k in range(SG)]
        lme = bpy.data.meshes.new('Lid' + sfx); lme.from_pydata(vs, [], fs)
        ul = lme.uv_layers.new(name='UVMap')
        for poly in lme.polygons:
            for li in poly.loop_indices: ul.data[li].uv = uvs[lme.loops[li].vertex_index]
        lme.update()
        if lme.polygons[0].normal.dot(nrm) < 0: lme.flip_normals()
        lid = bpy.data.objects.new('Lid' + sfx, lme); bpy.context.scene.collection.objects.link(lid)
        lid.parent = es; lid.matrix_world = Matrix.Translation(m)
        lid.data.materials.append(lid_m)
        # closed-eye line: a soft downward curve across the lid
        side = nrm.cross(Vector((0, 0, 1))).normalized()
        pts = []
        for k in range(9):
            t = k / 8 * 2 - 1
            q = m + side * t * r * .85 + Vector((0, 0, -1)) * (1 - t * t) * r * .3 + Vector((0, 0, r * .1))
            hit = bvh.find_nearest(q)
            pts.append(hit[0] + nrm * .006 * sc / .64)
        tube('Lash' + sfx, pts, r * .07, INK, es)
    # mouth: under the nose, a dark oval the rig opens by scaling
    pink = [p for p, c, f in samples if c[0] > .6 and c[0] - c[1] > .25 and c[2] > .25 and abs(p.y) < .03 * sc / .64]
    if pink:
        nose = max(pink, key=lambda p: p.x)
    else:
        nose = max((p for p, c, f in samples if abs(p.y) < .02), key=lambda p: p.x)
    mq = nose + Vector((0, 0, -.045 * sc / .64))
    hit = bvh.ray_cast(mq + Vector((.2, 0, 0)), Vector((-1, 0, 0)))
    mpos = hit[0] if hit[0] else mq
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=1)
    mo = bpy.context.active_object; mo.name = 'MouthOpen'
    rw = .016 * sc / .64
    mo.data.transform(Matrix.Diagonal((rw * .45, rw, rw * .8, 1)))
    mo.data.materials.append(color_mat('MouthIn', srgb_to_lin((.45, .16, .16)), .5))
    mo.parent = head; mo.matrix_world = Matrix.Translation(mpos)
    print('  nose', [round(a, 3) for a in nose], 'mouth', [round(a, 3) for a in mpos])

    bpy.data.objects.remove(o)
    for ob in bpy.context.scene.objects:
        if ob.type == 'MESH':
            for p in ob.data.polygons: p.use_smooth = True
    out = os.path.join(OUT, name + '_tripo.glb')
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True,
                              export_image_format='JPEG', export_jpeg_quality=92, export_apply=True)
    print('wrote', out)
    if preview: render_previews(name, preview)


def tube(name, pts, r, mat, parent, seg=6):
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        a = t.cross(Vector((0, 0, 1)));
        a = a.normalized() if a.length > 1e-5 else Vector((1, 0, 0))
        b = t.cross(a).normalized()
        rr = r * (.55 + .45 * math.sin(i / (n - 1) * math.pi))
        for k in range(seg):
            g = k / seg * 2 * math.pi
            vs.append(p + (a * math.cos(g) + b * math.sin(g)) * rr)
    for i in range(n - 1):
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat)
    mw = o.matrix_world.copy(); o.parent = parent; o.matrix_world = mw
    return o


def render_previews(name, d):
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = eng; break
        except TypeError: pass
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs['Color'].default_value = (.6, .6, .65, 1); bg.inputs['Strength'].default_value = 1.2
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sc.collection.objects.link(sun)
    sun.rotation_euler = (.6, .3, .8); sun.data.energy = 2.5
    sc.render.resolution_x = sc.render.resolution_y = 640
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = .95
    tgt = Vector((0, 0, .28))
    for vn, d3 in (('side', (0, -1, 0)), ('front', (1, -.15, .1)), ('tq', (1, -1, .5)), ('under', (.3, -1, -.15)), ('back', (-1, .6, .4))):
        dv = Vector(d3).normalized(); cam.location = tgt + dv * 3
        cam.rotation_euler = (-dv).to_track_quat('-Z', 'Y').to_euler()
        for shut in (False, True):
            for ob in sc.objects:
                if ob.name == 'MouthOpen': ob.hide_render = True
                if ob.parent and ob.parent.name == 'EyesShut': ob.hide_render = not shut
                if ob.parent and ob.parent.name == 'EyesOpen': ob.hide_render = shut
            sc.render.filepath = os.path.join(d, '%s_%s%s.png' % (name, vn, '_shut' if shut else ''))
            bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    if a[0] == 'prep': prep(a[1], a[2])
    else: build(a[1], a[2] if len(a) > 2 else None)
