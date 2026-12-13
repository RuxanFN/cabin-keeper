"""
Maples for the road into Maplewood Falls (2.0 only): a broad vase of grey limbs holding a crown of red and orange leaf
clumps, each with a pillow of snow on top, snow along the level limbs, and leaves scattered in the snow at the foot.

  blender.exe -b --factory-startup --python build_maples.py -- <out_dir> [--preview <preview_dir>]

Writes road_maples.glb (copy it to godot/assets/models). It borrows build_trees.py's builder, tube, limb snow and snow
puffs, so the maples are drawn like the pines and birches: flat-shaded low-poly faces, one mesh per tree, origin at the
foot of the trunk, tones in the "Color" vertex colour. Materials: TreeSnow and Bark as the pines have (Pines.dress sways
them), plus MapleLeaves (Pines.dress sways any *Leaves material the same way).

  Tree_maple1  a tall red maple (about 6.4 m)
  Tree_maple2  an orange one, broader (about 6.0 m)
  Tree_maple3  red and orange mixed, a little smaller (about 5.4 m)
"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_trees.py'), encoding='utf8').read()
cut = src.index('# ------------------------------------------------------------------------------------------------- checks')
exec(compile(src[:cut], os.path.join(HERE, 'build_trees.py'), 'exec'))   # its helpers, materials and tones (it builds nothing)

# the leaves: their material's colour is the lightest tone, the vertex colour darkens and tints from there
BASE['MapleLeaves'] = 0xF4A040
MATS.append(mat('MapleLeaves', BASE['MapleLeaves'], .85))
LEAVES = len(MATS) - 1
TONES[LEAVES] = {'red': 0xC4261C, 'crimson': 0xDC3A26, 'deep': 0x8C1914, 'orange': 0xEE7428, 'amber': 0xF08E34,
                 'gold': 0xF4A040, 'under': 0x5A130F, 'underO': 0x7A3212}
TONES[BARK].update({'mg': 0x4A4036, 'mgD': 0x30281F, 'mgL': 0x5C4E3A})   # maple bark: grey-brown, darker than the pines'
MUL[LEAVES] = {k: _mul(LEAVES, k) for k in TONES[LEAVES]}
MUL[BARK] = {k: _mul(BARK, k) for k in TONES[BARK]}
PALETTE = {'red': (('red', 5), ('crimson', 4), ('deep', 2), ('orange', 1)),
           'orange': (('orange', 5), ('amber', 4), ('gold', 2), ('crimson', 1)),
           'mixed': (('red', 3), ('crimson', 2), ('orange', 3), ('amber', 2), ('deep', 1))}

# ------------------------------------------------------------------------------------------------- the leaves
# An atlas of maple leaves: four cells, each a bunch of five-lobed, toothed leaves with veins on a clear background
# (alpha-cut on the cards): red, orange, and the two again with snow lying on them, for the cards on top of the crown.
import numpy as np
CELL = 512
def _blobs(rng, n, k):   # smooth noise, 0..1, n x n, from a k x k lattice
    g = rng.random((k + 1, k + 1)); x = np.linspace(0, k, n, endpoint=False); i = x.astype(int); f = x - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i] * (1 - f)[None, :] + g[i][:, i + 1] * f[None, :]
    b = g[i + 1][:, i] * (1 - f)[None, :] + g[i + 1][:, i + 1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]
def _hex(h): return np.array([((h >> 16) & 255) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255]) ** 2.2   # linear
LOBES = ((0.0, 1.0, .30), (1.2, .86, .28), (-1.2, .86, .28), (2.25, .5, .26), (-2.25, .5, .26))
def leaf_cell(seed, cols, snow):
    rng = np.random.default_rng(seed); img = np.zeros((CELL, CELL, 4))
    yy, xx = np.mgrid[0:CELL, 0:CELL].astype(float)
    for _ in range(46):   # a dense bunch: little background shows through
        r = rng.uniform(.13, .3) * CELL * .5
        ang = rng.uniform(0, 2 * np.pi); rad = rng.uniform(0, .3) * CELL
        cx, cy = CELL / 2 + np.cos(ang) * rad, CELL / 2 + np.sin(ang) * rad
        rot = ang - np.pi / 2 + rng.uniform(-.7, .7)   # tips point outward from the bunch
        x0, x1 = int(max(0, cx - r * 1.5)), int(min(CELL, cx + r * 1.5)); y0, y1 = int(max(0, cy - r * 1.5)), int(min(CELL, cy + r * 1.5))
        if x1 <= x0 or y1 <= y0: continue
        u = (xx[y0:y1, x0:x1] - cx) / r; v = (yy[y0:y1, x0:x1] - cy) / r
        ur, vr = u * np.cos(rot) + v * np.sin(rot), -u * np.sin(rot) + v * np.cos(rot)
        a = np.arctan2(ur, vr); d = np.hypot(ur, vr)
        prof = .2 + sum(am * np.exp(-((((a - ai) + np.pi) % (2 * np.pi) - np.pi) / w) ** 2) for ai, am, w in LOBES) * .8
        prof = prof * (1 - .07 * np.abs(np.sin(a * 11)))   # the teeth
        inside = d < prof
        stem = (np.abs(ur) < .035) & (vr < 0) & (vr > -.55)
        col = _hex(rng.choice(cols)) * rng.uniform(.85, 1.1)
        shade = .78 + .3 * np.clip(d / np.maximum(prof, 1e-3), 0, 1)   # darker at the heart, lighter at the tips
        vein = np.min([np.abs(np.sin(a - ai)) * d for ai, _, _ in LOBES], axis=0) < .022
        c = col[None, None, :] * shade[..., None] * np.where(vein, .72, 1.0)[..., None]
        m = inside | stem
        sub = img[y0:y1, x0:x1]
        sub[m, :3] = np.where(stem[m][:, None], _hex(0x5A2A18), c[m]); sub[m, 3] = 1.0
    if snow:   # snow lying in soft patches over the bunch, a little blue in its hollows
        b = _blobs(rng, CELL, 7) * .7 + _blobs(rng, CELL, 19) * .3
        sm_ = np.clip((b - .38) * 6, 0, 1) * (img[..., 3] > 0)
        sn = _hex(0xF3F6FA) * (.86 + .14 * _blobs(rng, CELL, 31))[..., None]
        img[..., :3] = img[..., :3] * (1 - sm_[..., None]) + sn * sm_[..., None]
    return img
RED, ORANGE = (0xC4261C, 0xDC3A26, 0xA81E16, 0xE04A28, 0xD8301E), (0xF08E34, 0xF4A040, 0xEE7A2C, 0xF6B44A, 0xE8862E)
atlas = np.zeros((CELL * 2, CELL * 2, 4))
atlas[CELL:, :CELL] = leaf_cell(1, RED, False); atlas[CELL:, CELL:] = leaf_cell(2, ORANGE, False)   # top row (image rows go up)
atlas[:CELL, :CELL] = leaf_cell(3, RED, True); atlas[:CELL, CELL:] = leaf_cell(4, ORANGE, True)
im = bpy.data.images.new('MapleLeafAtlas', CELL * 2, CELL * 2, alpha=True)
im.pixels.foreach_set(atlas.astype(np.float32).ravel()); im.update(); im.file_format = 'PNG'; im.pack()
lm = MATS[LEAVES]; lm.use_backface_culling = False; nt = lm.node_tree; bsdf = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
bsdf.inputs['Base Color'].default_value = (1, 1, 1, 1)
tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = im; tx.interpolation = 'Closest' if False else 'Linear'
rnd_ = nt.nodes.new('ShaderNodeMath'); rnd_.operation = 'ROUND'
nt.links.new(tx.outputs['Color'], bsdf.inputs['Base Color']); nt.links.new(tx.outputs['Alpha'], rnd_.inputs[0]); nt.links.new(rnd_.outputs[0], bsdf.inputs['Alpha'])
CELLUV = {('red', False): (0, .5), ('orange', False): (.5, .5), ('red', True): (0, 0), ('orange', True): (.5, 0)}

def cards(o, centres, pal, seed, height, dens=1.0, ck=None, shell=0):
    """The crown: leaf cards (each a bunch of leaves from the atlas) clustered round every outer branch end, turned every
    way but mostly up, the topmost ones snowy. Their normals point out from the crown's middle, so it shades as one mass."""
    rnd = random.Random(seed * 13); bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap'); col = bm.loops.layers.float_color.new('Color')
    cc = sum((c for c, _ in centres), Vector()) / len(centres); top = max(c.z for c, _ in centres)
    k = ck or height / 6.0
    # the spots: round every branch end (drawn as they're laid, so the avenue's maples keep their looks); and with `shell`,
    # over the crown's whole outside too (an ellipsoid round the tips, its own draws), so a big crown reads as one full dome
    spots = [(c, None) for c, w in centres for _ in range(int(26 * w * dens))]
    if shell:
        rs = random.Random(seed * 29)
        lo = Vector((min(c.x for c, _ in centres), min(c.y for c, _ in centres), min(c.z for c, _ in centres)))
        hi = Vector((max(c.x for c, _ in centres), max(c.y for c, _ in centres), max(c.z for c, _ in centres)))
        mid, rad = (lo + hi) / 2, (hi - lo) / 2 + Vector((.5, .5, .4)) * k
        for _ in range(shell):
            d = Vector((rs.gauss(0, 1), rs.gauss(0, 1), abs(rs.gauss(0, 1)) * 1.2 - .25)).normalized()
            out = Vector((d.x * rad.x, d.y * rad.y, d.z * rad.z)) * rs.uniform(.82, 1.0)
            spots.append((mid + out, (out.normalized() + Vector((0, 0, .5))).normalized()))
    for c, nd in spots:
            p = c if nd is not None else c + Vector((max(-.8, min(.8, rnd.gauss(0, .4))), max(-.8, min(.8, rnd.gauss(0, .4))), max(-.35, min(.45, rnd.gauss(.05, .22))))) * k
            n = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(.35, 1.6))).normalized()
            if nd is not None: n = (n * .45 + nd).normalized()
            t1 = n.cross(Vector((0, 0, 1)) if abs(n.z) < .99 else Vector((1, 0, 0))).normalized(); t2 = n.cross(t1)
            ro = rnd.uniform(0, TAU); t1, t2 = t1 * math.cos(ro) + t2 * math.sin(ro), -t1 * math.sin(ro) + t2 * math.cos(ro)
            sz = rnd.uniform(.75, 1.05) * k
            kind = rnd.choice(('red', 'orange')) if pal == 'mixed' else pal
            snowy = n.z > .6 and p.z > top - 1.6 * k and rnd.random() < .85
            u0, v0 = CELLUV[(kind, snowy)]
            vs = [bm.verts.new(p + (t1 * a + t2 * b) * sz * .5) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            f = bm.faces.new(vs); f.material_index = LEAVES; f.smooth = True
            g = .8 + .2 * min(1.0, max(0.0, (p.z - cc.z) / (top - cc.z + 1e-3) * .5 + .5)) * rnd.uniform(.9, 1.0)   # inner and lower cards a touch darker
            for lp, (a, b) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                lp[uvl].uv = (u0 + a * .5, v0 + b * .5); lp[col] = (g, g, g, 1.0)
    tm = bpy.data.meshes.new('crownMesh'); bm.to_mesh(tm); bm.free()
    bt = bmesh.new(); bt.from_mesh(o.data); bt.from_mesh(tm); bt.to_mesh(o.data); bt.free(); bpy.data.meshes.remove(tm)
    me = o.data
    for pg in me.polygons: pg.use_smooth = True
    me.update()
    ns = []
    for pg in me.polygons:
        for li in pg.loop_indices:
            if pg.material_index == LEAVES:
                q = me.vertices[me.loops[li].vertex_index].co - cc; q.z *= .7
                ns.append((q.normalized() * .8 + Vector((0, 0, .45))).normalized())
            else:
                ns.append(me.corner_normals[li].vector.copy())
    me.normals_split_custom_set(ns)

def maple(name, seed, height, spread, pal, limbs=4, fork_h=.36, depth_max=4, dens=1.0, ck=None, shell=0, roots_n=0, girth=1.0, root_len=(2.6, 3.4)):
    rnd = random.Random(seed); B = Builder(seed)
    def curve(p0, d, L, up, wob, n):
        pts, p = [p0], p0.copy()
        for i in range(n):
            d = (d + Vector((0, 0, up)) + Vector(((rnd.random() - .5) * wob, (rnd.random() - .5) * wob, 0))).normalized()
            p = p + d * L / n; pts.append(p)
        return pts
    bark = lambda i, k: 'mgD' if (k * 3 + i) % 11 == 0 else 'mg'   # (smooth-shaded: a busy pattern shows as a checkerboard)
    # the trunk, up to where it forks: a little lean, a flared foot
    fh = height * fork_h; n = 6; r0 = .25 * height / 6.0 * girth
    pts = [Vector((.04 * math.sin(i * .9 + seed), .04 * math.cos(i * .7 + seed), fh * i / n)) for i in range(n + 1)]
    rad = [r0 * (1 - .25 * i / n) * (1.35 if i == 0 else 1.12 if i == 1 else 1) for i in range(n + 1)]
    tube(B, pts, rad, 8 if roots_n == 0 else 12, bark, m=BARK)
    for q_ in range(roots_n):   # buttress roots: thick feet spreading out and down into the snow
        a = q_ / roots_n * TAU + rnd.uniform(-.25, .25); L = r0 * rnd.uniform(*root_len)
        rp = [Vector((math.cos(a) * r0 * f_, math.sin(a) * r0 * f_, h_)) for f_, h_ in ((.3, r0 * 1.6), (.9, r0 * .9), (1.0 + L / r0 * .6, r0 * .25), (1.0 + L / r0, -.12))]
        tube(B, rp, [r0 * .55, r0 * .45, r0 * .28, r0 * .12], 6, bark, m=BARK)
    tips = []
    def grow(p, d, L, r, depth):
        q = curve(p, d, L, .06 if depth == 1 else .03, .35, 5 if depth == 1 else 3)
        rr = [r * (1 - .55 * i / (len(q) - 1)) for i in range(len(q))]
        fr = tube(B, q, rr, (8, 7, 5, 5, 4)[depth - 1 + (5 - depth_max)], bark, m=BARK)
        if depth < depth_max: limb_snow(B, fr, rr, (.07 if depth == 1 else .05))
        if depth >= depth_max - 1: tips.append((q[-1], 1.0 if depth == depth_max - 1 else .55))   # leaves round every outer branch end
        if depth == depth_max: return
        for c_ in range(2 + (rnd.random() < .5)):
            t = .55 + .4 * (c_ + rnd.random() * .5) / 3
            i = min(len(q) - 2, int(t * (len(q) - 1)))
            dd = (q[i + 1] - q[i]).normalized()
            az = rnd.random() * TAU; side = Vector((math.cos(az), math.sin(az), 0)); side -= dd * side.dot(dd)
            grow(q[i], (dd + side.normalized() * (.55 + .35 * rnd.random())).normalized(), L * (.62 + .12 * rnd.random()), rr[i] * .7, depth + 1)
    # the limbs: a vase, up and out from the fork
    for q_ in range(limbs):
        a = q_ / limbs * TAU + seed + (rnd.random() - .5) * .6
        d = Vector((math.cos(a) * spread, math.sin(a) * spread, 1.0)).normalized()
        grow(pts[-1], d, height * (.4 + .06 * rnd.random()), rad[-1] * .72, 1)
    o = B.finish(name)
    cards(o, tips, pal, seed, height, dens, ck, shell)
    return o, B

roots = []
MAPLES = [('Maple_1', lambda n: maple(n, 3, 7.2, .8, 'red', limbs=4, fork_h=.3)),
          ('Maple_2', lambda n: maple(n, 17, 6.8, .95, 'orange', limbs=5, fork_h=.28)),
          ('Maple_3', lambda n: maple(n, 29, 6.2, .85, 'mixed', limbs=4, fork_h=.32)),
          # the old giant on the cul-de-sac's island in town (Christian 2026-12-12: "a really big one, super full"): seven
          # limbs from a short, thick, root-flared trunk, a branch level more, and a crown twice as dense, its outside filled in
          ('Maple_grand', lambda n: maple(n, 41, 11.5, 1.25, 'mixed', limbs=7, fork_h=.24, depth_max=5, dens=1.6, ck=1.35, shell=900, roots_n=6, girth=.95, root_len=(.8, 1.05)))]   # its roots stay inside the island's planter
for i, (name, make) in enumerate(MAPLES):
    o, B = make(name + 'Mesh')
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    top = max(v.co.z for v in o.data.vertices)
    print('%-11s %5d tris  h %.2f' % (name, tris, top))
    assert (4.8 < top < 9.0 and tris < 20000) if name != 'Maple_grand' else (9.0 < top < 15.0 and tris < 90000), name
    r = empty(name, (0, 0, 0)); roots.append(r); parent_keep(o, r)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_maples.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_cameras=False, export_lights=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('MAPLES_OK %d' % len(roots))

if PREVIEW:
    for m in MATS:
        nt = m.node_tree; bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
        ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Color'
        mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1
        mix.inputs[6].default_value = bsdf.inputs['Base Color'].default_value[:]
        nt.links.new(ca.outputs['Color'], mix.inputs[7]); nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
        if m is MATS[LEAVES]: nt.links.new(next(x for x in nt.nodes if x.type == 'TEX_IMAGE').outputs['Color'], mix.inputs[6])
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = eng; break
        except TypeError: pass
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.use_nodes = True
    bg = next(nd for nd in sc.world.node_tree.nodes if nd.type == 'BACKGROUND'); bg.inputs[0].default_value = (.32, .4, .55, 1); bg.inputs[1].default_value = .9
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); coll().objects.link(sun)
    sun.data.energy = 3.2; sun.data.color = (1, .9, .78); sun.rotation_euler = (math.radians(58), 0, math.radians(-35))
    bpy.ops.mesh.primitive_plane_add(size=80, location=(8, 3, 0)); gnd = bpy.context.active_object; gnd.data.materials.append(mat('PreviewSnow', 0xE8EEF6, .9))
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for i, rt in enumerate(roots): rt.location = (i * 7.5, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 1500, 760; cam.data.lens = 35
    cam.location = (7.5, -19, 3.2); cam.rotation_euler = (Vector((7.5, 0, 3.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'maples.png'); bpy.ops.render.render(write_still=True)
    cam.location = (2.5, -5.5, 1.6); cam.rotation_euler = (Vector((0, 0, 3.4)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'maple_close.png'); bpy.ops.render.render(write_still=True)
    for rt in roots:   # the giant on its own
        if rt.name == 'Maple_grand':
            for o_ in roots: o_.location = (o_.location.x + 200, 0, 0) if o_ is not rt else (0, 0, 0)
            cam.location = (0, -24, 4.5); cam.rotation_euler = (Vector((0, 0, 5.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PREVIEW, 'maple_grand.png'); bpy.ops.render.render(write_still=True)
            cam.location = (3.5, -7, 1.7); cam.rotation_euler = (Vector((0, 0, 3.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PREVIEW, 'maple_grand_close.png'); bpy.ops.render.render(write_still=True)
