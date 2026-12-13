"""
The 2.0 pines, in the maples' leaf-card style (build_maples.py): a trunk with whorls of drooping boughs, each bough
carrying alpha-cut spruce sprays, a snowy spray lying on top of every bough and a green one under it. The shapes follow
build_trees.py's pines (same names, heights and widths), so the scatterers need no change.

  blender.exe -b --factory-startup --python build_pine_cards.py -- <out_dir> [--preview <preview_dir>]

Writes pine_cards.glb (copy it to godot/assets/models). Pines.plant draws these for the wild pines; the yard pines you
fell and Tree_far stay build_trees.py's. Materials: Bark (vertex colour) and PineNeedles (the spray atlas, alpha-cut).

  Tree_pine1..8  as build_trees.py: classic, tall and slender, short and wide, old and gappy, round fir, twin top,
                 wind-swept, squat and heavy with snow
  Tree_young     a young pine for the clearings' edges
"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_trees.py'), encoding='utf8').read()
cut = src.index('# ------------------------------------------------------------------------------------------------- checks')
exec(compile(src[:cut], os.path.join(HERE, 'build_trees.py'), 'exec'))   # its builder, trunk, materials and tones
import numpy as np

BASE['PineNeedles'] = 0xFFFFFF
MATS.append(mat('PineNeedles', BASE['PineNeedles'], .9))
NDL = len(MATS) - 1
TONES[NDL] = {'w': 0xFFFFFF}; MUL[NDL] = {'w': (1.0, 1.0, 1.0)}

# ------------------------------------------------------------------------------------------------- the spray atlas
# Four cells: two green sprays (deep blue-green and a warmer green) and the same two under a lying of snow. A spray is a
# twig from the cell's bottom edge to its top, side twigs off it in pairs, every twig furred with short needles.
CELL = 512
def _blobs(rng, n, k):
    g = rng.random((k + 1, k + 1)); x = np.linspace(0, k, n, endpoint=False); i = x.astype(int); f = x - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i] * (1 - f)[None, :] + g[i][:, i + 1] * f[None, :]
    b = g[i + 1][:, i] * (1 - f)[None, :] + g[i + 1][:, i + 1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]
def _hex(h): return np.array([((h >> 16) & 255) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255]) ** 2.2
def _seg(img, p0, p1, w, col):
    x0, x1 = int(max(0, min(p0[0], p1[0]) - w - 1)), int(min(CELL, max(p0[0], p1[0]) + w + 2))
    y0, y1 = int(max(0, min(p0[1], p1[1]) - w - 1)), int(min(CELL, max(p0[1], p1[1]) + w + 2))
    if x1 <= x0 or y1 <= y0: return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(float)
    d = np.array(p1, float) - p0; L2 = max(d @ d, 1e-6)
    t = np.clip(((xx - p0[0]) * d[0] + (yy - p0[1]) * d[1]) / L2, 0, 1)
    m = np.hypot(xx - p0[0] - t * d[0], yy - p0[1] - t * d[1]) < w
    sub = img[y0:y1, x0:x1]; sub[m, :3] = col; sub[m, 3] = 1.0
def spray_cell(seed, greens, snow):
    """A spray in the maples' illustrated style (build_maples.py leaf_cell; Christian 2026-12-13): a twig from the cell's
    bottom edge to its top, bunched with chunky needle tufts, each a fan of short thick strokes pointing out and forward,
    dark at the heart, light at the tips. The snowy cell lays soft patches over it, as the maples' do."""
    rng = np.random.default_rng(seed); img = np.zeros((CELL, CELL, 4))
    _seg(img, (CELL / 2, 4), (CELL / 2, CELL * .96), 4.5, _hex(0x4A3020))
    tufts = sorted(range(54), key=lambda _: rng.random())
    for _k in tufts:   # random draw order, so tufts overlap every way
        t = rng.uniform(0, 1) ** .85; side = rng.choice((-1, 1))
        y = 14 + t * CELL * .86; half = CELL * (.4 - .3 * t)
        x = CELL / 2 + side * rng.uniform(0, 1) ** 1.6 * half * .55
        base_a = side * rng.uniform(.35, 1.0) * (1 - .5 * t)   # out from the twig and forward toward its tip
        col = _hex(int(rng.choice(greens))) * rng.uniform(.88, 1.1)
        L = rng.uniform(.55, 1.0) * half * .62 + 14
        for q in range(rng.integers(9, 14)):   # the fan's needles, back to front
            a = base_a + rng.uniform(-.62, .62); nl = L * rng.uniform(.7, 1.0)
            tip = (x + math.sin(a) * nl, y + math.cos(a) * nl)
            for f, sh in ((0.0, .8), (.45, 1.0), (.78, 1.22)):   # a stroke in three tones: dark root, lit tip
                p0 = (x + (tip[0] - x) * f, y + (tip[1] - y) * f)
                _seg(img, p0, tip, 4.2 - 1.6 * f, np.clip(col * sh, 0, 1))
    if snow:   # soft patches of snow over the bunch, a little blue in its hollows (the maples' lying)
        b = _blobs(rng, CELL, 7) * .7 + _blobs(rng, CELL, 19) * .3
        sm_ = np.clip((b - .42) * 16, 0, 1) * (img[..., 3] > 0)   # crisp-edged patches, not a blur
        sn = _hex(0xF3F6FA) * (.86 + .14 * _blobs(rng, CELL, 31))[..., None]
        img[..., :3] = img[..., :3] * (1 - sm_[..., None]) + sn * sm_[..., None]
    return img
G1, G2 = (0x2F7A4E, 0x3B8C5A, 0x4C9E66, 0x2A6E46), (0x3E8448, 0x4E9652, 0x62A85C, 0x3A7A44)   # illustrated greens, as bright as the maples' reds
atlas = np.zeros((CELL * 2, CELL * 2, 4))
atlas[CELL:, :CELL] = spray_cell(1, G1, False); atlas[CELL:, CELL:] = spray_cell(2, G2, False)
atlas[:CELL, :CELL] = spray_cell(3, G1, True); atlas[:CELL, CELL:] = spray_cell(4, G2, True)
im = bpy.data.images.new('PineSprayAtlas', CELL * 2, CELL * 2, alpha=True)
im.pixels.foreach_set(atlas.astype(np.float32).ravel()); im.update(); im.file_format = 'PNG'
if PREVIEW: os.makedirs(PREVIEW, exist_ok=True); im.filepath_raw = os.path.join(PREVIEW, 'pine_atlas.png'); im.save()
im.pack()
nm_ = MATS[NDL]; nm_.use_backface_culling = False; nt = nm_.node_tree; bsdf = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = im
rnd_ = nt.nodes.new('ShaderNodeMath'); rnd_.operation = 'ROUND'
nt.links.new(tx.outputs['Color'], bsdf.inputs['Base Color']); nt.links.new(tx.outputs['Alpha'], rnd_.inputs[0]); nt.links.new(rnd_.outputs[0], bsdf.inputs['Alpha'])
CELLUV = {(0, False): (0, .5), (1, False): (.5, .5), (0, True): (0, 0), (1, True): (.5, 0)}

# ------------------------------------------------------------------------------------------------- a pine

def card_pine(name, seed, height, width, bare=.08, shape=1.0, lean=(0, 0), snow=1.0, gap=None, twin=False, wind=None,
              tone=None, young=False, sparse=0.0, far=False):
    rnd = random.Random(seed); B = Builder(seed)
    trunk(B, rnd, height * .92, .11 * height / 4 if not young else .05, .03, lean=lean, sides=5 if far else 7, rings=3 if far else 5, roots=0 if young or far else 4)
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); col = bm.loops.layers.float_color.new('Color')
    tone = rnd.randrange(2) if tone is None else tone
    z0 = height * bare; tiers = max(5, int((height - z0) / (.19 if not young else .15))) if not far else 12
    def axis(z): return trunk_at(height * .92, lean, z)
    def card(p, along, side, L, W, droop, snowy, g):
        """A spray card from p along `along` (horizontal), its width across `side`, drooping toward its tip."""
        tip = p + along * L + Vector((0, 0, -droop * L))
        a0, a1 = p - side * W * .5, p + side * W * .5
        b0, b1 = tip - side * W * .5 + Vector((0, 0, .04)), tip + side * W * .5 + Vector((0, 0, .04))
        vs = [bm.verts.new(v) for v in (a0, a1, b1, b0)]
        f = bm.faces.new(vs); f.material_index = NDL; f.smooth = True
        u0, v0 = CELLUV[(tone, snowy)]
        for lp, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            lp[uvl].uv = (u0 + u * .5, v0 + v * .5); lp[col] = (g, g, g, 1.0)
    for t_ in range(tiers):
        z = z0 + (height * .97 - z0) * t_ / tiers
        f_ = (z - z0) / (height - z0)
        R = width * (1 - f_) ** (.95 * shape) * (1.08 if t_ % 2 else .94) + .12
        if gap and gap[0] < z < gap[1]: continue
        c = axis(z); nb = 6 + int(3 * (1 - f_)) + (t_ % 2) if not far else 7
        for b_ in range(nb):
            a = b_ / nb * TAU + t_ * 2.399 + rnd.uniform(-.25, .25)
            if sparse and t_ > 1 and rnd.random() < sparse: continue   # an old tree: a bough lost here and there
            if gap and len(gap) > 2 and abs(((a - gap[2]) + math.pi) % TAU - math.pi) < .9 and z < gap[1] + .6: continue
            d = Vector((math.cos(a), math.sin(a), 0))
            if wind: d = (d + Vector((wind[0], wind[1], 0)) * .5).normalized()
            L = R * rnd.uniform(.85, 1.1) * (1.25 if wind and d.dot(Vector((wind[0], wind[1], 0)).normalized()) > .3 else 1)
            s = Vector((-d.y, d.x, 0))
            g = .72 + .28 * f_ + rnd.uniform(-.05, .05)   # the lower boughs sit in the crown's shade
            droop = .28 + .25 * (1 - f_)
            card(c, d, s, L, L * .7 + .25, droop, False, g * .85)                                   # green under
            card(c + Vector((0, 0, .07)), d, s, L * .92, L * .66 + .2, droop * .9, snow > .3 and rnd.random() < .55 + .4 * snow, g)   # snowy on top
            if far:   # the distant stand-in: one snowy spray per bough, a size up
                card(c, d, s, L * 1.05, L * 1.1 + .3, droop, rnd.random() < .7, g); continue
            tilt = (s * .55 + Vector((0, 0, .85))).normalized()   # a spray standing on edge along the bough: volume from the side
            card(c + Vector((0, 0, -.05)), d, tilt * (1 if rnd.random() < .5 else -1), L * .85, L * .45 + .15, droop, False, g * .9)
            if L > .6:   # a short spray across the bough's tip fills the skirt's edge
                card(c + d * L * .55 + Vector((0, 0, -droop * L * .5)), (d + s * rnd.uniform(-.6, .6)).normalized(), s, L * .5, L * .5, droop, rnd.random() < .5 * snow, g * .95)
    top = axis(height * .97)
    for k in range(4 if not (young or far) else 2):   # the leader: a few sprays standing up round the top
        a = k / 4 * TAU + rnd.random(); d = Vector((math.cos(a) * .35, math.sin(a) * .35, 1)).normalized(); s = Vector((-math.sin(a), math.cos(a), 0))
        card(top - Vector((0, 0, .35 * height / 4)), d, s, .55 * height / 4, .35, -.05, k == 0 and snow > .5, 1.0)
    if twin:
        t2 = axis(height * .8) + Vector((.3, .1, 0))
        for k in range(3):
            a = k / 3 * TAU; d = Vector((math.cos(a) * .4, math.sin(a) * .4, 1)).normalized(); s = Vector((-math.sin(a), math.cos(a), 0))
            card(t2, d, s, .5, .35, -.05, False, .95)
    tm = bpy.data.meshes.new('cards'); bm.to_mesh(tm); bm.free()
    o = B.finish(name)
    bt = bmesh.new(); bt.from_mesh(o.data); bt.from_mesh(tm); bt.to_mesh(o.data); bt.free(); bpy.data.meshes.remove(tm)
    me = o.data
    for pg in me.polygons: pg.use_smooth = True
    me.update(); ns = []
    for pg in me.polygons:   # cards: normals out from the axis and up, so the crown shades as one cone
        for li in pg.loop_indices:
            if pg.material_index == NDL:
                q = me.vertices[me.loops[li].vertex_index].co.copy(); q.z = 0
                ns.append((q.normalized() * .75 + Vector((0, 0, .65))).normalized() if q.length > 1e-4 else Vector((0, 0, 1)))
            else:
                ns.append(me.corner_normals[li].vector.copy())
    me.normals_split_custom_set(ns)
    return o

roots = []
PINES = [
    ('Tree_pine1', lambda n: card_pine(n, 11, 3.9, 1.45)),
    ('Tree_pine2', lambda n: card_pine(n, 23, 5.2, 1.12, shape=1.1, lean=(.012, -.01))),
    ('Tree_pine3', lambda n: card_pine(n, 37, 3.4, 1.7, snow=1.35)),
    ('Tree_pine4', lambda n: card_pine(n, 41, 4.6, 1.38, bare=.1, sparse=.22, lean=(.03, .015), snow=.8, tone=1)),
    ('Tree_pine5', lambda n: card_pine(n, 59, 4.2, 1.5, shape=.75, snow=.7, tone=1)),
    ('Tree_pine6', lambda n: card_pine(n, 67, 4.4, 1.4, twin=True)),
    ('Tree_pine7', lambda n: card_pine(n, 79, 4.0, 1.3, wind=(.6, .32), lean=(.035, .022), snow=1.1)),
    ('Tree_pine8', lambda n: card_pine(n, 97, 3.0, 1.45, shape=.85, snow=1.6)),
    ('Tree_far',   lambda n: card_pine(n, 5, 4.15, 1.54, far=True)),
    ('Tree_young', lambda n: card_pine(n, 53, 1.6, .72, young=True, snow=.85)),
]
for i, (name, make) in enumerate(PINES):
    o = make(name + 'Mesh')
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons); top = max(v.co.z for v in o.data.vertices)
    print('%-11s %5d tris  h %.2f' % (name, tris, top))
    assert top > 1.2 and tris < 9000, name
    r = empty(name, (0, 0, 0)); roots.append(r); parent_keep(o, r)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'pine_cards.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_cameras=False, export_lights=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('PINES_OK %d' % len(roots))

if PREVIEW:
    for m in MATS:
        nt = m.node_tree; bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
        ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Color'
        mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1
        mix.inputs[6].default_value = bsdf.inputs['Base Color'].default_value[:]
        if m is MATS[NDL]: nt.links.new(next(x for x in nt.nodes if x.type == 'TEX_IMAGE').outputs['Color'], mix.inputs[6])
        nt.links.new(ca.outputs['Color'], mix.inputs[7]); nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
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
    bpy.ops.mesh.primitive_plane_add(size=120, location=(14, 3, 0)); gnd = bpy.context.active_object; gnd.data.materials.append(mat('PreviewSnow', 0xE8EEF6, .9))
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for i, rt in enumerate(roots): rt.location = (i * 3.6, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 1800, 640; cam.data.lens = 30
    cam.location = (14.4, -17, 2.6); cam.rotation_euler = (Vector((14.4, 0, 2.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'pines.png'); bpy.ops.render.render(write_still=True)
    cam.location = (2.6, -4.2, 2.0); cam.rotation_euler = (Vector((0, 0, 2.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(PREVIEW, 'pine_close.png'); bpy.ops.render.render(write_still=True)
