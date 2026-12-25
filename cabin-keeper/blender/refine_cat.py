"""Biscuit's clean coat: the raw Tripo cat (tripo/cat_full.glb) made whole, even and a little cuter, before build_cat_rigged.py skins her.

  blender -b --factory-startup --python cabin-keeper/blender/refine_cat.py
      writes blender/tripo/cat_refined.glb, in metres, facing +X, which `build_cat_rigged.py -- cat` then reads

Tripo's fur is torn flaps: chips in the ears, slivers on the cheeks, a bib like shredded paper, one eye smaller than the other.
Here her head is levelled and its better half (her right) mirrored, both are fused with the body into one closed skin, and
her own paint, roughness and fur relief are baked from the Tripo mesh onto it. Then the skin is shaped (`cuter`).
"""
import bpy, bmesh, math, os, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_cat_tripo import MODELS, SRC, base_image, find_eyes, sample_faces
from build_cat_rigged import import_full, smooth

P = MODELS['cat']


def turned():
    """The Tripo mesh in metres, its head turned to the front and levelled. Returns it, the head's `hs` measure and its middle y."""
    o = import_full(os.path.join(SRC, 'cat_full.glb'))
    me = o.data; V = me.vertices
    me.transform(Matrix.Rotation(math.radians(P['rot']), 4, 'Z'))
    sc = P['height'] / max(v.co.z for v in V)
    me.transform(Matrix.Scale(sc, 4))
    global SCALE; SCALE = sc
    img = base_image(o); W, H = img.size; px = img.pixels[:]
    (nx0, nz0), (nx1, nz1) = [(a * sc, b * sc) for a, b in P['rig_neck']]
    d = Vector((nx1 - nx0, nz1 - nz0)).normalized()
    side = lambda c: (c.x - nx0) * d.y - (c.z - nz0) * d.x
    ns = -1 if side(Vector((10, 0, nz0))) < 0 else 1
    hs = lambda c: side(c) * ns
    hp = Vector((P['rig_head'][0] * sc, 0, P['rig_head'][1] * sc))
    tail = {v.index for v in V if any(v.co.x < b['x'] * sc and v.co.z > b['z'] * sc for b in [P['tail']] + P['tail_more'])}

    def turn(axis, a):
        rots = [Matrix.Rotation(0 if v.index in tail else a * smooth(-.035, .02, hs(v.co)), 3, axis) for v in V]
        nrm = [rots[l.vertex_index] @ me.corner_normals[l.index].vector for l in me.loops]
        for v in V: v.co = hp + rots[v.index] @ (v.co - hp)
        me.normals_split_custom_set(nrm); me.update()
    def eyes():
        front = [f for f in me.polygons if hs(f.center) > 0 and f.center.x > hp.x]
        return [m for m, r in find_eyes(sample_faces(me, front, px, W, H, 3), sc)]
    a, b = eyes(); turn('Z', math.atan2(a.x - b.x, a.y - b.y))
    a, b = eyes(); turn('X', -math.atan2(a.z - b.z, a.y - b.y))
    a, b = eyes(); print('eyes', a[:], b[:])
    return o, hs, (a.y + b.y) / 2


VOX = .003     # the field's step, metres


def solidity(me, lo, dims):
    """How far inside the cat each grid point is (winding number: 1 in, 0 out). Holes and loose flaps hardly move it, where
    a voxel remesh falls to pieces on them. Worked out near the skin; further off the nearest coarse value does."""
    n = len(me.vertices); co = np.empty(n * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    tri = np.array([f.vertices[:] for f in me.polygons]); T = co[tri]
    def wind(p):
        out = np.empty(len(p), np.float32)
        def part(s):   # small batches stay in the processor's cache, and numpy lets threads run side by side
            v = T[None] - p[s:s + 100, None, None]
            l = np.sqrt((v * v).sum(-1)); a, b, c = v[:, :, 0], v[:, :, 1], v[:, :, 2]; la, lb, lc = l[..., 0], l[..., 1], l[..., 2]
            det = (a[..., 0] * (b[..., 1] * c[..., 2] - b[..., 2] * c[..., 1]) - a[..., 1] * (b[..., 0] * c[..., 2] - b[..., 2] * c[..., 0])
                   + a[..., 2] * (b[..., 0] * c[..., 1] - b[..., 1] * c[..., 0]))
            den = la * lb * lc + (a * b).sum(-1) * lc + (b * c).sum(-1) * la + (c * a).sum(-1) * lb
            out[s:s + 100] = np.arctan2(det, den).sum(1) / (2 * math.pi)
        with ThreadPoolExecutor(max(1, (os.cpu_count() or 2) // 2)) as pool: list(pool.map(part, range(0, len(p), 100)))
        return out
    K = 4
    cd = [d // K + 1 for d in dims]
    g = np.stack(np.meshgrid(*[np.arange(d) for d in cd], indexing='ij'), -1).reshape(-1, 3)
    cw = wind((lo + g * VOX * K).astype(np.float32)).reshape(cd)
    near = np.zeros(dims, bool)   # within 3 steps of the skin
    for t in T:
        m = max(2, int(max(np.linalg.norm(t[1] - t[0]), np.linalg.norm(t[2] - t[0]), np.linalg.norm(t[2] - t[1])) / VOX) + 1)
        i, j = np.meshgrid(np.arange(m + 1), np.arange(m + 1)); k = i + j <= m; i, j = i[k] / m, j[k] / m
        q = np.rint((t[0] + i[:, None] * (t[1] - t[0]) + j[:, None] * (t[2] - t[0]) - lo) / VOX).astype(int)
        near[q[:, 0], q[:, 1], q[:, 2]] = True
    for _ in range(3):
        for ax in range(3): near = near | np.roll(near, 1, ax) | np.roll(near, -1, ax)
    ix = np.stack(np.meshgrid(*[np.arange(d) for d in dims], indexing='ij'), -1)
    c = np.minimum(np.rint(ix / K).astype(int), np.array(cd) - 1)
    F = (cw[c[..., 0], c[..., 1], c[..., 2]] > .5).astype(np.float32)
    print('  field', dims, int(near.sum()), 'points near the skin')
    F[near] = wind((lo + ix[near] * VOX).astype(np.float32))
    return np.clip(F, 0, 1)


def blur(F, s):
    r = int(3 * s + 1); k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in range(3): F = sum(w * np.roll(F, i - r, ax) for i, w in enumerate(k))
    return F.astype(np.float32)


def surface(F, lo, level=.5):
    """The skin where the field crosses `level`, as even quads (surface nets)."""
    S = F > level
    A = np.zeros([d - 1 for d in F.shape] + [3], np.float32); C = np.zeros(A.shape[:3], np.float32)
    cs = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    at = lambda G, c: G[tuple(slice(c[x], G.shape[x] - 1 + c[x]) for x in range(3))]
    for a in cs:
        for ax in range(3):
            if a[ax]: continue
            b = tuple(1 if x == ax else a[x] for x in range(3))
            fa, fb = at(F, a), at(F, b); x = (fa > level) != (fb > level)
            t = np.where(x, (level - fa) / np.where(x, fb - fa, 1), 0)
            for d in range(3): A[..., d] += np.where(x, a[d] + (t if d == ax else 0), 0)
            C += x
    on = C > 0; idx = np.full(C.shape, -1); idx[on] = np.arange(on.sum())
    vs = (np.argwhere(on) + A[on] / C[on][:, None]) * VOX + lo
    quads = []
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        sl = [slice(None)] * 3; sl[ax] = slice(0, -1); s2 = list(sl); s2[ax] = slice(1, None)
        x = np.argwhere(S[tuple(sl)] != S[tuple(s2)]); x = x[(x[:, u] > 0) & (x[:, v] > 0)]
        eu, ev = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
        q = np.stack([idx[tuple(p.T)] for p in (x - eu - ev, x - ev, x, x - eu)], 1)
        inn = S[tuple(x.T)]; q[~inn] = q[~inn][:, ::-1]; quads.append(q)
    q = np.concatenate(quads); q = q[(q >= 0).all(1)]
    return vs, q


def add(name, me):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


def ramp(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k)


def skin(src, hs, mid, cache=None):
    """One closed, even skin over the Tripo cat, still in its shape, her head's right half mirrored to the left."""
    me = src.data
    co = np.array([v.co[:] for v in me.vertices]); pad = 8 * VOX
    lo = co.min(0) - pad
    lo[1] = mid - math.ceil((max(co[:, 1].max() - mid, mid - co[:, 1].min()) + pad) / VOX) * VOX   # `mid` lies on the grid
    dims = [int(math.ceil((co[:, 0].max() + pad - lo[0]) / VOX)) + 1, int(round(2 * (mid - lo[1]) / VOX)) + 1, int(math.ceil((co[:, 2].max() + pad - lo[2]) / VOX)) + 1]
    if cache and os.path.exists(cache): F = np.load(cache)
    else:
        F = solidity(me, lo, dims)
        if cache: np.save(cache, F)
    X, Y, Z = np.meshgrid(*[lo[i] + np.arange(dims[i]) * VOX for i in range(3)], indexing='ij')
    H0, Hx, Hz = hs(Vector()), hs(Vector((1, 0, 0))), hs(Vector((0, 0, 1)))
    HS = H0 + (Hx - H0) * X + (Hz - H0) * Z
    headness = ramp(-.012, .012, HS) * (X > -.12)
    even = np.where(Y > mid, F[:, ::-1], F)
    F = F * (1 - headness) + even * headness
    fine, soft = blur(F, .8), blur(F, 1.9)   # fur flaps melt into the coat; paws, muzzle, eyes and ears keep their shape
    keep = np.maximum(ramp(.115, .085, Z) * (X > -.2), np.maximum(headness * ramp(.27, .29, X), headness * ramp(.47, .485, Z)))
    keep = np.maximum(keep, ramp(.115, .085, Z))
    vs, q = surface(soft * (1 - keep) + fine * keep, lo)
    m = bpy.data.meshes.new('Biscuit'); m.from_pydata([Vector(v) for v in vs.tolist()], [], q.tolist()); m.update()
    bm = bmesh.new(); bm.from_mesh(m)
    seen, best = set(), []
    for v in bm.verts:   # her, without the crumbs
        if v in seen: continue
        seen.add(v); todo, isle = [v], []
        while todo:
            a = todo.pop(); isle.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen: seen.add(b); todo.append(b)
        if len(isle) > len(best): best = isle
    best = set(best); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in best], context='VERTS')
    for f in bm.faces: f.smooth = True
    bm.to_mesh(m); bm.free()
    print('  skin', len(m.polygons), 'quads')
    return add('Biscuit', m)


FACES = 16000


def even_out(o, hs, mid):
    """Smooth the ears (Tripo's chips sat in them) and the coat's last ripples, then thin the mesh to FACES triangles and unwrap it."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    ears = [v for v in bm.verts if hs(v.co) > 0 and v.co.z > .475]
    for i in range(16):   # Taubin's pairs: smooths without shrinking
        for f in (.5, -.52): bmesh.ops.smooth_vert(bm, verts=ears, factor=f, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    face = [v for v in bm.verts if hs(v.co) > 0 and v.co.z <= .475]
    for i in range(4):
        for f in (.5, -.52): bmesh.ops.smooth_vert(bm, verts=face, factor=f, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    n = len(bm.faces); bm.to_mesh(o.data); bm.free()
    m = o.modifiers.new('m', 'DECIMATE'); m.ratio = FACES / n
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear(); o.data = me; me.name = 'Biscuit'
    for f in me.polygons: f.use_smooth = True
    pick(o); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(75), island_margin=.003, area_weight=.3)
    bpy.ops.object.mode_set(mode='OBJECT')
    print('  thinned to', len(me.polygons))


def pick(o, *more):
    bpy.ops.object.select_all(action='DESELECT')
    for x in (o, *more): x.hide_set(False); x.hide_viewport = x.hide_render = False; x.select_set(True)
    bpy.context.view_layer.objects.active = o


def mirrored(me, mid):
    """A mirror image across y = mid, custom normals and texture with it."""
    m = me.copy()
    nrm = [Vector((c.vector.x, -c.vector.y, c.vector.z)) for c in me.corner_normals]
    for v in m.vertices: v.co.y = 2 * mid - v.co.y
    loops = [list(f.loop_indices) for f in m.polygons]
    m.flip_normals()
    uv = [u.uv.copy() for u in me.uv_layers.active.data]
    out = [None] * len(nrm)   # flip_normals keeps each face's first corner and turns the rest round
    for ls in loops:
        for a, b in zip(ls, [ls[0]] + ls[:0:-1]): out[a] = nrm[b]; m.uv_layers.active.data[a].uv = uv[b]
    m.normals_split_custom_set(out); m.update()
    return m


def sources(src, hs, mid):
    """What to bake from: the Tripo mesh without her head's left half, and the right half mirrored in its place."""
    side = lambda c: hs(c) > -.006 and c.x > -.12
    out = []
    for flip in (False, True):
        me = mirrored(src.data, mid) if flip else src.data.copy()
        nrm = [c.vector.copy() for c in me.corner_normals]
        gone = {f.index for f in me.polygons if (f.center.y > mid + .002 if not flip else f.center.y < mid - .002) and side(f.center) or (flip and not side(f.center))}
        nrm = [nrm[l] for f in me.polygons if f.index not in gone for l in f.loop_indices]
        bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in gone], context='FACES'); bm.to_mesh(me); bm.free()
        me.normals_split_custom_set(nrm)
        out.append(add('From', me))
    return out


def bake(o, src, froms):
    """Her colour, roughness and relief off the Tripo mesh into three new maps, and the material that carries them."""
    sm = src.data.materials[0]; nt = sm.node_tree
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    tex = {k: next(n for n in nt.nodes if n.type == 'TEX_IMAGE' and k in n.image.name) for k in ('basecolor', '_rm', 'normal')}
    nm = sm.name; sm.name = 'tripo'; mat = sm.copy(); mat.name = nm; o.data.materials.clear(); o.data.materials.append(mat)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.use_denoising = False
    b = sc.render.bake; b.use_selected_to_active = True; b.cage_extrusion = .012; b.max_ray_distance = .03; b.margin = 12; b.use_clear = True
    em = nt.nodes.new('ShaderNodeEmission')
    for k, t in tex.items():
        nm = t.image.name; t.image.name = 'tripo ' + k; img = bpy.data.images.new(nm, *t.image.size, alpha=False); img.colorspace_settings.name = t.image.colorspace_settings.name
        n = next(n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image == t.image); n.image = img
        mat.node_tree.nodes.active = n
        if k == 'normal': nt.links.new(bsdf.outputs[0], out.inputs[0])
        else: nt.links.new(t.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
        pick(o, *froms); bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type='NORMAL' if k == 'normal' else 'EMIT')
        img.pack(); print('  baked', k)
    nt.nodes.remove(em); nt.links.new(bsdf.outputs[0], out.inputs[0])


def grid_of(img):
    W, H = img.size; a = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(a); return a.reshape(H, W, 4)


def fill(a, ok):
    """Fill every texel not `ok` from the nearest good ones, coarse to fine."""
    if min(a.shape[:2]) <= 4 or ok.all():
        return np.where(ok[..., None], a, (a * ok[..., None]).sum((0, 1)) / max(1, ok.sum()))
    w = ok.astype(np.float32); H, W = w.shape
    pool = lambda x: x.reshape(H // 2, 2, W // 2, 2, *x.shape[2:]).sum((1, 3))
    n = pool(w); low = fill(pool(a * w[..., None]) / np.maximum(n, 1)[..., None], n > 0)
    up = low.repeat(2, 0).repeat(2, 1)
    return np.where(ok[..., None], a, (up + np.roll(up, 1, 0) + np.roll(up, 1, 1) + np.roll(up, (1, 1), (0, 1))) / 4)


def self_bake(o, size, socket):
    """A map of something `o` itself knows at each texel: 'Position' (metres; alpha 1 where her skin is)."""
    mat = o.data.materials[0]; nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    em = nt.nodes.new('ShaderNodeEmission'); geo = nt.nodes.new('ShaderNodeNewGeometry'); t = nt.nodes.new('ShaderNodeTexImage')
    img = bpy.data.images.new('self', size, size, alpha=True, float_buffer=True); img.colorspace_settings.name = 'Non-Color'; t.image = img
    nt.links.new(geo.outputs[socket], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0]); nt.nodes.active = t
    pick(o); b = bpy.context.scene.render.bake; b.use_selected_to_active = False; b.margin = 0
    bpy.ops.object.bake(type='EMIT')
    a = grid_of(img).copy()
    for n in (em, geo, t): nt.nodes.remove(n)
    nt.links.new(bsdf.outputs[0], out.inputs[0]); bpy.data.images.remove(img)
    return a


def nearest(pos, a, good, want):
    """The colour of the good skin round each wanted texel, nearest first, in space."""
    g = np.argwhere(good[::3, ::3]) * 3; kd = KDTree(len(g)); gp = pos[g[:, 0], g[:, 1], :3]; gc = a[g[:, 0], g[:, 1], :3]
    for i, p in enumerate(gp.tolist()): kd.insert(p, i)
    kd.balance(); out = []
    for p in pos[want][:, :3].tolist():
        hit = kd.find_n(p, 12); w = np.array([1 / (d + 2e-4) for _, _, d in hit]); out.append(w @ gc[[i for _, i, _ in hit]] / w.sum())
    return out


def mean(a, ok, r):
    """Box mean of `a` over the texels that are `ok`."""
    def box(x):
        for ax in (0, 1):
            s = np.cumsum(x, ax, dtype=np.float64); x = (np.roll(s, -r, ax) - np.roll(s, r + 1, ax)) / (2 * r + 1)
        return x
    return box(a * ok) / np.maximum(box(ok.astype(np.float32)), 1e-3)


def clean_paint(o, hs, mid):
    """Where a ray found no Tripo skin (the holes in her throat and shoulders) or the dark underside of a flap in her cream bib,
    the fur round it goes on."""
    pos = self_bake(o, 4096, 'Position'); on = pos[..., 3] > .5; X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]
    H0, Hx, Hz = hs(Vector()), hs(Vector((1, 0, 0))), hs(Vector((0, 0, 1)))
    HS = H0 + (Hx - H0) * X + (Hz - H0) * Z
    tex = {k: next(n.image for n in o.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE' and k in n.image.name) for k in ('basecolor', '_rm', 'normal')}
    c = grid_of(tex['basecolor']).copy(); rgb = c[..., :3]
    lum = rgb @ np.array((.3, .6, .1), np.float32)
    bad = on & (lum < .16) & ((HS < .004) | (X < .22))          # nothing on her but eyes, lips and nose is this dark
    far = fill(rgb, on & ~bad); lum2 = far @ np.array((.3, .6, .1), np.float32)
    around = mean(lum2, on & ~bad, 40)
    bib = on & (HS < .01) & (X > .13) & (Z > .14) & (around > .62)
    bad |= bib & (lum2 < around - .09)
    # slivers and chips anywhere else in the coat, clear of her eyes, nose, lips, ears and toes
    near = np.zeros(on.shape, bool)
    for y in (-.047, .047): near |= (Y - mid - y) ** 2 + (Z - .4323) ** 2 < .034 ** 2
    near |= (np.abs(Y - mid) < .017) & (Z < .42); near |= (np.abs(Y - mid) < .031) & (Z > .358) & (Z < .384); near &= (HS > 0) & (X > .25)
    ears = (HS > 0) & (Z > .475) & (X > -.12); near |= ears | (Z < .07)
    bad |= on & ~near & (np.abs(lum2 - mean(lum2, on & ~bad, 16)) > .085)
    # what is left of the whiskers Tripo painted: real ones grow there
    bad |= on & ~near & (HS > 0) & (X > .24) & (Z > .335) & (Z < .41) & (lum2 - mean(lum2, on & ~bad, 24) > .03)
    for _ in range(5): bad |= np.roll(bad, 1, 0) | np.roll(bad, -1, 0) | np.roll(bad, 1, 1) | np.roll(bad, -1, 1)
    print('  mended', int((bad & on).sum()), 'of', int(on.sum()), 'texels')
    for k, im in tex.items():
        a = grid_of(im).copy(); s = 4096 // im.size[0]
        good = (on & ~bad)[::s, ::s]
        if k == 'basecolor':   # from the nearest good fur on her, not the nearest in the texture: that may be another part of her
            for q, v in zip(np.argwhere(on & bad), nearest(pos, a, on & ~bad, on & bad)): a[q[0], q[1], :3] = v
            good = on
        a[..., :3] = fill(a[..., :3], good)
        if k == 'normal':   # only the strands: not the tilt of each torn flap, nor the crack along its edge
            n = a[..., :3] * 2 - 1
            for d in (0, 1):
                t = n[..., d] / np.maximum(n[..., 2], .3)
                t = mean(t, on[::s, ::s], 1) - mean(t, on[::s, ::s], 9); n[..., d] = np.where(ears[::s, ::s], .2, .8) * .17 * np.tanh(t / .17)
            n[..., 2] = 1; n /= np.linalg.norm(n, axis=-1, keepdims=True)
            a[..., :3] = fill(n * .5 + .5, on[::s, ::s])
        if k == '_rm':   # each torn flap had its own gloss; only her eyes keep theirs
            wet = np.zeros(on.shape, bool)
            for y in (-.047, .047): wet |= (Y - mid - y) ** 2 + (Z - .4323) ** 2 < .026 ** 2
            wet &= (HS > 0) & (X > .25)
            a[..., :3] = np.where(wet[::s, ::s, None], a[..., :3], np.array((1, .82, 0)))
            a[..., :3] = fill(a[..., :3], on[::s, ::s])
        im.pixels.foreach_set(a.ravel()); im.update(); im.pack()


def cuter(o, hs, mid):
    """Kitten proportions, eased in so nothing tears: a bigger head, rounder cheeks, larger eyes set a little lower, a shorter muzzle,
    lips turned up at the corners, shorter ears, soft round paws and a plumper tail."""
    V = o.data.vertices; co = np.array([v.co[:] for v in V]); no = np.array([v.normal[:] for v in V])
    H = np.array([hs(v.co) for v in V]); front = co[:, 0] > -.12
    gs = lambda c, r, p=co: np.exp(-((p - np.array(c)) ** 2 / np.array(r) ** 2).sum(1))
    # eyes: spread the skin round each middle, in the face's plane
    for y in (-.047, .047):
        c = np.array((.311, mid + y, .4323)); d = co - c; r = np.hypot(d[:, 1], d[:, 2])
        k = ramp(.050, .020, r) * (co[:, 0] > .22)
        co[:, 1] += d[:, 1] * .16 * k; co[:, 2] += d[:, 2] * .16 * k - .003 * k
    # muzzle back and in, corners of the mouth up
    k = gs((.345, mid, .385), (.05, .045, .035)) * (H > 0); co[:, 0] -= .012 * k
    for s in (-1, 1):
        co[:, 2] += .0035 * gs((.325, mid + s * .025, .368), (.03, .010, .012)) * (H > 0)
        k = gs((.255, mid + s * .095, .372), (.07, .06, .05)) * (H > 0); co += no * (.009 * k)[:, None]   # cheeks
    # ears
    k = ramp(.485, .53, co[:, 2]) * (H > 0) * front; co[:, 2] -= (co[:, 2] - .485) * .14 * k
    # the whole head
    hp = np.array((P['rig_head'][0], 0, P['rig_head'][1])) * SCALE; hp[1] = mid
    k = ramp(-.02, .05, H) * front; co += (co - hp) * (.11 * k)[:, None]
    # paws and tail
    k = ramp(.07, .035, co[:, 2]); co[:, :2] += no[:, :2] * (.0035 * k)[:, None]
    k = ramp(-.27, -.31, co[:, 0]) * ramp(.30, .34, co[:, 2]); co += no * (.005 * k)[:, None]
    for v, c in zip(V, co): v.co = c
    o.data.update()


SCALE = 0.0   # raw Tripo units to metres, set by turned()


def main(cache=None):
    src, hs, mid = turned()
    o = skin(src, hs, mid, cache); even_out(o, hs, mid)
    fr = sources(src, hs, mid); bake(o, src, fr); clean_paint(o, hs, mid); cuter(o, hs, mid)
    for x in [src] + fr: bpy.data.objects.remove(x)
    o.data.transform(Matrix.Translation((0, 0, -min(v.co.z for v in o.data.vertices))))
    pick(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SRC, 'cat_refined.glb'), export_format='GLB', use_selection=True, export_yup=True, export_image_format='AUTO')
    return o, hs, mid


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    main()
