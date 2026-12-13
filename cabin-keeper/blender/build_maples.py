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

def clump(B, rnd, c, rx, rz, pal, snow=1.0):
    """A leaf clump: a lumpy faceted ball, lighter on top, dark underneath, with a pillow of snow on its crown."""
    segs, rows = 8, []
    tones = [t for t, w in PALETTE[pal] for _ in range(w)]
    main = rnd.choice(tones); tones = [main] * 16 + tones   # one colour per clump, a few leaves of the others
    for i in range(1, 5):
        el = math.pi / 2 - i / 5 * math.pi
        rows.append([B.v(c + Vector((math.cos(k / segs * TAU + i * .4) * rx * math.cos(el) * (1 + (rnd.random() - .5) * .3),
                                       math.sin(k / segs * TAU + i * .4) * rx * math.cos(el) * (1 + (rnd.random() - .5) * .3),
                                       rz * math.sin(el) * (1 + (rnd.random() - .5) * .2)))) for k in range(segs)])
    top, bot = B.v(c + Vector((0, 0, rz))), B.v(c - Vector((0, 0, rz * .85)))
    B.strip(top, rows[0], LEAVES, lambda j: rnd.choice(tones))
    for i in range(3):
        B.strip(rows[i], rows[i + 1], LEAVES, lambda j, i=i: rnd.choice(tones) if i < 2 else ('under' if pal != 'orange' else 'underO'))
    B.strip(rows[-1], bot, LEAVES, lambda j: 'under' if pal != 'orange' else 'underO')
    # the snow on top: a little flatter than the clump, sunk into it, a bit off centre (wind)
    k = snow * rnd.uniform(.55, 1.0)   # heavy on some clumps, lighter on others
    if k < .25: return
    puff(B, c + Vector(((rnd.random() - .5) * rx * .4, (rnd.random() - .5) * rx * .4, rz * (.62 + .12 * k))), rx * (.58 + .34 * k),
         rz * (.34 + .3 * k), segs=7, rings=3, sink=.3)

def maple(name, seed, height, spread, pal, limbs=4, fork_h=.36):
    rnd = random.Random(seed); B = Builder(seed)
    def curve(p0, d, L, up, wob, n):
        pts, p = [p0], p0.copy()
        for i in range(n):
            d = (d + Vector((0, 0, up)) + Vector(((rnd.random() - .5) * wob, (rnd.random() - .5) * wob, 0))).normalized()
            p = p + d * L / n; pts.append(p)
        return pts
    bark = lambda i, k: 'mgD' if (k * 3 + i) % 5 == 0 else 'mgL' if (k + i * 2) % 7 == 0 else 'mg'
    # the trunk, up to where it forks: a little lean, a flared foot
    fh = height * fork_h; n = 6; r0 = .25 * height / 6.0
    pts = [Vector((.04 * math.sin(i * .9 + seed), .04 * math.cos(i * .7 + seed), fh * i / n)) for i in range(n + 1)]
    rad = [r0 * (1 - .25 * i / n) * (1.35 if i == 0 else 1.12 if i == 1 else 1) for i in range(n + 1)]
    tube(B, pts, rad, 8, bark, m=BARK)
    tips = []
    def grow(p, d, L, r, depth):
        q = curve(p, d, L, .06 if depth == 1 else .02, .35, 5 if depth == 1 else 3)
        rr = [r * (1 - .55 * i / (len(q) - 1)) for i in range(len(q))]
        fr = tube(B, q, rr, 7 if depth == 1 else 5, bark, m=BARK)
        limb_snow(B, fr, rr, (.07 if depth == 1 else .05))
        if depth == 3:
            tips.append((q[-1], depth)); return
        if depth == 2: tips.append((q[len(q) // 2], depth))   # (the main limbs' middles sit inside the dome)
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
        grow(pts[-1], d, height * (.36 + .06 * rnd.random()), rad[-1] * .72, 1)
    # the crown: a clump at every tip and mid-branch, sized by how far out it is; then a few more filling the dome's top
    for p, depth in tips:
        k = .75 if depth == 3 else .95 if depth == 2 else 1.1
        clump(B, rnd, p + Vector((0, 0, .15)), (.66 + .2 * rnd.random()) * k * height / 6.0, (.4 + .12 * rnd.random()) * k * height / 6.0, pal, snow=min(1.0, max(0.0, (p.z / height - .45) * 2.2)))
    # the dome: clumps over a squashed half-sphere round the crown's middle close it up, so it reads as one crown
    cx = sum((p for p, _ in tips), Vector()) / len(tips); cx.x *= .3; cx.y *= .3   # pulled back over the trunk: no lopsided crowns
    R_ = max(math.hypot(p.x - cx.x, p.y - cx.y) for p, _ in tips) * .85; H_ = max(p.z for p, _ in tips) - cx.z
    for ring_, (el, nn) in enumerate(((.15, 9), (.55, 7), (1.0, 4), (1.45, 1))):
        for j in range(nn):
            a = j / nn * TAU + ring_ * .7 + (rnd.random() - .5) * .4
            p = cx + Vector((math.cos(a) * R_ * math.cos(min(el, 1.5707)), math.sin(a) * R_ * math.cos(min(el, 1.5707)), H_ * math.sin(min(el, 1.5707)) + .2))
            k = (.95 - .15 * ring_) * height / 6.0
            clump(B, rnd, p, (.74 + .15 * rnd.random()) * k, (.45 + .1 * rnd.random()) * k, pal, snow=.5 + .5 * min(el, 1.0))
    # fallen leaves in the snow round the foot: little flat diamonds
    for _ in range(26):
        a = rnd.random() * TAU; r_ = .4 + rnd.random() * height * .32; s_ = .07 + .05 * rnd.random(); b_ = rnd.random() * TAU
        c = Vector((math.cos(a) * r_, math.sin(a) * r_, .02))
        ps = [B.v(c + Vector((math.cos(b_ + k * math.pi / 2) * s_ * (1 if k % 2 == 0 else .55), math.sin(b_ + k * math.pi / 2) * s_ * (1 if k % 2 == 0 else .55), 0))) for k in range(4)]
        B.f(ps, LEAVES, rnd.choice(('red', 'crimson', 'orange', 'deep')))
    return B.finish(name), B

roots = []
MAPLES = [('Tree_maple1', lambda n: maple(n, 3, 6.4, .9, 'red', limbs=4)),
          ('Tree_maple2', lambda n: maple(n, 17, 6.0, 1.1, 'orange', limbs=5, fork_h=.32)),
          ('Tree_maple3', lambda n: maple(n, 29, 5.4, .95, 'mixed', limbs=4, fork_h=.38))]
for i, (name, make) in enumerate(MAPLES):
    o, B = make(name + 'Mesh')
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    top = max(v.co.z for v in o.data.vertices)
    print('%-11s %5d tris  h %.2f' % (name, tris, top))
    assert 4.8 < top < 8.0 and tris < 9000, name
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
