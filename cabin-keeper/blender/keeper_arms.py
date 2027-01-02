"""
The keeper's own arms for the first-person view. Run from build_items.py (exec'd into its namespace: it uses
mat, item, put, select_only and M from there).

Two keepers, each in four poses:
  f: green knit sleeve, cream ribbed cuff with two red knit stripes, red knit mittens with a red ribbed wrist
  m: red wool sleeve, dark ribbed cuff, brown leather mittens with a dark knit wrist
  'grip': the mitten balled round a handle that runs across the palm (along X, through the curl at about z = -.016)
  'flat': open and palm down in this frame (palm up in the game), holding something from below, thumb out to the side
  'book': open, palm resting on the notebook's edge, the thumb hooked down over the front of the page (the notebook only)
  'cradle': open and cupped round something soft and round under the palm, the thumb spread along it (Biscuit, carried:
          build_cat_arms.py writes these on their own, and the next two)
  'log': the fist opened to go round a piece of split firewood
  'round3' .. 'round13': closed round a handle that many mm thick to its middle (mitt_round): every tool, lantern, cup and wheel
  'pinch', 'clamp': a matchstick between the tips of pocket and thumb, and a matchbox under the one and over the other

Frame (kept from the old arms, the game depends on it): origin at the middle of the hand, fingers toward +Y, the
forearm back along -Y, the back of the hand facing +Z. Built as right arms (thumb on -X); the game mirrors them for the
left. The mitten mesh is named <name>Mitt (the game finds it by that ending), the others <name>Sleeve, <name>Cuff and
<name>MittWrist.

How it is made: every part is lofted along a spine through rounded (superellipse) sections, so the shapes are
deliberate instead of blobby. The mitten's body and thumb are then fused with a voxel remesh, smoothed so the thumb
grows out of the palm, and decimated to a light, smooth-shaded mesh. Mittens never get fingers. Knit parts share one
small knit texture (stitch V's in the base colour and a matching normal map); each mesh also carries a 'Color'
attribute with soft variation and darker creases so nothing reads as flat plastic.
"""
import bpy, bmesh, math
import numpy as np
from mathutils import Matrix, Vector, noise


# ------------------------------------------------------------------ lofting
def _cr(a, b, c, d, t):
    return .5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t)

def _sample(keys, n):
    """Catmull-Rom through the keys (position and every numeric field), resampled evenly by arc length."""
    fields = [k for k in keys[0] if k != 'p']
    m = len(keys); g = lambda i: keys[max(0, min(m - 1, i))]
    dense = []
    for i in range(m - 1):
        for s in range(12):
            t = s / 12; k0, k1, k2, k3 = g(i - 1), g(i), g(i + 1), g(i + 2)
            dense.append((Vector([_cr(k0['p'][j], k1['p'][j], k2['p'][j], k3['p'][j], t) for j in range(3)]),
                          {f: _cr(k0[f], k1[f], k2[f], k3[f], t) for f in fields}))
    dense.append((Vector(keys[-1]['p']), {f: keys[-1][f] for f in fields}))
    L = [0.0]
    for i in range(1, len(dense)): L.append(L[-1] + (dense[i][0] - dense[i - 1][0]).length)
    out, j = [], 1
    for s in range(n):
        tgt = L[-1] * s / (n - 1)
        while j < len(L) - 1 and L[j] < tgt: j += 1
        t = (tgt - L[j - 1]) / max(1e-9, L[j] - L[j - 1])
        f = {k: dense[j - 1][1][k] + (dense[j][1][k] - dense[j - 1][1][k]) * t for k in fields}
        f['p'] = dense[j - 1][0].lerp(dense[j][0], t); f['s'] = tgt
        out.append(f)
    return out, L[-1]

def loft(name, keys, n=40, ring=24, up=(0, 0, 1), caps=(.0, .0), capk=6, shape=None, u_rep=1, v_len=.02, palm_seam=True):
    """A tube through `keys` ({'p': point, 'w': half width, 'tu': half thickness on the up side, 'td': on the down
    side, 'e': superellipse exponent}). caps = (start, end) dome lengths (0 leaves that end open). shape(info) returns
    a radial multiplier per vertex (folds, ribs). UVs run around (u_rep tiles) and along (one tile per v_len)."""
    S, total = _sample(keys, n)
    P = [s['p'] for s in S]
    T = [(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized() for i in range(n)]
    Nv, up = [], Vector(up)
    cur = (up - T[0] * T[0].dot(up)).normalized()
    for i in range(n):
        cur = (cur - T[i] * T[i].dot(cur)).normalized(); Nv.append(cur.copy())
    rings = []   # (centre, side axis, up axis, w, tu, td, e, s along, sample index)
    def add(i, c, k, s):
        rings.append((c, T[i].cross(Nv[i]), Nv[i], S[i]['w'] * k, S[i]['tu'] * k, S[i]['td'] * k, S[i].get('e', 2.0), s, i))
    if caps[0]:
        for q in range(capk - 1, 0, -1):
            ph = math.pi / 2 * q / capk; add(0, P[0] - T[0] * math.sin(ph) * caps[0], math.cos(ph), -math.sin(ph) * caps[0])
    for i in range(n): add(i, P[i], 1.0, S[i]['s'])
    if caps[1]:
        for q in range(1, capk):
            ph = math.pi / 2 * q / capk; add(n - 1, P[-1] + T[-1] * math.sin(ph) * caps[1], math.cos(ph), total + math.sin(ph) * caps[1])
    bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap')
    a0 = -math.pi / 2 if palm_seam else 0.0
    grid = []
    for ri, (c, B, N, w, tu, td, e, s, si) in enumerate(rings):
        row = []
        for j in range(ring):
            a = a0 + 2 * math.pi * j / ring; ca, sa = math.cos(a), math.sin(a)
            x = w * math.copysign(abs(ca) ** (2 / e), ca); y = (tu if sa > 0 else td) * math.copysign(abs(sa) ** (2 / e), sa)
            k = shape({'a': a, 's': s, 'total': total, 'i': si, 'n': n, 'x': x, 'y': y, 'c': c}) if shape else 1.0
            row.append(bm.verts.new(c + B * x * k + N * y * k))
        grid.append(row)
    def quad(vs, uvs):
        f = bm.faces.new(vs)
        for lp, t in zip(f.loops, uvs): lp[uv].uv = t
    for r in range(len(grid) - 1):
        v0, v1 = rings[r][7] / v_len, rings[r + 1][7] / v_len
        for j in range(ring):
            j2 = (j + 1) % ring; u0, u1 = j / ring * u_rep, (j + 1) / ring * u_rep
            quad([grid[r][j], grid[r][j2], grid[r + 1][j2], grid[r + 1][j]], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    for end, cl in ((0, caps[0]), (1, caps[1])):
        if not cl: continue
        c, B, N = rings[0 if end == 0 else -1][:3]; Tt = T[0] if end == 0 else T[-1]
        pole = bm.verts.new(c + Tt * (-1 if end == 0 else 1) * cl * (1 - math.cos(math.pi / 2 / capk)))
        row = grid[0 if end == 0 else -1]; vp = (rings[0][7] - cl * .2 if end == 0 else rings[-1][7] + cl * .2) / v_len; vr = rings[0 if end == 0 else -1][7] / v_len
        for j in range(ring):
            j2 = (j + 1) % ring; u0, u1 = j / ring * u_rep, (j + 1) / ring * u_rep
            if end == 0: tri = ([row[j2], row[j], pole], [(u1, vr), (u0, vr), ((u0 + u1) / 2, vp)])
            else: tri = ([row[j], row[j2], pole], [(u0, vr), (u1, vr), ((u0 + u1) / 2, vp)])
            quad(*tri)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    return o

def revolve(name, profile, center, ring=48, sx=1.0, sz=1.0, rib=None, u_rep=1, v_len=.02):
    """A closed band round the Y axis: profile = [(radius, y)] going round its own cross-section (closed loop).
    rib(a, k) returns extra radius for profile point k at angle a (vertical knit ribs)."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap')
    cx, cy, cz = center; grid = []
    for k, (r, y) in enumerate(profile):
        row = []
        for j in range(ring):
            a = 2 * math.pi * j / ring - math.pi / 2; rr = r + (rib(a, k) if rib else 0)
            row.append(bm.verts.new((cx + math.cos(a) * rr * sx, cy + y, cz + math.sin(a) * rr * sz)))
        grid.append(row)
    L = [0.0]
    for k in range(1, len(profile) + 1):
        a, b = profile[k - 1], profile[k % len(profile)]; L.append(L[-1] + math.hypot(a[0] - b[0], a[1] - b[1]))
    m = len(profile)
    for k in range(m):
        k2 = (k + 1) % m; v0, v1 = L[k] / v_len, L[k + 1] / v_len
        for j in range(ring):
            j2 = (j + 1) % ring; u0, u1 = j / ring * u_rep, (j + 1) / ring * u_rep
            f = bm.faces.new([grid[k][j], grid[k2][j], grid[k2][j2], grid[k][j2]])
            for lp, t in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]): lp[uv].uv = t
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    return o


# ------------------------------------------------------------------ finishing
def _apply(o, mod):
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)

def fuse(name, parts, voxel=.0009, smooth=(.6, 8), tris=2600):
    """Join lofted parts into one watertight skin: voxel remesh, a gentle smooth (fillets where the thumb meets the
    palm), then decimate to a light mesh. UVs come back from the lofts (nearest face)."""
    src = parts[0]
    select_only(src)
    for p in parts[1:]: p.select_set(True)
    bpy.ops.object.join(); src.name = name + '_src'
    o = src.copy(); o.data = src.data.copy(); o.name = name; bpy.context.scene.collection.objects.link(o)
    r = o.modifiers.new('remesh', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = voxel; r.use_smooth_shade = True; _apply(o, r)
    sm = o.modifiers.new('smooth', 'LAPLACIANSMOOTH'); sm.lambda_factor = smooth[0]; sm.iterations = smooth[1]; sm.use_volume_preserve = True; _apply(o, sm)
    d = o.modifiers.new('dec', 'DECIMATE'); d.ratio = min(1.0, tris / max(1, len(o.data.polygons) * 2)); _apply(o, d)
    for p in o.data.polygons: p.use_smooth = True
    if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
    dt = o.modifiers.new('uv', 'DATA_TRANSFER'); dt.object = src; dt.use_loop_data = True
    dt.data_types_loops = {'UV'}; dt.loop_mapping = 'POLYINTERP_NEAREST'; _apply(o, dt)
    bpy.data.objects.remove(src, do_unlink=True)
    return o

def tint(o, seed=0, var=.07, cav=.35, warm=.025, scale=55.0, extra=None):
    """Per-vertex colour (multiplies the material in the game): soft blotchy variation, a slight warm/cool drift,
    and darker creases (concave spots) so folds and the thumb's join read even in flat light."""
    me = o.data
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.normal_update()
    vals = []
    for v in bm.verts:
        if v.link_edges:
            avg = sum(((e.other_vert(v).co - v.co) for e in v.link_edges), Vector()) / len(v.link_edges)
            conc = avg.dot(v.normal) / max(1e-6, avg.length + 1e-4)   # >0: neighbours sit above the surface (a crease)
        else: conc = 0
        vals.append(conc)
    bm.free()
    attr = me.color_attributes.get('Color') or me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    off = Vector((seed * 1.7, seed * 3.1, seed * .7))
    for i, v in enumerate(me.vertices):
        p = (o.matrix_world @ v.co) * scale + off
        n1 = noise.noise(p); n2 = noise.noise(p * .37 + Vector((5, 1, 2)))
        k = 1 + var * n1 - cav * max(0.0, vals[i]) ** 1.2
        if extra: k *= extra(o.matrix_world @ v.co)
        k = max(.55, min(1.12, k))
        attr.data[i].color = (k * (1 + warm * n2), k, k * (1 - warm * n2), 1.0)
    me.color_attributes.active_color = attr
    try: me.attributes.default_color_name = 'Color'
    except Exception: pass

def place(o, x):
    o.location.x += x
    return o


# ------------------------------------------------------------------ materials
def _knit_maps(kind):
    """A tileable 128 px knit (kind 'knit': 4 x 4 stockinette V's) or wool twill ('twill'): (shade, normal) images."""
    key = 'ArmTex_' + kind
    if key + '_col' in bpy.data.images: return bpy.data.images[key + '_col'], bpy.data.images[key + '_nrm']
    S = 128; yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) + .5
    if kind == 'knit':
        cols, rows = 4, 5; cw, rh = S / cols, S / rows; h = np.zeros((S, S))
        for dy in (-1, 0, 1):
            for cx in range(-1, cols + 1):
                for cy in range(rows):
                    ox, oy = (cx + .5) * cw, (cy + dy * rows + .5) * rh
                    for side in (-1, 1):   # the two legs of the V, leaning out at the top, a groove between columns
                        lx, ly = ox + side * cw * .2, oy
                        ang = side * math.radians(24)
                        dx, dyy = xx - lx, yy - ly
                        u = dx * math.cos(ang) - dyy * math.sin(ang); v = dx * math.sin(ang) + dyy * math.cos(ang)
                        d = (u / (cw * .25)) ** 2 + (v / (rh * .66)) ** 2
                        h = np.maximum(h, np.sqrt(np.clip(1 - d, 0, 1)))
        col = .87 + .13 * h ** .7
    else:
        t = (xx + yy) / S * 2 * math.pi * 10
        h = .5 + .5 * np.sin(t) + .15 * np.sin((xx - yy) / S * 2 * math.pi * 24)
        h = (h - h.min()) / (h.max() - h.min()); col = .9 + .1 * h
    gy, gx = np.gradient(h)
    strength = 1.6 if kind == 'knit' else 1.0
    nx, ny, nz = -gx * strength, gy * strength, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz); nx, ny, nz = nx / l, ny / l, nz / l
    imgs = []
    for nm, rgb, cs in ((key + '_col', (col, col, col), 'sRGB'), (key + '_nrm', (nx * .5 + .5, ny * .5 + .5, nz * .5 + .5), 'Non-Color')):
        im = bpy.data.images.new(nm, S, S, alpha=False)
        px = np.ones((S, S, 4)); px[..., 0], px[..., 1], px[..., 2] = rgb
        im.colorspace_settings.name = cs
        im.pixels.foreach_set(px[::-1].astype(np.float32).ravel()); im.update()
        im.file_format = 'PNG'; im.pack(); imgs.append(im)
    return imgs

def arm_mat(name, hexcol, rough, tex=None, nstrength=.6):
    m = mat(name, hexcol, rough)
    if not tex: return m
    nt = m.node_tree; bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    if any(n.type == 'TEX_IMAGE' for n in nt.nodes): return m
    col_img, nrm_img = _knit_maps(tex)
    ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = col_img
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1.0
    mix.inputs[7].default_value = tuple(bsdf.inputs['Base Color'].default_value)
    nt.links.new(ti.outputs['Color'], mix.inputs[6]); nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm_img
    nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = nstrength
    nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    return m


# ------------------------------------------------------------------ the parts
def sleeve(name, w, m, seed, wool=False):
    """The arm in its sleeve, from past the shoulder (y -.69, godot/scripts/fp_arm.gd END: whole as it is, the game never draws it out; drawn out to one
    and a half times its length it looked stretched, Christian, 2027-01-02) to just inside the cuff (y -.066): an oval section, narrowing evenly from the
    shoulder to the cuff, as full for its mitten as the keeper's own jeans are for their boots (Christian, 2027-01-01), with soft bunched folds where it pushes into the cuff and a few slow lumps along its length."""
    k = [{'p': (0, -.690, -.012), 'w': .0650 * w, 'tu': .0610 * w, 'td': .0620 * w, 'e': 2.1},
         {'p': (0, -.560, -.012), 'w': .0635 * w, 'tu': .0595 * w, 'td': .0605 * w, 'e': 2.1},
         {'p': (0, -.445, -.012), 'w': .0610 * w, 'tu': .0570 * w, 'td': .0580 * w, 'e': 2.1},
         {'p': (0, -.36, -.008), 'w': .0585 * w, 'tu': .0550 * w, 'td': .0560 * w, 'e': 2.1},
         {'p': (.001, -.25, -.005), 'w': .0540 * w, 'tu': .0505 * w, 'td': .0512 * w, 'e': 2.12},
         {'p': (.001, -.16, -.004), 'w': .0490 * w, 'tu': .0460 * w, 'td': .0462 * w, 'e': 2.12},
         {'p': (0, -.115, -.004), 'w': .0465 * w, 'tu': .0436 * w, 'td': .0436 * w, 'e': 2.1},
         {'p': (0, -.088, -.004), 'w': .0410 * w, 'tu': .0385 * w, 'td': .0385 * w, 'e': 2.0},
         {'p': (0, -.066, -.004), 'w': .0310 * w, 'tu': .0295 * w, 'td': .0295 * w, 'e': 2.0}]
    def shape(q):
        d = q['total'] - q['s']                        # distance back from the cuff
        a = q['a']; f = 0.0
        bunch = math.exp(-max(0, d - .012) / .07)      # folds gather near the cuff and fade toward the elbow
        f += .05 * bunch * math.sin(2 * math.pi * d / .026 + .9 * math.sin(a + 1.1) + .5 * math.sin(2 * a)) * (.55 + .45 * math.cos(a - .6))
        f += .018 * math.sin(2 * math.pi * d / .11 + 1.7 * math.cos(a)) * (1 - bunch)   # slow drapes further up
        f += .012 * noise.noise(Vector((math.cos(a) * 2.5, math.sin(a) * 2.5, d * 28)) + Vector((seed, 0, 0)))
        if d < .006: f *= d / .006                     # tucked in under the cuff
        return 1 + f
    circ = 2 * math.pi * .050 * w
    o = loft(name + 'Sleeve', k, n=90, ring=32, caps=(.02, 0), shape=shape, u_rep=round(circ / .027), v_len=.0215)
    o.data.materials.append(m)
    tint(o, seed, var=.06, cav=.9, scale=40)
    return o

def cuff(name, w, m, stripe=None, seed=0):
    """A turned-back ribbed cuff over the end of the sleeve: thick, slightly flared toward the hand, rolled edges,
    ribs all the way round. Optional knitted stripes (a second material on the faces in two bands)."""
    ri, ro, y0, y1 = .0310 * w, .0440 * w, -.094, -.055
    flare = .0025 * w
    prof = []
    # outer face (hand end -> elbow end), around the elbow-side roll, inner face back, around the hand-side roll
    NO = 15                                   # outer face rows: the stripes are whole rows, so their edges stay straight
    for t in [i / (NO - 1) for i in range(NO)]:
        y = y1 - (y1 - y0) * t; prof.append((ro + flare * (1 - t) ** 2 - .0006 * math.sin(math.pi * t), y))
    for q in range(1, 5):
        ph = math.pi * q / 5; rm, rr = (ro + ri) / 2, (ro - ri) / 2
        prof.append((rm + rr * math.cos(ph), y0 - rr * .9 * math.sin(ph)))
    for t in [i / 6 for i in range(7)]:
        y = y0 + (y1 - y0) * t; prof.append((ri + flare * .6 * t ** 2, y))
    for q in range(1, 5):
        ph = math.pi * q / 5; rm, rr = (ro + ri + flare * 1.6) / 2, (ro - ri + flare * .4) / 2
        prof.append((rm - rr * math.cos(ph), y1 + rr * .9 * math.sin(ph)))
    outer = set(range(0, NO))
    RIBS = 26
    def rib(a, k):
        if k not in outer: return 0.0
        return .00085 * w * (math.cos(a * RIBS) ** 3) + .0003 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, k * .3 + seed)))
    o = revolve(name + 'Cuff', prof, (0, 0, -.004), ring=RIBS * 4, sx=1.04, sz=.97, rib=rib, u_rep=RIBS // 2, v_len=.0075)
    o.data.materials.append(m)
    if stripe:
        o.data.materials.append(stripe)
        rows = {3, 4, 7}                      # a broad stripe near the turned edge and a thin one below it
        per = len(o.data.polygons) // len(prof)
        for i, p in enumerate(o.data.polygons):
            if i // per in rows: p.material_index = 1
    tint(o, seed + 3, var=.05, cav=.6, scale=60)
    return o

def mitt_wrist(name, w, m, seed=0):
    """The mitten's own knitted wrist, tucked up inside the cuff: a short ribbed tube that the hand grows out of."""
    k = [{'p': (0, -.074, -.004), 'w': .0285 * w, 'tu': .0265 * w, 'td': .0265 * w, 'e': 2.0},
         {'p': (0, -.062, -.004), 'w': .0282 * w, 'tu': .0258 * w, 'td': .0258 * w, 'e': 2.0},
         {'p': (0, -.050, -.004), 'w': .0272 * w, 'tu': .0244 * w, 'td': .0244 * w, 'e': 2.0}]
    RIBS = 16
    def shape(q):
        return 1 + .055 * (math.cos(q['a'] * RIBS) ** 3) * (1 if q['total'] - q['s'] > .002 else .5)
    o = loft(name + 'MittWrist', k, n=10, ring=RIBS * 4, caps=(.004, .004), capk=3, shape=shape, u_rep=RIBS // 2, v_len=.0075)
    o.data.materials.append(m)
    tint(o, seed + 5, var=.05, cav=.6, scale=60)
    return o

def mitt_flat(w):
    """Open mitten, palm down in this frame: a rounded paddle, widest across the palm, the mitten pocket gently cupped
    toward the palm and a little toward the thumb, the back domed more than the palm."""
    body = [{'p': (0, -.058, -.004), 'w': .0255 * w, 'tu': .0215 * w, 'td': .0205 * w, 'e': 2.0},
            {'p': (0, -.040, -.003), 'w': .0268 * w, 'tu': .0185 * w, 'td': .0165 * w, 'e': 2.1},
            {'p': (-.001, -.016, -.001), 'w': .0330 * w, 'tu': .0170 * w, 'td': .0135 * w, 'e': 2.45},
            {'p': (-.001, .008, -.001), 'w': .0338 * w, 'tu': .0155 * w, 'td': .0112 * w, 'e': 2.6},
            {'p': (-.002, .030, -.004), 'w': .0318 * w, 'tu': .0134 * w, 'td': .0100 * w, 'e': 2.5},
            {'p': (-.003, .046, -.008), 'w': .0282 * w, 'tu': .0118 * w, 'td': .0092 * w, 'e': 2.3}]
    thumb = [{'p': (-.010, -.036, -.006), 'w': .0140 * w, 'tu': .0128 * w, 'td': .0118 * w, 'e': 2.0},
             {'p': (-.026, -.019, -.0055), 'w': .0130 * w, 'tu': .0112 * w, 'td': .0104 * w, 'e': 2.0},
             {'p': (-.036, -.004, -.005), 'w': .0120 * w, 'tu': .0104 * w, 'td': .0096 * w, 'e': 2.0},
             {'p': (-.0405, .008, -.005), 'w': .0110 * w, 'tu': .0096 * w, 'td': .0090 * w, 'e': 2.0}]
    return body, (.006 * w, .0155 * w), thumb, (.006 * w, .0095 * w), []

def mitt_book(w):
    """Holding the notebook by its side: the open mitten lies with its palm on the book's edge (the edge runs under the
    palm, the pages go off toward -Z), the pocket straight along the edge and a little lifted at the tip, and the thumb
    leaves the heel toward the reader (-X), turns down and lies along the front of the page, over the margin. The book
    sits under the palm about 2 cm down; its front face is roughly -.917x - .389y + .087z = .0177 in this frame."""
    body = [{'p': (0, -.058, -.004), 'w': .0255 * w, 'tu': .0215 * w, 'td': .0205 * w, 'e': 2.0},
            {'p': (0, -.040, -.003), 'w': .0268 * w, 'tu': .0185 * w, 'td': .0165 * w, 'e': 2.1},
            {'p': (-.001, -.016, .000), 'w': .0326 * w, 'tu': .0168 * w, 'td': .0128 * w, 'e': 2.45},
            {'p': (-.001, .008, .001), 'w': .0334 * w, 'tu': .0152 * w, 'td': .0108 * w, 'e': 2.6},
            {'p': (-.002, .030, .000), 'w': .0316 * w, 'tu': .0132 * w, 'td': .0098 * w, 'e': 2.5},
            {'p': (-.003, .046, -.002), 'w': .0280 * w, 'tu': .0116 * w, 'td': .0090 * w, 'e': 2.3}]
    thumb = [{'p': (-.011, -.034, -.006), 'w': .0136 * w, 'tu': .0124 * w, 'td': .0114 * w, 'e': 2.0},
             {'p': (-.027, -.023, -.009), 'w': .0124 * w, 'tu': .0108 * w, 'td': .0100 * w, 'e': 2.0},
             {'p': (-.037, -.010, -.015), 'w': .0112 * w, 'tu': .0098 * w, 'td': .0092 * w, 'e': 2.0},
             {'p': (-.041, .000, -.025), 'w': .0102 * w, 'tu': .0090 * w, 'td': .0086 * w, 'e': 2.0},
             {'p': (-.042, .005, -.034), 'w': .0090 * w, 'tu': .0080 * w, 'td': .0076 * w, 'e': 2.0}]   # short enough to stay on the margin
    return body, (.006 * w, .0150 * w), thumb, (.006 * w, .0080 * w), []

def mitt_cradle(w):
    """Cupped round Biscuit: the heel and palm lie on her, the pocket follows her round side (it bends toward the palm by about
    50 degrees over its length) and tapers to a soft tip, the thumb stands well off the palm and curls down her the same way."""
    body = [{'p': (0, -.058, -.004), 'w': .0255 * w, 'tu': .0215 * w, 'td': .0205 * w, 'e': 2.0},
            {'p': (0, -.040, -.002), 'w': .0268 * w, 'tu': .0190 * w, 'td': .0172 * w, 'e': 2.1},
            {'p': (-.001, -.018, .000), 'w': .0326 * w, 'tu': .0172 * w, 'td': .0142 * w, 'e': 2.4},
            {'p': (-.001, .005, -.002), 'w': .0336 * w, 'tu': .0156 * w, 'td': .0116 * w, 'e': 2.55},
            {'p': (-.002, .026, -.009), 'w': .0318 * w, 'tu': .0138 * w, 'td': .0104 * w, 'e': 2.5},
            {'p': (-.003, .043, -.021), 'w': .0282 * w, 'tu': .0120 * w, 'td': .0096 * w, 'e': 2.3}]
    thumb = [{'p': (-.010, -.036, -.006), 'w': .0140 * w, 'tu': .0128 * w, 'td': .0118 * w, 'e': 2.0},
             {'p': (-.028, -.021, -.007), 'w': .0130 * w, 'tu': .0112 * w, 'td': .0104 * w, 'e': 2.0},
             {'p': (-.041, -.007, -.011), 'w': .0118 * w, 'tu': .0102 * w, 'td': .0095 * w, 'e': 2.0},
             {'p': (-.048, .006, -.018), 'w': .0106 * w, 'tu': .0092 * w, 'td': .0087 * w, 'e': 2.0}]
    return body, (.006 * w, .0140 * w), thumb, (.006 * w, .0090 * w), []

def mitt_pinch(w, gap=.0):
    """Something small between the tips: the pocket bends down over it to a thumb as short and stubby as the other poses have. `gap` 0
    pinches a matchstick; at 1 the pocket stays straight and the two are a matchbox apart, on top of it and under it."""
    m = lambda a, b: a + (b - a) * gap
    body = [{'p': (0, -.058, -.004), 'w': .0255 * w, 'tu': .0215 * w, 'td': .0205 * w, 'e': 2.0},
            {'p': (0, -.040, -.002), 'w': .0268 * w, 'tu': .0188 * w, 'td': .0180 * w, 'e': 2.1},
            {'p': (-.001, -.018, .001), 'w': .0320 * w, 'tu': .0168 * w, 'td': .0145 * w, 'e': 2.4},
            {'p': (-.002, m(.002, .004), m(.000, .002)), 'w': .0318 * w, 'tu': .0148 * w, 'td': .0112 * w, 'e': 2.5},
            {'p': (-.005, m(.018, .022), m(-.009, .001)), 'w': m(.0280, .0290) * w, 'tu': .0128 * w, 'td': .0098 * w, 'e': 2.4},
            {'p': (-.010, m(.0195, .036), m(-.0275, -.004)), 'w': m(.0225, .0250) * w, 'tu': .0110 * w, 'td': .0088 * w, 'e': 2.2}]
    thumb = [{'p': (-.010, -.036, -.008), 'w': .0145 * w, 'tu': .0132 * w, 'td': .0122 * w, 'e': 2.0},
             {'p': (-.021, -.026, -.018), 'w': .0136 * w, 'tu': .0120 * w, 'td': .0114 * w, 'e': 2.0},
             {'p': (-.022, -.012, m(-.0265, -.0285)), 'w': .0126 * w, 'tu': .0110 * w, 'td': .0106 * w, 'e': 2.0},
             {'p': (-.017, m(.002, .006), m(-.0315, -.0325)), 'w': .0118 * w, 'tu': .0102 * w, 'td': .0098 * w, 'e': 2.0}]
    return body, (.006 * w, m(.0110, .0140) * w), thumb, (.006 * w, .0098 * w), []

def mitt_grip(w, C=(.004, -.018), R=.0168):
    """Mitten balled round a handle running along X through C = (y, z): the back of the hand sloping down to the
    knuckles, then the mitten pocket rolling tight round the handle (radius R about it) and tucking back under, up
    against a full palm heel. The thumb comes off the heel and wraps over the front of the roll."""
    def at(deg, r=R):
        a = math.radians(deg); return (C[0] + math.cos(a) * r, C[1] + math.sin(a) * r)
    def key(yz, x, wd, tu, td, e): return {'p': (x, yz[0], yz[1]), 'w': wd * w, 'tu': tu * w, 'td': td * w, 'e': e}
    body = [key((-.058, -.005), 0, .0255, .0215, .0205, 2.0),
            key((-.040, -.003), 0, .0268, .0188, .0188, 2.1),
            key((-.019, .000), -.0005, .0298, .0162, .0195, 2.4),  # palm heel, full underneath
            key(at(108, R * 1.02), -.001, .0312, .0148, .0125, 2.6),   # back of the hand, over the handle
            key(at(55), -.0015, .0310, .0138, .0105, 2.7),         # knuckles rolling over, leaning toward the thumb
            key(at(0), -.002, .0298, .0128, .0098, 2.7),           # the front of the roll, a little narrower
            key(at(-62), -.0015, .0286, .0120, .0095, 2.6),
            key(at(-118, R * .98), -.001, .0276, .0114, .0092, 2.5),   # tucked back under
            key(at(-158, R * .92), -.0005, .0262, .0108, .0090, 2.4),
            key((-.020, -.021), 0, .0250, .0100, .0090, 2.3)]      # and up against the heel: no gap under the fist
    thumb = [{'p': (-.012, -.034, -.009), 'w': .0128 * w, 'tu': .0118 * w, 'td': .0110 * w, 'e': 2.0},
             {'p': (-.0265, -.020, -.012), 'w': .0116 * w, 'tu': .0102 * w, 'td': .0096 * w, 'e': 2.0},
             {'p': (-.0315, -.004, -.017), 'w': .0105 * w, 'tu': .0094 * w, 'td': .0088 * w, 'e': 2.0},
             {'p': (-.0285, .010, -.024), 'w': .0094 * w, 'tu': .0084 * w, 'td': .0080 * w, 'e': 2.0},
             {'p': (-.021, .018, -.028), 'w': .0084 * w, 'tu': .0076 * w, 'td': .0072 * w, 'e': 2.0}]
    # the inside of the roll, solid out to the sides, so the fist reads as one closed mitten and not a coiled tube
    fill = [{'p': (-.020 * w, C[0] - .003, C[1] + .002), 'w': R * .95 * w, 'tu': R * .95 * w, 'td': R * .95 * w, 'e': 2.2},
            {'p': (.020 * w, C[0] - .003, C[1] + .002), 'w': R * .95 * w, 'tu': R * .95 * w, 'td': R * .95 * w, 'e': 2.2}]
    return body, (.006 * w, .008 * w), thumb, (.006 * w, .0075 * w), fill

def thumb_curl(w, cy, cz, q, x1, long=.033):
    """A thumb off the heel and round the near side of what is held, whose middle is (cy, cz): one spiral, closing in evenly to `q` from the
    middle, `long` m from root to tip whatever the handle, as on the open mitten: it lies on the near side, not round underneath. No straight run and then a corner (Christian, 2026-12-29: a smooth curve, not an L)."""
    y0, z0 = -.040 - cy, -.007 - cz; q0 = math.hypot(y0, z0); a0 = math.atan2(-y0, z0); a1 = a0 + long / (q0 * .3 + q * .7)
    keys = []; n = 7
    for i in range(n):
        t = i / (n - 1); e = 1 - (1 - t) ** 2.4; a = a0 + (a1 - a0) * t; u = q0 + (q - q0) * e
        keys.append({'p': (-.010 + (x1 + .010) * e + .003 * t * t, cy - math.sin(a) * u, cz + math.cos(a) * u),
                     'w': (.0138 - .0036 * t) * w, 'tu': (.0126 - .0034 * t) * w, 'td': (.0118 - .0030 * t) * w, 'e': 2.0})
    return keys

def mitt_log(w):
    """Laid over a piece of split firewood along X: palm on its bark, the pocket bent down over its far edge, no longer than the open mitten's
    (Christian, 2027-01-02: a normal mitten, big firewood), so the tip ends on the far side and not under it; the thumb round the near edge. The wood
    (.072 across the palm, .047 thick, thin at both edges, its middle at y .004, z -.0325) fills the hollow (godot/scripts/log_toss.gd CUP)."""
    body = [{'p': (0, -.058, -.004), 'w': .0255 * w, 'tu': .0215 * w, 'td': .0205 * w, 'e': 2.0},
            {'p': (0, -.040, -.001), 'w': .0268 * w, 'tu': .0190 * w, 'td': .0175 * w, 'e': 2.1},
            {'p': (-.0005, -.021, .002), 'w': .0312 * w, 'tu': .0164 * w, 'td': .0165 * w, 'e': 2.4},
            {'p': (-.001, .004, .001), 'w': .0330 * w, 'tu': .0150 * w, 'td': .0128 * w, 'e': 2.55},
            {'p': (-.0015, .0225, -.0030), 'w': .0322 * w, 'tu': .0138 * w, 'td': .0112 * w, 'e': 2.55},
            {'p': (-.002, .0360, -.0105), 'w': .0304 * w, 'tu': .0124 * w, 'td': .0102 * w, 'e': 2.45},
            {'p': (-.002, .0440, -.0215), 'w': .0276 * w, 'tu': .0112 * w, 'td': .0094 * w, 'e': 2.3}]
    thumb = thumb_curl(w, .004, -.0325, .0465, -.0275, .033)
    return body, (.006 * w, .0135 * w), thumb, (.006 * w, .0092 * w), []

def round_cup(r):
    """The middle of the handle a mitt_round closes on, as (y, z): Hands.cup says the same in the game's axes."""
    return .002, -.0125 - r

def mitt_round(w, r):
    """Closed round a handle of radius `r` along X: the palm on it, the pocket on over the far side and under, no longer than the open mitten
    (REACH), only bent. On a thin handle the tip comes round to the palm. The thumb curls down over the near side."""
    cy, cz = round_cup(r); REACH = .054; SKIN = .0108
    R = r + SKIN * w                                       # the middle of the mitten's thickness, round the handle
    turn = min(REACH / R, math.radians(205 if r < .005 else 215))   # how far round the pocket's last key is, from straight over the handle
    def at(a, q=R): return (cy + math.sin(a) * q, cz + math.cos(a) * q)   # a: from over the handle, on toward the fingertips
    def key(yz, x, wd, tu, td, e): return {'p': (x, yz[0], yz[1]), 'w': wd * w, 'tu': tu * w, 'td': td * w, 'e': e}
    top = at(0, r + .0128 * w)
    body = [key((-.058, -.004), 0, .0255, .0215, .0205, 2.0),
            key((-.040, -.002), 0, .0268, .0190, .0186, 2.1),
            key((-.022, top[1] * .5), -.0005, .0308, .0166, .0162 + min(.0060, r * .6), 2.4),   # the heel comes down behind the handle
            key(top, -.001, .0322, .0148, .0124, 2.55)]
    N = 5
    for i in range(1, N + 1):
        t = i / N; body.append(key(at(turn * t, R - .0010 * t), -.001 - .001 * math.sin(math.pi * t), .0320 - .0050 * t ** 1.5, .0140 - .0028 * t, .0106 - .0010 * t, 2.6 - .3 * t))
    thumb = thumb_curl(w, cy, cz, r + .0105 * w, -.0280)
    return body, (.006 * w, .0110 * w), thumb, (.006 * w, .0088 * w), []

def mitten(name, w, m, pose, leather, seed=0):
    body, bcap, thumb, tcap, fill = {'grip': mitt_grip, 'flat': mitt_flat, 'book': mitt_book, 'cradle': mitt_cradle, 'log': mitt_log, 'pinch': mitt_pinch, 'clamp': lambda w: mitt_pinch(w, 1.0)}.get(pose, lambda w: mitt_round(w, int(pose[5:]) / 1000))(w)
    parts = [loft(name + 'B', body, n=48, ring=32, caps=bcap, u_rep=6, v_len=.022),
             loft(name + 'T', thumb, n=24, ring=20, caps=tcap, u_rep=2, v_len=.022, up=(.3, 0, 1))]
    if fill: parts.append(loft(name + 'F', fill, n=6, ring=16, caps=(.007, .007), up=(0, 0, 1)))
    o = fuse(name + 'Mitt', parts, tris=3400 if pose == 'grip' else 3000)
    o.data.materials.append(m)
    tint(o, seed, var=.11 if leather else .06, cav=(1.5 if leather else 1.1) if pose == 'grip' else (1.1 if leather else .8), scale=45 if leather else 55)
    return o, body

# ------------------------------------------------------------------ the whole arm
M['SleeveF'] = arm_mat('SleeveKnitGreen', 0x3F6B55, .96, 'knit', .5)
M['SleeveM'] = arm_mat('SleeveWoolRed', 0x8E3B2F, .9, 'twill', .45)
M['CuffF'] = arm_mat('CuffCream', 0xE8DCC7, .96, 'knit', .5)
M['CuffStripeF'] = arm_mat('CuffStripeRed', 0xB4473A, .96, 'knit', .5)
M['CuffM'] = arm_mat('CuffDark', 0x5E2620, .95, 'knit', .5)
M['MittF'] = arm_mat('MittKnitRed', 0xB4473A, .95, 'knit', .45)
M['MittRibF'] = arm_mat('MittRibRed', 0x9E3B31, .96, 'knit', .5)
M['MittM'] = mat('MittLeather', 0x5C3B28, .55)
M['MittRibM'] = arm_mat('MittRibDark', 0x3E2A22, .96, 'knit', .5)

SLEEVES = {}
ROUNDS = (3, 6, 9, 11, 13, 17, 22)   # mm, on the arm's own scale (Hands.ROUNDS)

def make_arm(name, x, fem, pose):
    root = item(name, x)
    w = .92 if fem else 1.0
    seed = (1 if fem else 2) + {'grip': 0, 'flat': 10, 'book': 20, 'cradle': 30, 'pinch': 40, 'clamp': 50, 'log': 60}.get(pose, 70)
    if pose.startswith('round') and fem in SLEEVES:   # the same sleeve for every size, kept once in the file
        parts = []
        for o in SLEEVES[fem]: q = o.copy(); q.name = name + o.name[len(o['of']):]; bpy.context.scene.collection.objects.link(q); q.parent = None; q.matrix_world = Matrix(); parts.append(q)
        mt, body = mitten(name, w, M['MittF' if fem else 'MittM'], pose, not fem, seed); parts.append(mt)
    elif fem:
        parts = [sleeve(name, w, M['SleeveF'], seed), cuff(name, w, M['CuffF'], M['CuffStripeF'], seed), mitt_wrist(name, w, M['MittRibF'], seed)]
        mt, body = mitten(name, w, M['MittF'], pose, False, seed); parts.append(mt)
    else:
        parts = [sleeve(name, w, M['SleeveM'], seed, wool=True), cuff(name, w, M['CuffM'], None, seed), mitt_wrist(name, w, M['MittRibM'], seed)]
        mt, body = mitten(name, w, M['MittM'], pose, True, seed); parts.append(mt)
    for p in parts: put(place(p, x), root)
    if pose.startswith('round') and fem not in SLEEVES:
        SLEEVES[fem] = parts[:-1]
        for o in parts[:-1]: o['of'] = name
    return root
